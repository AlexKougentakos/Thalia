// the user's own real-debrid files as a library folder: rd://realdebrid/<torrent>.<link>/<name>/<file>.
// listed with the api key already kept for addons; a file's address is made when it plays
use crate::config::{self, keys};
use crate::http::{self, Req};
use crate::store;
use anyhow::{anyhow, bail, Context, Result};
use serde_json::{json, Value};
use std::time::Duration;

pub const ROOT: &str = "rd://realdebrid";
const API: &str = "https://api.real-debrid.com/rest/1.0";
/// the newest ones; each new one is one more question to their api (250 a minute at most)
const NEWEST: usize = 400;

pub fn on() -> bool {
    config::has_secret(keys::REALDEBRID_API_KEY)
}

pub fn is(path: &str) -> bool {
    path == ROOT || path.starts_with("rd://realdebrid/")
}

fn bearer() -> Result<String> {
    Ok(format!("Bearer {}", config::secret(keys::REALDEBRID_API_KEY).context("Real-Debrid isn't set up")?))
}

async fn get(path: &str) -> Result<Value> {
    http::json(&Req::get(format!("{API}{path}")).header("authorization", &bearer()?).timeout(20)).await
}

/// "2024-05-01T12:30:00.000Z" as seconds
fn seconds(s: &str) -> i64 {
    let n: Vec<i64> = s.split(|c: char| !c.is_ascii_digit()).filter_map(|p| p.parse().ok()).collect();
    if n.len() < 6 {
        return 0;
    }
    let (y, m, d) = (if n[1] <= 2 { n[0] - 1 } else { n[0] }, n[1], n[2]);
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + d - 1;
    let days = era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468;
    days * 86_400 + n[3] * 3600 + n[4] * 60 + n[5]
}

/// a torrent's chosen files with the link of each: [{path, bytes, link}]. they never change once it's
/// downloaded, so they're kept for a month
async fn files(id: &str, fresh: bool) -> Result<Vec<Value>> {
    let key = format!("realdebrid:{id}");
    if !fresh {
        let k = key.clone();
        if let Ok(Some(hit)) = store::with(move |c| store::cache_get(c, &k)).await {
            if let Ok(v) = serde_json::from_str(&hit) {
                return Ok(v);
            }
        }
        tokio::time::sleep(Duration::from_millis(260)).await;
    }
    let list = pairs(&get(&format!("/torrents/info/{}", urlencoding::encode(id))).await?);
    let text = json!(list).to_string();
    let _ = store::with(move |c| store::cache_put(c, &key, &text, 30 * 86400)).await;
    Ok(list)
}

/// links are in the order of the chosen files; when they don't add up (packed as an archive) there's
/// nothing here that plays
fn pairs(info: &Value) -> Vec<Value> {
    let empty = Vec::new();
    let chosen: Vec<&Value> = info["files"].as_array().unwrap_or(&empty).iter().filter(|f| f["selected"].as_i64() == Some(1)).collect();
    let links = info["links"].as_array().unwrap_or(&empty);
    if chosen.len() != links.len() {
        return Vec::new();
    }
    chosen.iter().zip(links).map(|(f, l)| json!({ "path": f["path"], "bytes": f["bytes"], "link": l })).collect()
}

/// a name as one part of a path
fn part(s: &str) -> String {
    s.replace(['/', '\\'], " ").trim().to_owned()
}

/// every video, like shares::walk
pub async fn walk() -> Result<Vec<(String, u64, i64)>> {
    let list = get(&format!("/torrents?limit={NEWEST}")).await?;
    let mut out = Vec::new();
    for t in list.as_array().into_iter().flatten() {
        let Some(id) = t["id"].as_str().filter(|_| t["status"] == "downloaded") else { continue };
        let files = match files(id, false).await {
            Ok(f) => f,
            Err(e) => {
                tracing::debug!("real-debrid {id}: {e:#}");
                continue;
            }
        };
        let name = part(t["filename"].as_str().unwrap_or(""));
        let added = seconds(t["added"].as_str().unwrap_or(""));
        for (i, f) in files.iter().enumerate() {
            let p = f["path"].as_str().unwrap_or("").trim_matches('/');
            let lower = p.rsplit('/').next().unwrap_or(p).to_lowercase();
            let ext = lower.rsplit_once('.').map_or("", |(_, e)| e);
            let size = f["bytes"].as_u64().unwrap_or(0);
            if crate::library::VIDEO.contains(&ext) && crate::library::wanted(&lower, size) && !p.split('/').any(|d| crate::library::skipped_dir(&d.to_lowercase())) {
                out.push((format!("{ROOT}/{id}.{i}/{name}/{p}"), size, added));
            }
        }
    }
    Ok(out)
}

/// the address a file streams from (made by real-debrid for this moment)
pub async fn url_for(path: &str) -> Result<String> {
    let (id, i) = path.strip_prefix("rd://realdebrid/").and_then(|r| r.split('/').next()).and_then(|p| p.rsplit_once('.')).context("That isn't a Real-Debrid file")?;
    let i: usize = i.parse()?;
    let mut last = anyhow!("Real-Debrid doesn't have that file anymore");
    for fresh in [false, true] {
        let link = match files(id, fresh).await {
            Ok(f) => f.get(i).and_then(|f| f["link"].as_str().map(str::to_owned)),
            Err(e) => {
                last = e;
                continue;
            }
        };
        let Some(link) = link else { continue };
        let mut req = Req::post(format!("{API}/unrestrict/link"), Value::Null).header("authorization", &bearer()?).timeout(20);
        req.body = None;
        req.form = Some(vec![("link".into(), link)]);
        match http::json(&req).await {
            Ok(v) => match v["download"].as_str().filter(|u| u.starts_with("https://")) {
                Some(u) => return Ok(u.to_owned()),
                None => bail!("Real-Debrid gave no address"),
            },
            Err(e) => last = e,
        }
    }
    Err(last)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn dates() {
        assert_eq!(seconds("1970-01-02T00:00:01.000Z"), 86_401);
        assert_eq!(seconds("2024-02-29T12:00:00.000Z"), 1_709_208_000);
        assert_eq!(seconds(""), 0);
    }
    #[test]
    fn links_follow_the_chosen_files() {
        let v = json!({ "files": [{ "path": "/a.txt", "bytes": 1, "selected": 0 }, { "path": "/S/b.mkv", "bytes": 2, "selected": 1 }, { "path": "/S/c.mkv", "bytes": 3, "selected": 1 }],
                        "links": ["l1", "l2"] });
        let p = pairs(&v);
        assert_eq!((p.len(), p[0]["path"].as_str(), p[1]["link"].as_str()), (2, Some("/S/b.mkv"), Some("l2")));
        assert!(pairs(&json!({ "files": v["files"], "links": ["rar"] })).is_empty());
    }
}

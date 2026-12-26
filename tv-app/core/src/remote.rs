// the phone app: a page on the home network that searches, picks what plays and is the remote. the
// tv does the work: the page's calls go through rpc::dispatch (a short list of them), what it asks
// of the player goes to the tv's ui as "remote.do", and the ui tells what's on with remote.state.
// on only when NOONIX_PHONE_PORT is set. a phone is let in once, with a code shown on the tv; its
// key is kept here as a hash. home-network phones only, plain http (nothing secret is ever sent out:
// a source's address stays here, the phone gets its number)
use crate::{app, rpc, store, tvserver};
use anyhow::{anyhow, bail, Result};
use once_cell::sync::Lazy;
use serde_json::{json, Value};
use std::collections::VecDeque;
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::Semaphore;

const READ: Duration = Duration::from_secs(8);
const MAX_REQUEST: usize = 64 * 1024;
/// a code on the tv holds this long, takes this many wrong tries, then nobody gets one for a while
const CODE_LIFE: Duration = Duration::from_secs(180);
const TRIES: u32 = 5;
const LOCKED: Duration = Duration::from_secs(300);
/// phones remembered (the oldest goes)
const PHONES: usize = 12;
/// no phone asked for this long: the tv stops telling what's on
const QUIET: Duration = Duration::from_secs(12);

const PAGE: &str = include_str!("phone_app/index.html");
const SCRIPT: &str = include_str!("phone_app/app.js");
const STYLE: &str = include_str!("phone_app/app.css");
const ICON: &[u8] = include_bytes!("phone_app/icon.png");
const MANIFEST: &str = r##"{"name":"Thalia","short_name":"Thalia","description":"TV Box","start_url":"/","display":"standalone","background_color":"#0b0b0f","theme_color":"#0b0b0f","icons":[{"src":"/icon.png","sizes":"512x512","type":"image/png"}]}"##;

struct Code {
    code: String,
    until: Instant,
    wrong: u32,
}
static CODE: Lazy<Mutex<Option<Code>>> = Lazy::new(|| Mutex::new(None));
static LOCK: Lazy<Mutex<Option<Instant>>> = Lazy::new(|| Mutex::new(None));
/// what's on, as the ui last told it
static STATE: Lazy<Mutex<Value>> = Lazy::new(|| Mutex::new(json!({})));
static SEEN: Lazy<Mutex<Option<Instant>>> = Lazy::new(|| Mutex::new(None));
/// the last lists of sources given to phones: (number, the streams as the core has them)
static LISTS: Lazy<Mutex<VecDeque<(String, Vec<Value>)>>> = Lazy::new(|| Mutex::new(VecDeque::new()));

fn port() -> Option<u16> {
    std::env::var("NOONIX_PHONE_PORT").ok()?.parse().ok()
}

fn hex(n: usize) -> Result<String> {
    let mut b = vec![0u8; n];
    getrandom::fill(&mut b).map_err(|e| anyhow!("random: {e}"))?;
    Ok(b.iter().map(|b| format!("{b:02x}")).collect())
}

fn hash(s: &str) -> String {
    use sha2::Digest;
    sha2::Sha256::digest(s.as_bytes()).iter().map(|b| format!("{b:02x}")).collect()
}

/// started with the app; tries again when the network or the port isn't there yet
pub async fn start() {
    let Some(port) = port() else { return };
    loop {
        match TcpListener::bind(("0.0.0.0", port)).await {
            Ok(l) => {
                tracing::info!("phone app on port {port}");
                app::RUNTIME.spawn(watch());
                serve(l).await;
            }
            Err(e) => tracing::warn!("phone app: {e}"),
        }
        tokio::time::sleep(Duration::from_secs(5)).await;
    }
}

/// tells the ui when phones come and go
async fn watch() {
    let mut on = false;
    loop {
        tokio::time::sleep(Duration::from_millis(500)).await;
        let now = SEEN.lock().ok().and_then(|s| *s).is_some_and(|t| t.elapsed() < QUIET);
        if now != on {
            on = now;
            app::emit("remote.active", json!({ "on": on }));
        }
    }
}

async fn serve(l: TcpListener) {
    let room = Arc::new(Semaphore::new(24));
    loop {
        let Ok((sock, from)) = l.accept().await else {
            tokio::time::sleep(Duration::from_millis(200)).await;
            continue;
        };
        if !tvserver::local(from.ip()) {
            continue;
        }
        let Ok(slot) = room.clone().try_acquire_owned() else { continue };
        tokio::spawn(async move {
            let _slot = slot;
            let _ = one(sock).await;
        });
    }
}

struct Request {
    method: String,
    path: String,
    head: String,
    body: Vec<u8>,
}

impl Request {
    fn header(&self, name: &str) -> Option<&str> {
        self.head.lines().skip(1).filter_map(|l| l.split_once(':')).find(|(k, _)| k.trim().eq_ignore_ascii_case(name)).map(|(_, v)| v.trim())
    }
}

async fn read(sock: &mut TcpStream) -> Result<Request> {
    let mut buf = Vec::new();
    let mut chunk = [0u8; 4096];
    let end = loop {
        let n = sock.read(&mut chunk).await?;
        if n == 0 {
            bail!("closed");
        }
        buf.extend_from_slice(&chunk[..n]);
        if let Some(i) = buf.windows(4).position(|w| w == b"\r\n\r\n") {
            break i + 4;
        }
        if buf.len() > MAX_REQUEST {
            bail!("too big");
        }
    };
    let head = String::from_utf8_lossy(&buf[..end]).into_owned();
    let mut first = head.lines().next().unwrap_or("").split(' ');
    let method = first.next().unwrap_or("").to_owned();
    let path = first.next().unwrap_or("").split('?').next().unwrap_or("").to_owned();
    let mut r = Request { method, path, head, body: Vec::new() };
    let len: usize = r.header("content-length").and_then(|v| v.parse().ok()).unwrap_or(0);
    if len > MAX_REQUEST {
        bail!("too big");
    }
    while buf.len() < end + len {
        let n = sock.read(&mut chunk).await?;
        if n == 0 {
            bail!("closed");
        }
        buf.extend_from_slice(&chunk[..n]);
    }
    r.body = buf[end..end + len].to_vec();
    Ok(r)
}

/// this box by its address or its home-network name; a web page elsewhere that points its own name
/// here (dns rebinding) isn't us
fn ours(host: &str) -> bool {
    let h = host.rsplit_once(':').filter(|(_, p)| p.bytes().all(|b| b.is_ascii_digit())).map_or(host, |(h, _)| h);
    let h = h.trim_matches(['[', ']']).to_ascii_lowercase();
    match h.parse::<std::net::IpAddr>() {
        Ok(ip) => tvserver::local(ip),
        Err(_) => h == "localhost" || h == "tvbox" || h == "tvbox.local" || h == "tvbox.lan" || h == "tvbox.home",
    }
}

async fn one(mut sock: TcpStream) -> Result<()> {
    let req = tokio::time::timeout(READ, read(&mut sock)).await??;
    if !req.header("host").is_some_and(ours) {
        return reply(&mut sock, "403 Forbidden", "text/plain", b"").await;
    }
    if req.method == "GET" {
        // dev: the page from a folder, edited live
        let dev = std::env::var("NOONIX_PHONE_DIR").ok();
        let file = |name: &str, built: &'static [u8]| -> Vec<u8> {
            dev.as_ref().and_then(|d| std::fs::read(std::path::Path::new(d).join(name)).ok()).unwrap_or_else(|| built.to_vec())
        };
        return match req.path.as_str() {
            "/" => reply(&mut sock, "200 OK", "text/html; charset=utf-8", &file("index.html", PAGE.as_bytes())).await,
            "/app.js" => reply(&mut sock, "200 OK", "text/javascript; charset=utf-8", &file("app.js", SCRIPT.as_bytes())).await,
            "/app.css" => reply(&mut sock, "200 OK", "text/css; charset=utf-8", &file("app.css", STYLE.as_bytes())).await,
            "/icon.png" | "/apple-touch-icon.png" | "/favicon.ico" => reply(&mut sock, "200 OK", "image/png", &file("icon.png", ICON)).await,
            "/manifest.webmanifest" => reply(&mut sock, "200 OK", "application/manifest+json", MANIFEST.as_bytes()).await,
            _ => reply(&mut sock, "404 Not Found", "text/plain", b"").await,
        };
    }
    // json only: another site's page can't send that here without asking first, and it isn't let to
    if req.method != "POST" || !req.header("content-type").is_some_and(|t| t.starts_with("application/json")) {
        return reply(&mut sock, "405 Method Not Allowed", "text/plain", b"").await;
    }
    let args: Value = serde_json::from_slice(&req.body).unwrap_or(Value::Null);
    if req.path == "/api/pair" {
        let (status, v) = pair(&args).await;
        return reply_json(&mut sock, status, &v).await;
    }
    if !known(req.header("x-tv-key").unwrap_or("")).await {
        return reply_json(&mut sock, "401 Unauthorized", &json!({ "error": "pair" })).await;
    }
    if let Ok(mut s) = SEEN.lock() {
        *s = Some(Instant::now());
    }
    let r = match req.path.as_str() {
        "/api/state" => Ok(shown(STATE.lock().map(|s| s.clone()).unwrap_or(Value::Null))),
        "/api/call" => call(&args).await,
        "/api/do" => act(&args).await,
        _ => return reply(&mut sock, "404 Not Found", "text/plain", b"").await,
    };
    match r {
        Ok(v) => reply_json(&mut sock, "200 OK", &v).await,
        Err(e) => reply_json(&mut sock, "400 Bad Request", &json!({ "error": crate::config::redact(&format!("{e:#}")) })).await,
    }
}

async fn reply_json(sock: &mut TcpStream, status: &str, v: &Value) -> Result<()> {
    reply(sock, status, "application/json", v.to_string().as_bytes()).await
}

async fn reply(sock: &mut TcpStream, status: &str, kind: &str, body: &[u8]) -> Result<()> {
    let h = format!(
        "HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {}\r\nCache-Control: no-cache\r\nReferrer-Policy: no-referrer\r\n\
         X-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\n\
         Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https://image.tmdb.org; \
         connect-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'\r\nConnection: close\r\n\r\n",
        body.len()
    );
    sock.write_all(h.as_bytes()).await?;
    sock.write_all(body).await?;
    let _ = sock.shutdown().await;
    Ok(())
}

// ---- letting a phone in

async fn phones() -> Vec<Value> {
    store::with(|c| store::get_setting(c, "app", "phones")).await.ok().flatten().and_then(|v| v.as_array().cloned()).unwrap_or_default()
}

async fn known(key: &str) -> bool {
    if key.len() != 64 {
        return false;
    }
    let h = hash(key);
    phones().await.iter().any(|p| p["key"] == h.as_str())
}

/// {} shows a code on the tv; {code} trades it for a key
async fn pair(args: &Value) -> (&'static str, Value) {
    if LOCK.lock().ok().and_then(|l| *l).is_some_and(|t| t.elapsed() < LOCKED) {
        return ("429 Too Many Requests", json!({ "error": "Too many wrong codes. Try again in a few minutes." }));
    }
    let Some(typed) = args.get("code").and_then(Value::as_str) else {
        let code = {
            let Ok(mut c) = CODE.lock() else { return ("500 Internal Server Error", json!({})) };
            // one that's still up stays (asking again doesn't bring new tries)
            if !c.as_ref().is_some_and(|c| c.until > Instant::now()) {
                let mut b = [0u8; 4];
                if getrandom::fill(&mut b).is_err() {
                    return ("500 Internal Server Error", json!({}));
                }
                *c = Some(Code { code: format!("{:04}", u32::from_le_bytes(b) % 10_000), until: Instant::now() + CODE_LIFE, wrong: 0 });
            }
            c.as_ref().map(|c| c.code.clone()).unwrap_or_default()
        };
        app::emit("remote.pair", json!({ "code": code }));
        return ("200 OK", json!({ "shown": true }));
    };
    let ok = {
        let Ok(mut c) = CODE.lock() else { return ("500 Internal Server Error", json!({})) };
        match c.as_mut().filter(|c| c.until > Instant::now()) {
            None => None,
            Some(k) if k.code == typed.trim() => {
                *c = None;
                Some(true)
            }
            Some(k) => {
                k.wrong += 1;
                if k.wrong >= TRIES {
                    *c = None;
                    if let Ok(mut l) = LOCK.lock() {
                        *l = Some(Instant::now());
                    }
                }
                Some(false)
            }
        }
    };
    match ok {
        None => ("410 Gone", json!({ "error": "That code ran out. Ask for a new one." })),
        Some(false) => ("403 Forbidden", json!({ "error": "That's not the code on the TV." })),
        Some(true) => {
            let Ok(key) = hex(32) else { return ("500 Internal Server Error", json!({})) };
            let mut list = phones().await;
            list.push(json!({ "key": hash(&key), "added": store::now() }));
            let extra = list.len().saturating_sub(PHONES);
            let v = json!(list[extra..]);
            if store::with(move |c| store::set_setting(c, "app", "phones", &v)).await.is_err() {
                return ("500 Internal Server Error", json!({ "error": "The TV couldn't save this phone." }));
            }
            app::emit("remote.paired", json!({}));
            ("200 OK", json!({ "key": key }))
        }
    }
}

// ---- what a phone may ask

/// what's on, without where its files are
fn shown(mut s: Value) -> Value {
    for list in ["subs", "audio"] {
        for t in s.get_mut(list).and_then(Value::as_array_mut).into_iter().flatten() {
            if let Some(t) = t.as_object_mut() {
                t.remove("file");
            }
        }
    }
    s
}

/// calls that only read, or change what the tv's own menus change
const CALLS: &[&str] = &[
    "home.rows", "home.row", "tmdb.search", "tmdb.suggest", "tmdb.details", "tmdb.season", "library.list", "library.state", "library.set",
    "library.scan", "library.status", "addons.list", "addons.add", "addons.remove", "addons.enable", "addons.test", "setup.accounts",
    "progress.clear",
];

async fn call(args: &Value) -> Result<Value> {
    let method = args.get("method").and_then(Value::as_str).unwrap_or("");
    let a = args.get("args").cloned().unwrap_or(json!({}));
    if method == "streams.list" {
        return sources(a).await;
    }
    // every subtitle there is for what's playing: the tracks as the tv has them, not as a phone says
    if method == "subs" {
        let tracks = STATE.lock().ok().and_then(|s| s.get("subs").cloned()).unwrap_or(json!([]));
        return rpc::dispatch("playback.allSubs", json!({ "tracks": tracks })).await;
    }
    if !CALLS.contains(&method) {
        bail!("not for phones");
    }
    rpc::dispatch(method, a).await
}

/// a title's sources as the phone shows them: no addresses (they carry keys), a number instead
async fn sources(args: Value) -> Result<Value> {
    let v = rpc::dispatch("streams.list", args).await?;
    let list = v.get("streams").and_then(Value::as_array).cloned().unwrap_or_default();
    let id = hex(8)?;
    let shown: Vec<Value> = list
        .iter()
        .take(60)
        .enumerate()
        .map(|(i, s)| {
            let mut o = json!({ "n": i });
            for k in ["addon", "title", "filename", "size", "resolution", "hdr", "codec", "audio", "source", "cached", "service", "languages", "seeders", "warn", "local"] {
                o[k] = s.get(k).cloned().unwrap_or(Value::Null);
            }
            o
        })
        .collect();
    if let Ok(mut l) = LISTS.lock() {
        l.push_back((id.clone(), list));
        while l.len() > 8 {
            l.pop_front();
        }
    }
    Ok(json!({ "list": id, "streams": shown, "hidden": v.get("hidden"), "torrents": v.get("torrents"), "torrentsAllowed": v.get("torrentsAllowed"),
               "addons": v.get("addons") }))
}

/// what the tv's ui does for a phone
const ACTS: &[&str] = &[
    "key", "home", "open", "play", "toggle", "pause", "resume", "seek", "seekTo", "stop", "next", "audio", "sub", "volume", "mute",
    "type", "subPick", "subOther", "subDelay", "subSize",
];

async fn act(args: &Value) -> Result<Value> {
    let what = args.get("act").and_then(Value::as_str).unwrap_or("");
    if !ACTS.contains(&what) {
        bail!("unknown action");
    }
    let mut a = args.clone();
    if what == "play" {
        let t = a.get("target").cloned().unwrap_or(Value::Null);
        if t.get("tmdb").and_then(Value::as_i64).is_none() {
            bail!("nothing to play");
        }
        match (a.get("list").and_then(Value::as_str), a.get("n").and_then(Value::as_u64)) {
            (Some(l), Some(n)) => {
                let s = LISTS.lock().ok().and_then(|ls| ls.iter().find(|(id, _)| id == l).and_then(|(_, v)| v.get(n as usize).cloned()));
                a["stream"] = s.ok_or_else(|| anyhow!("That list is old. Open the sources again."))?;
            }
            // the best one: known to be there before the tv leaves what it shows
            _ => {
                let v = rpc::dispatch("streams.list", t).await?;
                if v.get("streams").and_then(Value::as_array).is_none_or(|l| l.is_empty()) {
                    return Ok(json!({ "ok": false, "why": "nosources", "hidden": v.get("hidden"), "sources": v.get("addons").and_then(Value::as_array).map_or(0, |a| a.len()) }));
                }
            }
        }
    }
    app::emit("remote.do", a);
    Ok(json!({ "ok": true }))
}

// ---- the tv's ui

pub async fn ui(method: &str, args: Value) -> Result<Value> {
    match method {
        "remote.state" => {
            if let Ok(mut s) = STATE.lock() {
                *s = args;
            }
            Ok(json!({}))
        }
        // the address phones open, for the card on the tv
        "remote.info" => {
            let Some(port) = port() else { return Ok(json!({ "on": false })) };
            let Some(ip) = tvserver::address().filter(|ip| tvserver::local(*ip)) else { return Ok(json!({ "on": true, "url": "" })) };
            let url = if port == 80 { format!("http://{ip}") } else { format!("http://{ip}:{port}") };
            let svg = qrcode::QrCode::new(url.as_bytes()).map_err(|e| anyhow!("qr code: {e:?}"))?.render::<qrcode::render::svg::Color>().min_dimensions(256, 256).quiet_zone(true).build();
            Ok(json!({ "on": true, "url": url, "svg": svg, "phones": phones().await.len() }))
        }
        "remote.forget" => {
            store::with(|c| store::set_setting(c, "app", "phones", &json!([]))).await?;
            Ok(json!({}))
        }
        _ => bail!("unknown method {method}"),
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn only_this_boxs_names() {
        for ok in ["192.168.1.20", "192.168.1.20:8080", "tvbox.local", "TVBOX", "localhost:80", "127.0.0.1", "[::1]:80"] {
            assert!(super::ours(ok), "{ok}");
        }
        for no in ["evil.example", "8.8.8.8", "tvbox.local.evil.example", "evil.example:80", ""] {
            assert!(!super::ours(no), "{no}");
        }
    }
    #[test]
    fn no_file_places_for_phones() {
        let s = super::shown(serde_json::json!({ "title": "x", "subs": [{ "id": 1, "lang": "en", "file": "/home/tv/a.srt" }], "audio": [] }));
        assert_eq!(s, serde_json::json!({ "title": "x", "subs": [{ "id": 1, "lang": "en" }], "audio": [] }));
        assert_eq!(super::shown(serde_json::Value::Null), serde_json::Value::Null);
    }
    #[test]
    fn phones_cant_reach_the_rest() {
        for m in ["profiles.export", "settings.setApp", "extensions.install", "shares.add", "update.install", "remote.state", "playback.open"] {
            assert!(!super::CALLS.contains(&m));
        }
    }
}

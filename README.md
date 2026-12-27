# Thalia

A small smart TV of our own: an old laptop that starts straight into a TV interface on HDMI, controlled from a phone.
Named after the Greek Muse of comedy, whose sign is the laughing theatre mask.

- **TV:** Debian 13 and our version of [Noonix TV](https://github.com/dzeliks/noonix-tv), full screen, no desktop.
- **Phone:** a page served by the TV itself, wrapped in a small Android app. Search, play, remote, typing, subtitles, volume.
- **Sources:** Stremio add-ons and a Real-Debrid account, both added by the owner. Nothing is built in.

## What is where

| Folder | What |
|---|---|
| `tv-app/` | The TV app. First commit = the original, unchanged. Everything after it is ours. |
| `tv-app/core/src/phone_app/` | The phone page. |
| `tv-app/core/src/remote.rs` | What the phone may do on the TV, and pairing. |
| `phone-app/android/` | The Android app around the page. |
| `phone-app/art/` | Service logos and language flags. `python phone-app/art/build.py phone-app/art tv-app/core/src/phone_app/app.js` puts them into the page. |
| `phone-app/test/` | A pretend TV (`mock.mjs`) and a browser check (`look.mjs`). |
| `system/build/` | Builds the TV app and the whole system, in order `0` to `3`. |
| `system/files/` | Helpers and settings that go on the box. |
| `system/vm/` | Tries the finished system in a virtual machine. |
| `tools/` | Working on a running box. |
| `brand/` | Icon drawings. |
| `private/` | **Never in git.** Signing key and its password, the finished Android app, and `box.env`: `BOX` (address of the box), `BOX_KEY` (SSH key file), and for building the system `ZONE` (like `Europe/Paris`) and `COUNTRY` (like `FR`). |

## Everyday work

Run from Git Bash on Windows, with WSL (Ubuntu) installed.

| To | Run |
|---|---|
| Put the latest app on the phone and open it | `tools\run-phone.cmd` (T3 Code: **Run on Mobile**) |
| Put the latest version on the TV | `tools\run-tv.cmd` (T3 Code: **Update TV**), about 5 minutes |
| Update the phone page (no restart) | `bash tools/page.sh` |
| Build the TV app only | `bash tools/deploy.sh build` |
| Build it and put it on the box | `bash tools/deploy.sh`, then `bash tools/tv.sh 'systemctl restart tvbox'` |
| Run the tests | `wsl -d Ubuntu -u root -- bash tools/test-core.sh` (not while building) |
| Build the Android app | `bash phone-app/android/build.sh` |
| Copy everything to the backup card | `bash tools/tv.sh tvbox-synccard` |
| Screenshot of the TV | `bash tools/tvshot.sh tv.png` |

## The box

Lenovo YOGA 300-11IBY: Celeron N2840, 2 GB memory. It plays H.264 up to 1080p. HEVC, AV1, 10-bit and 4K are hidden,
because this chip can't play them. The main system is on the internal drive, with a backup on the memory card that starts by itself
if the main one fails.

Keep `private/tvbox.keystore` and `private/keystore.pass` safe: without them the Android app can't be updated, only
removed and installed again. On the box, services and settings still use the old working name `tvbox`.

## Licence

GPL-3.0, like Noonix TV. See [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).

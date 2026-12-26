#!/usr/bin/env bash
# Puts the latest Thalia on the TV box, restarts it there and updates the backup card. T3 Code's "Update TV" button runs this.
# Takes about 4 minutes. The TV is interrupted for a few seconds, only at the end.
set -euo pipefail
cd "$(dirname "$0")/.."
die() { echo "run-tv: $*" >&2; exit 1; }
bash tools/tv.sh true 2>/dev/null || die "can't reach the TV box. Is the laptop on, and on the home network?"
echo "== build and copy (about 4 minutes)"
bash tools/deploy.sh || die "building failed, the TV still has the version it had"
bash tools/page.sh >/dev/null || die "the phone page didn't copy"
echo "== restart the TV app"
bash tools/tv.sh 'systemctl restart tvbox; for i in $(seq 1 30); do curl -s -m 2 http://localhost/manifest.webmanifest | grep -q Thalia && exit 0; sleep 1; done; exit 1' || die "the new version didn't start. The one before it is in /root/old on the box."
echo "== backup card"
bash tools/tv.sh tvbox-synccard >/dev/null || die "the TV is updated, but the backup card isn't"
echo "== done: the TV runs the latest Thalia"

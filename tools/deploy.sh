#!/bin/bash
# Rebuilds the TV app and puts it on the TV box. The version it replaces is kept there in /root/old.
# The TV shows the new version after: bash tools/tv.sh 'systemctl restart tvbox'
set -e; export MSYS_NO_PATHCONV=1; cd "$(dirname "$0")/.."; P=$(wsl.exe -d Ubuntu -- wslpath -a "$(pwd -W)" | tr -d '\r'); mkdir -p out
wsl.exe -d Ubuntu -u root -- bash "$P/system/build/1-app.sh" > out/build.log 2>&1 || { grep -nE "error:|FAILED" out/build.log | cut -c1-250 | head; tail -3 out/build.log; exit 1; }
for f in noonix-tv noonix-tv-cli; do
  wsl.exe -d Ubuntu -u root -- cp /var/tmp/tvbox/builder/home/build/out/usr/bin/$f "$P/out/$f"; H=$(sha256sum < out/$f | cut -c1-64); [ "$1" = build ] && { echo "$f $H"; continue; }
  gzip -1 -c out/$f | bash tools/tv.sh "set -e; gunzip > /usr/bin/$f.new; [ \$(sha256sum < /usr/bin/$f.new | cut -c1-64) = $H ]; mkdir -p /root/old; cp /usr/bin/$f /root/old/$f.previous; chmod 755 /usr/bin/$f.new; mv /usr/bin/$f.new /usr/bin/$f; echo $f installed"
done

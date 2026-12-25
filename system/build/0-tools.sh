#!/bin/bash
# Unpacks debootstrap and the Debian signing keys into a private folder; nothing is installed.
set -euo pipefail
T=/var/tmp/tvbox/tools; mkdir -p $T/dl; cd $T/dl
apt-get download debootstrap debian-archive-keyring 2>&1 | tail -3
for d in *.deb; do dpkg-deb -x "$d" $T; done
ls $T/usr/sbin $T/usr/share/keyrings | head; ls -l $T/usr/share/debootstrap/scripts/trixie

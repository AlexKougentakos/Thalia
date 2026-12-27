#!/bin/bash
# Compiles tv-app/ in a clean Debian 13 chroot, as an unprivileged user. Run as root in WSL or Linux.
set -euo pipefail
R=/var/tmp/tvbox/builder; mkdir -p /var/tmp/tvbox
T=/var/tmp/tvbox/tools; export DEBOOTSTRAP_DIR=$T/usr/share/debootstrap
[ -f $R/etc/debian_version ] || $T/usr/sbin/debootstrap --keyring=$T/usr/share/keyrings/debian-archive-keyring.gpg --variant=minbase --include=ca-certificates trixie $R http://deb.debian.org/debian >/var/tmp/tvbox/builder-debootstrap.log
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/dev || { mount --bind /dev $R/dev; mount --make-private $R/dev; }
mountpoint -q $R/dev/shm || mount -t tmpfs -o mode=1777 shm $R/dev/shm
trap 'umount -l $R/dev/shm; umount -l $R/proc $R/dev' EXIT
cp /etc/resolv.conf $R/etc/resolv.conf
SRC=$(cd "$(dirname "$0")/../../tv-app" && pwd)
chroot $R sh -c 'id build >/dev/null 2>&1 || useradd -m build'
# only changed files are copied, so a rebuild only compiles what changed
mkdir -p $R/home/build/noonix; rsync -rc --delete --chmod=D755,F644 --exclude=/.git --exclude=/build612 --exclude=target $SRC/ $R/home/build/noonix/; chroot $R chown -R build:build /home/build/noonix
chroot $R env DEBIAN_FRONTEND=noninteractive bash -euc '
apt-get update -qq
apt-get install -y -qq --no-install-recommends git curl g++ cmake ninja-build pkgconf file python3 qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-declarative-private-dev qt6-shadertools-dev qt6-wayland-dev qt6-tools-dev qt6-tools-dev-tools qt6-l10n-tools libgl-dev libegl-dev libmpv-dev libsdl3-dev libwayland-dev wayland-protocols libwayland-bin python3-venv libxkbcommon-dev libvulkan-dev libfontconfig1 libdbus-1-3 >/dev/null
id build >/dev/null 2>&1 || useradd -m build
echo "PACKAGES DONE"
su - build -c "set -e
[ -x ~/.cargo/bin/cargo ] || curl -sSf --proto =https https://sh.rustup.rs | sh -s -- -y --profile minimal >/dev/null 2>&1
. ~/.cargo/env; cargo --version
cd ~/noonix
[ -d ~/aqt ] || { python3 -m venv ~/aqt; ~/aqt/bin/pip -q install aqtinstall; }
[ -d ~/qt/6.12.0 ] || ~/aqt/bin/aqt install-qt -O ~/qt linux desktop 6.12.0 linux_gcc_64 -m qtshadertools qtimageformats | tail -2
Q=\$HOME/qt/6.12.0/gcc_64; export PATH=\$Q/bin:\$PATH CMAKE_PREFIX_PATH=\$Q QMAKE=\$Q/bin/qmake LD_LIBRARY_PATH=\$Q/lib
rm -rf ~/out; cmake -S . -B build612 -G Ninja -DCMAKE_INSTALL_RPATH=/opt/qt/lib -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DNOONIX_WEBENGINE=OFF
nice cmake --build build612 -j 12 -- -k 0
DESTDIR=\$HOME/out cmake --install build612
strip --strip-unneeded ~/out/usr/bin/*; ls -l ~/out/usr/bin"
'
# cage's add-on: the app's picture straight to the screen
cp $SRC/../system/files/tvbox-direct.c $R/home/build/; chroot $R gcc -O2 -Wall -shared -fPIC -o /home/build/out/tvbox-direct.so /home/build/tvbox-direct.c
echo BUILD_OK

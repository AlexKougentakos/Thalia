#!/bin/bash
# Creates the minimal Debian 13 system for the TV box (no secrets in this step).
set -euo pipefail
R=/var/tmp/tvbox/rootfs; mkdir -p /var/tmp/tvbox
T=/var/tmp/tvbox/tools; export DEBOOTSTRAP_DIR=$T/usr/share/debootstrap
[ -f $R/etc/debian_version ] || $T/usr/sbin/debootstrap --keyring=$T/usr/share/keyrings/debian-archive-keyring.gpg --variant=minbase --include=ca-certificates,systemd-sysv,dbus trixie $R http://deb.debian.org/debian >/var/tmp/tvbox/rootfs-debootstrap.log
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount -t sysfs sys $R/sys
mountpoint -q $R/dev || mount --bind /dev $R/dev
trap 'umount -l $R/proc $R/sys $R/dev' EXIT
cp /etc/resolv.conf $R/etc/resolv.conf
cat > $R/etc/apt/sources.list <<S
deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
S
printf '#!/bin/sh\nexit 101\n' > $R/usr/sbin/policy-rc.d; chmod +x $R/usr/sbin/policy-rc.d
chroot $R env DEBIAN_FRONTEND=noninteractive bash -euc '
apt-get update -qq
apt-get install -y -qq --no-install-recommends linux-image-amd64 initramfs-tools zstd firmware-iwlwifi firmware-realtek firmware-intel-graphics intel-microcode \
 grub-efi-amd64-signed shim-signed grub-efi-amd64-bin openssh-server network-manager wpasupplicant wireless-regdb iw iproute2 iputils-ping curl \
 sudo less nano kmod udev cloud-guest-utils e2fsprogs dosfstools parted systemd-timesyncd systemd-zram-generator \
 cage seatd libpam-systemd dbus-user-session pipewire pipewire-alsa pipewire-pulse wireplumber alsa-utils rtkit \
 mesa-va-drivers libgl1-mesa-dri libegl1 libgles2 i965-va-driver vainfo mpv yt-dlp pciutils usbutils edid-decode wlr-randr grim \
 libsdl3-0 libmpv2 qt6-wayland qt6-qpa-plugins libqt6svg6 libqt6quick6 libqt6dbus6 \
 qml6-module-qtquick qml6-module-qtquick-window qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript qml6-module-qtquick-effects qml6-module-qtquick-shapes qml6-module-qtquick-layouts qml6-module-qtcore >/dev/null
apt-get clean; du -shx / | tail -1; ls /boot; ls /usr/lib/shim /usr/lib/grub/x86_64-efi-signed'
echo ROOTFS_OK

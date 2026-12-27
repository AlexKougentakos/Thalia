#!/bin/bash
# Configures the system, adds Noonix, and produces the card image + boot loader files.
# usage: 3-image.sh <wifi.nmconnection> <ssh public key file> <out dir>
set -euo pipefail
WIFI=$1; KEY=$2; OUT=$3
# optional: ZONE (time zone) and COUNTRY (Wi-Fi rules) for the box
P=$(dirname "$0")/../../private/box.env; [ ! -f "$P" ] || . "$P"; ZONE=${ZONE:-Etc/UTC}; COUNTRY=${COUNTRY:-00}
W=/var/tmp/tvbox; R=$W/rootfs; B=$W/builder/home/build/out
umount -l $R/proc $R/sys $R/dev 2>/dev/null || true
install -m755 $B/usr/bin/noonix-tv $B/usr/bin/noonix-tv-cli $R/usr/bin/
mkdir -p $R/usr/share/icons $R/usr/share/doc/noonix-tv; cp -r $B/usr/share/icons/. $R/usr/share/icons/; cp $B/usr/share/licenses/noonix-tv/LICENSE $R/usr/share/doc/noonix-tv/

# the official Qt 6.12 the app was built with: only the parts it uses
Q=$W/builder/home/build/qt/6.12.0/gcc_64; D=$R/opt/qt; rm -rf $D; mkdir -p $D/lib $D/plugins $D/qml
cp -a $Q/lib/libQt6*.so.* $Q/lib/libicu*.so.* $D/lib/; rm -f $D/lib/libQt6{Designer,Test,QuickTest,Help,Sql,PrintSupport,QuickControls2,QuickDialogs2}*
for n in platforms wayland-decoration-client wayland-graphics-integration-client wayland-shell-integration imageformats iconengines tls networkinformation; do [ -d $Q/plugins/$n ] && cp -a $Q/plugins/$n $D/plugins/; done
find $D/plugins/platforms -type f ! -name 'libqwayland*' ! -name 'libqoffscreen*' -delete
cp -a $Q/qml/QtQml $Q/qml/QtCore $Q/qml/QtQuick $D/qml/; rm -rf $D/qml/QtQuick/{Controls,Dialogs,VirtualKeyboard,Templates,NativeStyle,Pdf}
cp $Q/qml/*.qmltypes $D/qml/ 2>/dev/null || true; du -sh $D

echo tvbox > $R/etc/hostname
printf '127.0.0.1 localhost\n127.0.1.1 tvbox\n::1 localhost ip6-localhost\n' > $R/etc/hosts
ln -sf /usr/share/zoneinfo/$ZONE $R/etc/localtime; echo $ZONE > $R/etc/timezone
echo 'LABEL=TVROOT / ext4 noatime,commit=30,errors=remount-ro 0 1' > $R/etc/fstab
rm -f $R/etc/resolv.conf $R/usr/sbin/policy-rc.d; : > $R/etc/machine-id

# access: root over ssh with the key only
install -d -m700 $R/root/.ssh; install -m600 $KEY $R/root/.ssh/authorized_keys
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin prohibit-password\n' > $R/etc/ssh/sshd_config.d/10-tvbox.conf
rm -f $R/etc/ssh/ssh_host_*

# network
install -d -m700 $R/etc/NetworkManager/system-connections
install -m600 $WIFI $R/etc/NetworkManager/system-connections/home.nmconnection
printf '[connection]\nwifi.powersave=2\n[device]\nwifi.scan-rand-mac-address=no\n' > $R/etc/NetworkManager/conf.d/tvbox.conf
echo "options cfg80211 ieee80211_regdom=$COUNTRY" > $R/etc/modprobe.d/regdom.conf

# appliance behaviour: lid closed keeps running, never sleeps
mkdir -p $R/etc/systemd/logind.conf.d $R/etc/systemd/journald.conf.d
printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandleLidSwitchDocked=ignore\nIdleAction=ignore\n' > $R/etc/systemd/logind.conf.d/tvbox.conf
printf '[Journal]\nStorage=persistent\nSystemMaxUse=50M\n' > $R/etc/systemd/journald.conf.d/tvbox.conf
printf '[zram0]\nzram-size = ram\ncompression-algorithm = zstd\n' > $R/etc/systemd/zram-generator.conf
printf 'vm.swappiness=150\nvm.page-cluster=0\n' > $R/etc/sysctl.d/90-tvbox.conf
printf '#!/bin/sh\nset -e\nP=$(findmnt -no SOURCE /); D=/dev/$(lsblk -no PKNAME $P); N=$(cat /sys/class/block/$(basename $P)/partition)\ngrowpart $D $N || true\nresize2fs $P\nsystemctl disable tvbox-grow.service\n' > $R/usr/local/sbin/tvbox-grow; chmod 755 $R/usr/local/sbin/tvbox-grow
cat > $R/etc/systemd/system/tvbox-grow.service <<U
[Unit]
Description=Use the whole card
After=local-fs.target
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/tvbox-grow
[Install]
WantedBy=multi-user.target
U
mkdir -p $R/etc/systemd/system.conf.d; printf '[Manager]\nRuntimeWatchdogSec=60\n' > $R/etc/systemd/system.conf.d/watchdog.conf
cat > $R/etc/systemd/system/ssh-hostkeys.service <<U
[Unit]
Description=Create this device's own SSH keys
Before=ssh.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key
[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A
[Install]
WantedBy=multi-user.target
U
printf 'auth required pam_permit.so\naccount required pam_permit.so\nsession required pam_env.so\nsession required pam_unix.so\nsession required pam_systemd.so\n' > $R/etc/pam.d/tvbox
cat > $R/etc/default/tvbox <<U
XDG_SESSION_TYPE=wayland
QT_QPA_PLATFORM=wayland
LIBVA_DRIVER_NAME=i965
WLR_NO_HARDWARE_CURSORS=0
LD_PRELOAD=/usr/local/lib/tvbox-direct.so
NOONIX_LOWRAM=1
NOONIX_MPV_OPTS=profile=fast,hwdec=vaapi
NOONIX_VIDEO_BITS=8
NOONIX_PHONE_PORT=80
NOONIX_PHONE_DIR=/usr/share/tvbox-phone
NOONIX_POWER_FILE=/run/tvbox/power
XCURSOR_THEME=blank
XCURSOR_SIZE=24
U
cat > $R/etc/systemd/system/tvbox.service <<U
[Unit]
Description=TV interface
After=systemd-user-sessions.service network.target sound.target
Conflicts=getty@tty1.service
After=getty@tty1.service
StartLimitIntervalSec=0
[Service]
User=tv
PAMName=tvbox
TTYPath=/dev/tty1
TTYReset=yes
TTYVHangup=yes
TTYVTDisallocate=yes
StandardInput=tty-force
StandardOutput=journal
StandardError=journal
UtmpIdentifier=tty1
UtmpMode=user
EnvironmentFile=/etc/default/tvbox
ExecStart=/usr/bin/cage -s -m last -- /usr/bin/noonix-tv
Restart=always
RestartSec=3
[Install]
WantedBy=graphical.target
U

# start-up helpers: wait for the graphics driver, keep the Wi-Fi connected, watch the interface
S=$(cd "$(dirname "$0")/../files" && pwd); install -m755 $S/tvbox-wifi $S/tvbox-watch $S/tvbox-gpu $S/tvbox-bootok $S/tvbox-screen $S/tvbox-power $R/usr/local/sbin/; install -m644 $S/tvbox-*.service $S/tvbox-power.path $R/etc/systemd/system/; install -Dm755 $B/tvbox-direct.so $R/usr/local/lib/tvbox-direct.so; install -Dm644 $S/tvbox-power.conf $R/etc/tmpfiles.d/tvbox-power.conf
mkdir -p $R/etc/systemd/system/tvbox.service.d; printf '[Service]\nExecStartPre=+/usr/local/sbin/tvbox-gpu\nTimeoutStopSec=8\n' > $R/etc/systemd/system/tvbox.service.d/gpu.conf

# starts silent (turn the sound on with tvbox-sound): muted player, no beeps
echo NOONIX_MUTE=1 >> $R/etc/default/tvbox
mkdir -p $R/etc/wireplumber/wireplumber.conf.d
printf 'wireplumber.settings = {\n  device.routes.default-sink-volume = 1.0\n}\n' > $R/etc/wireplumber/wireplumber.conf.d/10-silent.conf
mkdir -p $R/etc/pipewire/pipewire.conf.d; cp $S/10-tv-off.conf $R/etc/pipewire/pipewire.conf.d/
cp $S/20-tv-sound.conf $R/etc/wireplumber/wireplumber.conf.d/; install -m755 $S/tvbox-sound $R/usr/local/sbin/
printf 'blacklist pcspkr\nblacklist snd_pcsp\n' > $R/etc/modprobe.d/no-beep.conf

# the Realtek card reader must work before the root filesystem is mounted
printf 'xhci_pci\nehci_pci\nrtsx_usb\nrtsx_usb_sdmmc\nmmc_block\nsdhci_acpi\next4\ni915\n' > $R/etc/initramfs-tools/modules
echo 'COMPRESS=xz' > $R/etc/initramfs-tools/conf.d/tvbox
# only this laptop's processor update (Celeron N2840, signature 0x30678)
printf 'IUCODE_TOOL_INITRAMFS=yes\nIUCODE_TOOL_SCANCPUS=no\nIUCODE_TOOL_EXTRA_OPTIONS="-s 0x30678"\n' > $R/etc/default/intel-microcode

cp $S/blankcursor.py $S/tvbox.avahi $R/root/; mkdir -p $R/usr/share/tvbox-phone; cp $S/../../tv-app/core/src/phone_app/* $R/usr/share/tvbox-phone/
mount -t proc proc $R/proc; mount -t sysfs sys $R/sys; mount --bind /dev $R/dev; cp /etc/resolv.conf $R/etc/resolv.conf
trap 'umount -l $R/proc $R/sys $R/dev 2>/dev/null || true' EXIT
chroot $R env DEBIAN_FRONTEND=noninteractive bash -euc '
apt-get update -qq; apt-get install -y -qq --no-install-recommends fonts-dejavu-core avahi-daemon wlr-randr python3-minimal fdisk xz-utils efibootmgr libxkbcommon0 libwayland-cursor0 libwayland-egl1 libfontconfig1 libdbus-1-3 libvulkan1 >/dev/null; P=$(dpkg-query -W -f "\${Package}\n" | grep -E "^(libqt6|qt6-|qml6-)" || true); [ -z "$P" ] || apt-get purge -y -qq $P >/dev/null; apt-get clean
python3 /root/blankcursor.py; rm /root/blankcursor.py; echo net.ipv4.ip_unprivileged_port_start=80 > /etc/sysctl.d/91-phone.conf; mkdir -p /etc/avahi/services; mv /root/tvbox.avahi /etc/avahi/services/tvbox.service
id tv >/dev/null 2>&1 || useradd -m -s /bin/bash -G video,render,audio,input tv
passwd -l root >/dev/null
systemctl enable -q tvbox-power.path tvbox tvbox-wifi tvbox-watch tvbox-bootok tvbox-screen tvbox-grow ssh-hostkeys ssh NetworkManager systemd-timesyncd; systemctl disable -q seatd 2>/dev/null || true
echo /opt/qt/lib > /etc/ld.so.conf.d/tvbox-qt.conf; ldconfig
systemctl set-default -q graphical.target; systemctl mask -q sleep.target suspend.target hibernate.target hybrid-sleep.target getty@tty1.service
echo "--- missing libraries:"; { ldd /usr/bin/noonix-tv; find /opt/qt -name "*.so*" -type f | xargs -n1 ldd 2>/dev/null; } | grep "not found" | sort | uniq -c || echo none
update-initramfs -u -k all 2>&1 | tail -3
lsinitramfs /boot/initrd.img-* | grep -E "rtsx_usb|mmc_block" 
'
sync; umount -l $R/proc $R/sys $R/dev; trap - EXIT; rm -f $R/etc/resolv.conf; ln -s /run/NetworkManager/resolv.conf $R/etc/resolv.conf
rm -rf $R/var/lib/apt/lists/* $R/var/cache/apt/*.bin $R/var/log/*.log

# boot loader files for the internal EFI partition (signed shim + grub, kernel, initrd)
E=$OUT/esp/EFI; rm -rf $OUT/esp; mkdir -p $E/tvbox $E/debian
cp $R/usr/lib/shim/shimx64.efi.signed $E/tvbox/shimx64.efi; cp $R/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed $E/tvbox/grubx64.efi
cp $R/boot/vmlinuz-* $E/tvbox/vmlinuz; cp $R/boot/initrd.img-* $E/tvbox/initrd.img
cat > $E/debian/grub.cfg <<U
set timeout=0
search --no-floppy --file --set=root /EFI/tvbox/vmlinuz
linux /EFI/tvbox/vmlinuz root=LABEL=TVROOT rootwait ro quiet loglevel=3 vt.global_cursor_default=0 panic=20
initrd /EFI/tvbox/initrd.img
boot
U
# card image: one GPT disk with one ext4 partition
U=$(du -sm $R | cut -f1); S=$((U + U/10 + 400)); I=$W/tvbox.img; rm -f $I $W/root.ext4
truncate -s ${S}M $W/root.ext4; mkfs.ext4 -q -L TVROOT -E lazy_itable_init=0 -d $R $W/root.ext4
truncate -s $((S+2))M $I; printf 'label: gpt\nstart=2048, size=%s, type=L, name=tvroot\n' $((S*2048)) | sfdisk -q $I
dd if=$W/root.ext4 of=$I bs=1M seek=1 conv=notrunc,sparse status=none; rm $W/root.ext4; sync
e2fsck -fn $I?offset=1048576 >/dev/null && echo FS_OK
sha256sum $I | tee $OUT/tvbox.img.sha256; stat -c '%s bytes' $I
gzip -1 -c $I > $W/tvbox.img.gz; cp $W/tvbox.img.gz $OUT/tvbox.img.gz; rm $W/tvbox.img.gz; ls -l $OUT/tvbox.img.gz; du -ch $E/*/* 
echo IMAGE_OK

set -e; R=/var/tmp/tvbox/builder
mountpoint -q $R/proc || mount -t proc proc $R/proc; mountpoint -q $R/dev || mount --bind /dev $R/dev; trap 'umount -l $R/proc $R/dev' EXIT
rm -f $R/etc/resolv.conf; cat /etc/resolv.conf > $R/etc/resolv.conf
chroot $R env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends qemu-system-x86 qemu-system-gui- ovmf ipxe-qemu >/dev/null 2>$R/tmp/qemu.log || { tail -5 $R/tmp/qemu.log; exit 1; }
ls $R/usr/share/OVMF; ls $R/usr/bin/qemu-system-x86_64

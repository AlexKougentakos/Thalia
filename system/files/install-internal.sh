#!/bin/bash
# Runs on the laptop, started from the memory card: replaces Windows on the internal drive with the TV system.
set -euo pipefail; D=/dev/mmcblk0; S=$(dirname "$(readlink -f "$0")")
[ "$(findmnt -no LABEL /)" = TVROOT ] || { echo "not running from the card"; exit 1; }
[ "$(cat /sys/block/mmcblk0/device/type)" = MMC ] && [ "$(cat /sys/block/mmcblk0/device/name)" = SDW32G ] || { echo "unexpected drive"; exit 1; }
[ "$(findmnt -no SOURCE / | cut -c1-12)" != $D ] || exit 1; ! grep -q "^$D" /proc/mounts || { echo "drive in use"; exit 1; }
[ "$(lsblk -no FSTYPE ${D}p2)" = vfat ] || { echo "boot partition not where expected"; exit 1; }
printf 'MODULES=dep\nCOMPRESS=zstd\n' > /etc/initramfs-tools/conf.d/tvbox; update-initramfs -u -k $(uname -r)  # small enough for two copies
mkdir -p /root/old; E=$(mktemp -d)
if [ ! -e /root/old/esp.tgz ]; then sfdisk -d $D > /root/old/partitions.sfdisk; mount -o ro ${D}p2 $E; tar czf /root/old/esp.tgz -C $E .; umount $E; efibootmgr -v > /root/old/efi.txt; sync; fi
N=$(sfdisk -d $D | sed -nE "s#^${D}p([0-9]+) .*name=\"tvos\".*#\1#p")
if [ -z "$N" ]; then
  START=$(sfdisk -d $D | sed -nE "s#^${D}p3 *: start= *([0-9]+).*#\1#p"); [ "$START" -gt 0 ]
  sfdisk -q --delete $D 1 3 4; echo "start=$START, type=L, name=tvos" | sfdisk -q --append $D; udevadm settle; partprobe $D; udevadm settle
  N=$(sfdisk -d $D | sed -nE "s#^${D}p([0-9]+) .*name=\"tvos\".*#\1#p")
fi
[ -n "$N" ] && [ "$N" != 2 ] && [ -b ${D}p$N ]; echo "system partition: ${D}p$N"
blkdiscard -f ${D}p$N 2>/dev/null || true; wipefs -qa ${D}p$N; mkfs.ext4 -q -F -L TVOS -m 1 ${D}p$N; M=$(mktemp -d); mount -o noatime ${D}p$N $M
tar cf - --one-file-system --exclude=./opt/test --exclude=./root/old --exclude=./root/soak.log --exclude=./var/cache/apt/archives --exclude='./var/log/journal/*' --exclude=./tmp/* -C / . | tar xpf - -C $M
printf 'LABEL=TVOS / ext4 noatime,commit=60,errors=remount-ro 0 1\nLABEL=TVROOT /card ext4 noatime,nofail,x-systemd.device-timeout=10 0 2\ntmpfs /var/tmp tmpfs nosuid,nodev 0 0\n' > $M/etc/fstab
mkdir -p $M/card /tvdata; install -d -o tv -g tv /tvdata/cache /tvdata/state $M/card/tvdata $M/card/tvdata/cache $M/card/tvdata/state
printf '[Journal]\nStorage=volatile\nRuntimeMaxUse=20M\n' > $M/etc/systemd/journald.conf.d/tvbox.conf
printf 'XDG_CACHE_HOME=/card/tvdata/cache\nXDG_STATE_HOME=/card/tvdata/state\n' >> $M/etc/default/tvbox
mkdir -p $M/etc/systemd/system/tvbox.service.d; printf '[Unit]\nAfter=card.mount\n[Service]\nExecStartPre=+/usr/local/sbin/tvbox-gpu\nTimeoutStopSec=8\n' > $M/etc/systemd/system/tvbox.service.d/card.conf
install -m755 $S/tvbox-bootok $S/tvbox-esp $M/usr/local/sbin/; install -m644 $S/tvbox-bootok.service $M/etc/systemd/system/; ln -sf /etc/systemd/system/tvbox-bootok.service $M/etc/systemd/system/multi-user.target.wants/
mkdir -p $M/etc/initramfs/post-update.d $M/etc/kernel/postinst.d; for h in initramfs/post-update.d kernel/postinst.d; do printf '#!/bin/sh\nexec /usr/local/sbin/tvbox-esp\n' > $M/etc/$h/zz-tvbox; chmod 755 $M/etc/$h/zz-tvbox; done
sync; umount $M; e2fsck -fp ${D}p$N || [ $? -le 1 ]
mount ${D}p2 $E; mkdir -p $E/EFI/tvbox/backup $E/EFI/debian; for d in $E/EFI/tvbox $E/EFI/tvbox/backup; do rm -f $d/initrd.img; cp /boot/vmlinuz-$(uname -r) $d/vmlinuz; cp /boot/initrd.img-$(uname -r) $d/initrd.img; done; cp $S/grub.cfg $E/EFI/debian/grub.cfg; grub-editenv $E/EFI/tvbox/grubenv create; grub-editenv $E/EFI/tvbox/grubenv set tries=0
rm -rf $E/EFI/Microsoft $E/EFI/Boot $E/EFI/BOOT; mkdir $E/EFI/BOOT; cp $E/EFI/tvbox/shimx64.efi $E/EFI/BOOT/BOOTX64.EFI; cp $E/EFI/tvbox/grubx64.efi $E/EFI/BOOT/grubx64.efi
sync; ls -lR $E/EFI | grep -vE '^total|^d|^$'; df -h $E | tail -1; umount $E; fatlabel ${D}p2 TVESP
T=$(efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? *TV box.*/\1/p' | head -1); [ -n "$T" ]
for w in $(efibootmgr | sed -nE 's/^Boot([0-9A-F]{4})\*? *Windows Boot Manager.*/\1/p'); do efibootmgr -q -b $w -B; done
O=$(efibootmgr | sed -n 's/^BootOrder: //p' | tr , '\n' | grep -vx "$T" | paste -sd,); efibootmgr -q -o "$T${O:+,$O}"; efibootmgr -v | cut -c1-110
rmdir $M $E; sync; echo INSTALL_OK

#!/bin/bash
# Turns the result of 3-image.sh into <out dir>/thalia.img.gz: a card or USB stick made from it starts by itself
# on a 64-bit PC with UEFI, without touching the PC's own drive. Run as root, after 3-image.sh.
# usage: 4-card.sh <out dir>
set -euo pipefail
OUT=$1; W=/var/tmp/tvbox; R=$W/rootfs; I=$W/thalia.img; ESP=128   # MB for the boot files
ROOT=$(( $(stat -c %s $W/tvbox.img)/1048576 - 2 ))
M=$(mktemp -d); trap 'umount $M 2>/dev/null || true; rmdir $M; rm -f $R/tmp/esp.img $I' EXIT
truncate -s ${ESP}M $R/tmp/esp.img; chroot $R mkfs.vfat -F32 -n THALIA /tmp/esp.img >/dev/null
mount -o loop $R/tmp/esp.img $M; mkdir -p $M/EFI/BOOT; cp -r $OUT/esp/EFI/. $M/EFI/
cp $M/EFI/tvbox/shimx64.efi $M/EFI/BOOT/BOOTX64.EFI; cp $M/EFI/tvbox/grubx64.efi $M/EFI/BOOT/; umount $M
# the system comes last, so tvbox-grow can stretch it over the rest of the card
rm -f $I; truncate -s $((ESP+ROOT+2))M $I
printf 'label: gpt\nstart=2048, size=%s, type=U, name=boot\nstart=%s, size=%s, type=L, name=tvroot\n' $((ESP*2048)) $(((ESP+1)*2048)) $((ROOT*2048)) | sfdisk -q $I
dd if=$R/tmp/esp.img of=$I bs=1M seek=1 conv=notrunc,sparse status=none
dd if=$W/tvbox.img of=$I bs=1M skip=1 seek=$((ESP+1)) count=$ROOT conv=notrunc,sparse status=none
e2fsck -fn "$I?offset=$(((ESP+1)*1048576))" >/dev/null && echo FS_OK
gzip -1 -c $I > $OUT/thalia.img.gz; (cd $OUT; sha256sum thalia.img.gz | tee thalia.img.gz.sha256); ls -l $OUT/thalia.img.gz
echo CARD_OK

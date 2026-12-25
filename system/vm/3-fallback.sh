# VM test disk: ESP + TVOS (copy of the system) and the card image as second disk
set -e; P=$1; TRIES=$2; W=/var/tmp/tvbox; B=$W/builder; V=$B/tmp/vm2; pkill -f 'qemu-system-x86_64 -machine q35' || true; sleep 1
if [ ! -f $V/int.img ]; then mkdir -p $V; cp $B/usr/share/OVMF/OVMF_VARS_4M.ms.fd $V/vars.fd; truncate -s 2400M $V/int.img
 printf 'label: gpt\nstart=2048,size=204800,type=U\nstart=206848,type=L\n' | sfdisk -q $V/int.img; L=$(losetup -fP --show $V/int.img)
 chroot $W/rootfs true; mount --bind /dev $W/rootfs/dev; chroot $W/rootfs mkfs.vfat -F32 -n TVESP ${L}p1 >/dev/null; umount -l $W/rootfs/dev
 dd if=$W/tvbox.img of=${L}p2 bs=1M skip=1 count=$(( $(stat -c %s $W/tvbox.img)/1048576 - 2 )) status=none; e2fsck -fp ${L}p2 >/dev/null || true; e2label ${L}p2 TVOS
 mkdir -p $V/m; mount ${L}p2 $V/m; sed -i 's/LABEL=TVROOT/LABEL=TVOS/' $V/m/etc/fstab; install -m755 $P/system/files/tvbox-bootok $P/system/files/tvbox-esp $V/m/usr/local/sbin/; cp $P/system/files/tvbox-bootok.service $V/m/etc/systemd/system/; ln -sf /etc/systemd/system/tvbox-bootok.service $V/m/etc/systemd/system/multi-user.target.wants/; umount $V/m; losetup -d $L; fi
L=$(losetup -fP --show $V/int.img); mkdir -p $V/m; mount ${L}p1 $V/m; mkdir -p $V/m/EFI/BOOT $V/m/EFI/debian; cp -r $P/out/esp/EFI/tvbox $V/m/EFI/; cp $P/out/esp/EFI/tvbox/shimx64.efi $V/m/EFI/BOOT/BOOTX64.EFI; cp $P/out/esp/EFI/tvbox/grubx64.efi $V/m/EFI/BOOT/; cp $P/system/files/grub.cfg $V/m/EFI/debian/
$B/usr/bin/true; chroot $W/rootfs grub-editenv - create >/dev/null 2>&1 || true
{ printf '# GRUB Environment Block\ntries=%s\n' $TRIES; head -c 1024 /dev/zero | tr '\0' '#'; } | head -c 1024 > $V/m/EFI/tvbox/grubenv; sync; umount $V/m; losetup -d $L
ln -f $W/tvbox.img $V/card.img; mountpoint -q $B/proc || mount -t proc proc $B/proc; mountpoint -q $B/dev || mount --bind /dev $B/dev; trap 'umount -l $B/proc $B/dev' EXIT
chroot $B timeout 900 qemu-system-x86_64 -machine q35,smm=on,accel=kvm -global driver=cfi.pflash01,property=secure,value=on -cpu Westmere -smp 2 -m 1950 \
 -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd -drive if=pflash,format=raw,unit=1,file=/tmp/vm2/vars.fd \
 -drive file=/tmp/vm2/int.img,format=raw,if=virtio -drive file=/tmp/vm2/card.img,format=raw,if=virtio,snapshot=on -device virtio-vga -display none -nic user,model=e1000,hostfwd=tcp::2222-:22 -serial file:/tmp/vm2/serial.log

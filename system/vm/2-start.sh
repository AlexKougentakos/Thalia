set -e; P=$1; W=/var/tmp/tvbox; R=$W/builder; V=$R/tmp/vm; rm -rf $V; mkdir -p $V/esp/EFI/BOOT
cp -r $P/out/esp/EFI/. $V/esp/EFI/; cp $V/esp/EFI/tvbox/shimx64.efi $V/esp/EFI/BOOT/BOOTX64.EFI; cp $V/esp/EFI/tvbox/grubx64.efi $V/esp/EFI/BOOT/
cp $R/usr/share/OVMF/OVMF_VARS_4M.ms.fd $V/vars.fd; ln $W/tvbox.img $V/disk.img
mountpoint -q $R/proc || mount -t proc proc $R/proc; mountpoint -q $R/dev || mount --bind /dev $R/dev
trap 'umount -l $R/proc $R/dev' EXIT
chroot $R timeout 1500 qemu-system-x86_64 -machine q35,smm=on,accel=kvm -global driver=cfi.pflash01,property=secure,value=on -cpu Westmere -smp 2 -m 1950 \
 -drive if=pflash,format=raw,unit=0,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.ms.fd -drive if=pflash,format=raw,unit=1,file=/tmp/vm/vars.fd \
 -drive file=fat:rw:/tmp/vm/esp,format=raw,if=none,id=e -device ahci,id=a -device ide-hd,drive=e,bus=a.0,bootindex=1 \
 -drive file=/tmp/vm/disk.img,format=raw,if=virtio,snapshot=on -device virtio-vga,xres=1920,yres=1080 -display none -device usb-ehci -device usb-kbd \
 -audiodev none,id=n -device intel-hda -device hda-duplex,audiodev=n \
 -nic user,model=e1000,hostfwd=tcp::2222-:22 -monitor unix:/tmp/vm/mon,server,nowait -serial file:/tmp/vm/serial.log

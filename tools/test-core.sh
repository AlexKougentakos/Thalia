# runs the tests of the new parts (and the library's own) in the build system. Needs one build first; not while building.
R=/var/tmp/tvbox/builder; mountpoint -q $R/proc || mount -t proc proc $R/proc; mountpoint -q $R/dev || { mount --bind /dev $R/dev; mount --make-private $R/dev; }
trap 'umount -l $R/proc $R/dev' EXIT
SRC=$(cd "$(dirname "$0")/../tv-app" && pwd); rsync -rc --delete --chmod=D755,F644 --exclude=/.git --exclude=/build612 --exclude=target $SRC/ $R/home/build/noonix/; chroot $R chown -R build:build /home/build/noonix
chroot $R su - build -c '. ~/.cargo/env; cd noonix/core && CARGO_TARGET_DIR=$HOME/testtarget nice cargo test --lib --no-default-features -- remote:: realdebrid:: library:: shares:: home:: tmdb:: 2>&1 | tail -60'

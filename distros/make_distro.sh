#!/usr/bin/env bash
# ./make_distro.sh <distro> [wiiu/wiiusmp]
# ./make_distro.sh adelie wiiusmp
set -euo pipefail

DISTRO_DIR=${1}
TYPE=${2-wiiu}

if [ ! -f "$DISTRO_DIR"/build.sh ]; then
	>&2 echo "Could not find $DISTRO_DIR/build.sh!"
	exit 1
fi
pushd "$DISTRO_DIR" || exit

: "${NO_BOOTSTRAP_DEVS:=0}"

ROOTFS=./rootfs
CACHE=./cache-$TYPE
export CACHE

mkdir -p "$ROOTFS"/{dev,sys,proc} "$CACHE"

target-mount() {
        mount -t proc  none "$ROOTFS/proc"
        mount --make-rslave "$ROOTFS/proc"
        mount -t sysfs none "$ROOTFS/sys"
        mount --make-rslave "$ROOTFS/sys"

        mount --rbind  /dev "$ROOTFS/dev"
        mount --make-rslave "$ROOTFS/dev"
}
target-umount() {
	umount -l "$ROOTFS"/{sys,proc}
        umount -l "$ROOTFS"/dev
}

source build.sh
echo "==> Initialising target..."
target-prebootstrap
echo "==> Installing system ($DISTRO_ID)..."
if [ "$NO_BOOTSTRAP_DEVS" != "1" ] ; then
trap 'target-unmount' ERR SIGINT SIGTERM SIGQUIT EXIT
target-mount
fi
target-bootstrap
if [ "$NO_BOOTSTRAP_DEVS" != "1" ] ; then
target-umount
trap - ERR SIGINT SIGTERM SIGQUIT EXIT
fi
echo "==> Installing kernel..."
../install_kernel.sh "$ROOTFS" "$TYPE"
KVER=$(cat "$ROOTFS/boot/vmlinux.kver")
export KVER

echo "==> Setting up distro..."
echo "  > Adding rootfs_enlarge..."
mkdir -p "$ROOTFS"/usr/local/share/linux-wiiu
cp ../rootfs_enlarge.sh "$ROOTFS"/usr/local/share/linux-wiiu/rootfs_enlarge.sh
chmod +x "$ROOTFS"/usr/local/share/linux-wiiu/rootfs_enlarge.sh

echo "  > Changing hostname..."
echo "wiiu" > "$ROOTFS"/etc/hostname
sed -i "s/\tlocalhost/\tlocalhost $(cat $ROOTFS/etc/hostname)/g" "$ROOTFS"/etc/hosts

target-setup

echo "  > Entering system..."
trap 'target-umount' ERR SIGINT SIGTERM SIGQUIT EXIT
target-mount
target-chroot
target-umount
trap - ERR SIGINT SIGTERM SIGQUIT EXIT

echo "  > Install done!"
echo "==> Packaging tarball..."

TARBALLNAME=$DISTRO_ID-$TYPE-$(date -I)

tar --preserve-permissions --acls --xattrs -cJf "./$TARBALLNAME.tar.xz" -C "$ROOTFS" .

echo "==> Done! $TARBALLNAME.tar.xz"

../make_image.sh "$ROOTFS" "./$TARBALLNAME" || echo "make_image failed, skipping. To try again, run [sudo] ../make_image.sh $ROOTFS ./$TARBALLNAME"

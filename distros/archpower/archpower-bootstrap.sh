#!/bin/bash
set -euo pipefail

{
    type=ppc
    # type=smp

    mkdir -p ./rootfs/usr/share/pacman ./cache
    newroot="./rootfs"

    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 0755 -p "$newroot"/var/{cache/pacman/pkg,lib/pacman,log} "$newroot"/{dev,run,etc/pacman.d}
    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 1777 -p "$newroot"/tmp
    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 0555 -p "$newroot"/{sys,proc}
    
    cp -r ./keyrings $newroot/usr/share/pacman
    if [ "$type" == "smp" ] ; then
        cp ./pacman-espresso.conf $newroot/etc/pacman.conf
    else
        cp ./pacman.conf $newroot/etc/pacman.conf
    fi

    target-pacman-key() {
        command pacman-key --config "$newroot/etc/pacman.conf" --gpgdir "$newroot/etc/pacman.d/gnupg" "$@"
    }
    target-pacman() {
        command pacman --arch "powerpc" --root "$newroot" \
            --config "$newroot/etc/pacman.conf" --gpgdir "$newroot/etc/pacman.d/gnupg" \
            --cachedir "./cache" "$@"
    }

    target-pacman-key --init
    target-pacman-key --add keyrings/archpower.gpg
    keys="$(cut -d ':' -f 1 ./keyrings/archpower-trusted)"
    for key in $keys; do
        target-pacman-key --lsign-key "$key"
    done

    target-mount() {
        trap ">&2 echo RUN '[sudo] umount -l ./rootfs/{dev,sys,proc}' NOW" ERR SIGINT SIGTERM SIGQUIT
        mount -t proc  none "./rootfs/proc"
        mount --make-rslave "./rootfs/proc"
        mount -t sysfs none "./rootfs/sys"
        mount --make-rslave "./rootfs/sys"
        mount --rbind  /dev "./rootfs/dev"
        mount --make-rslave "./rootfs/dev"
    }
    target-umount() {
        umount -l ./rootfs/{dev,sys,proc}
        trap - ERR SIGINT SIGTERM SIGQUIT
    }

    target-mount
    target-pacman --noconfirm -Sy base dracut
    target-pacman --noconfirm -S networkmanager bluez usbmuxd
    target-umount

echo "==> Installing kernel..."
../install_kernel.sh ./rootfs "$type"
KVER=$(cat rootfs/boot/vmlinux.kver)

#let's go!
echo "==> Setting up distro..."

echo "  > Adding rootfs_enlarge..."
mkdir -p ./rootfs/usr/local/share/linux-wiiu
cp ../rootfs_enlarge.sh ./rootfs/usr/local/share/linux-wiiu/rootfs_enlarge.sh
chmod +x ./rootfs/usr/local/share/linux-wiiu/rootfs_enlarge.sh

echo "  > Changing hostname..."
echo "wiiu" > ./rootfs/etc/hostname

echo "  > Entering system..."
target-mount
cat << ch_EOF | chroot ./rootfs/ /bin/bash -i
source /etc/profile

useradd wiiu -s /bin/bash -m
cat << EOF | chpasswd
root:wiiu
wiiu:wiiu
EOF
chage -d 0 root
chage -d 0 wiiu

dracut --kver $KVER
echo "initrd /boot/initramfs-$KVER.img" >> /boot/petitboot.conf

ch_EOF
target-umount

echo "  > Install done!"
echo "==> Packaging tarball..."

TARBALLNAME=archpower-wiiu$type-$(date -I)

cd ./rootfs/
tar --preserve-permissions --acls --xattrs -cJf "../$TARBALLNAME.tar.xz" .
cd ../

echo "==> Done! $TARBALLNAME.tar.xz"

../make_image.sh ./rootfs/ "./$TARBALLNAME" || echo "make_image failed, skipping. To try again, run [sudo] ../make_image.sh ./rootfs/ ./$TARBALLNAME"

} | tee archpower.log
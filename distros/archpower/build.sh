#!/bin/bash
set -euo pipefail

export DISTRO_ID=archpower

if ! command -v pacman 2>/dev/null >/dev/null
then
	>&2 echo "pacman does not seem to be installed! Please run this script on an Arch Linux system."
	exit 1
fi

target-pacman-key() {
    command pacman-key --config "$ROOTFS/etc/pacman.conf" --gpgdir "$ROOTFS/etc/pacman.d/gnupg" "$@"
}
target-pacman() {
    command pacman --arch "powerpc" --root "$ROOTFS" \
	--config "$ROOTFS/etc/pacman.conf" --gpgdir "$ROOTFS/etc/pacman.d/gnupg" \
	--cachedir "$CACHE" "$@"
}

target-prebootstrap() {
	# shellcheck disable=SC2174 # permissions are perfectly fine here
	mkdir -m 0755 -p "$ROOTFS"/var/{cache/pacman/pkg,lib/pacman,log} "$ROOTFS"/{dev,run,etc/pacman.d}
	# shellcheck disable=SC2174 # permissions are perfectly fine here
	mkdir -m 1777 -p "$ROOTFS"/tmp
	# shellcheck disable=SC2174 # permissions are perfectly fine here
	mkdir -m 0555 -p "$ROOTFS"/{sys,proc}

	mkdir -p "$ROOTFS/usr/share/pacman"

	cp -r ./keyrings "$ROOTFS/usr/share/pacman"
	if [ "$TYPE" == "wiiusmp" ] ; then
	    cp ./pacman-espresso.conf "$ROOTFS/etc/pacman.conf"
	else
	    cp ./pacman.conf "$ROOTFS/etc/pacman.conf"
	fi

	target-pacman-key --init
	target-pacman-key --add keyrings/archpower.gpg
	keys="$(cut -d ':' -f 1 ./keyrings/archpower-trusted)"
	for key in $keys; do
	    target-pacman-key --lsign-key "$key"
	done
}

target-bootstrap() {
	target-pacman --noconfirm -Sy base dracut networkmanager bluez usbmuxd parted
}

target-setup() {
	echo "  > Adding template fstab..."
	cp ../fstab ./rootfs/etc/fstab
}

target-chroot() {
	cat <<- ch_EOF | chroot "$ROOTFS" /bin/bash -i
	source /etc/profile

	useradd wiiu -s /bin/bash -m
	cat << EOF | chpasswd
	root:wiiu
	wiiu:wiiu
	EOF
	chage -d 0 root
	chage -d 0 wiiu

	systemctl enable NetworkManager
	systemctl enable bluetooth

	dracut --kver $KVER
	echo "initrd /boot/initramfs-$KVER.img" >> /boot/petitboot.conf

	ch_EOF
}

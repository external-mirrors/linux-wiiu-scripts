#!/bin/bash
set -euo pipefail

export DISTRO_ID=debian
export NO_BOOTSTRAP_DEVS=1

DEBIAN=http://deb.debian.org/debian-ports/

EXTRAPKG=debian-ports-archive-keyring,dbus,dbus-user-session,sudo,wget,fbset,parted,fdisk,network-manager,bluetooth,console-setup,systemd,initramfs-tools,zstd
EXCLDPKG=powerpc-utils,powerpc-ibm-utils

if [ "$TYPE" == "wiiusmp" ] ; then
	>&2 echo "Debain does not currently have an SMP build!"
	exit 1
fi

if ! command -v debootstrap 2>/dev/null >/dev/null
then
	>&2 echo "debootstrap does not seem to be installed!"
	exit 1
fi

target-prebootstrap() {
	curl "https://www.ports.debian.org/archive_$(date +%Y).key" | gpg --no-default-keyring --keyring="$CACHE"/debian.gpg --import -
}

target-bootstrap() {
	debootstrap --arch=powerpc --keyring="$CACHE/debian.gpg" --cache-dir="$(realpath "$CACHE")" \
	--include=$EXTRAPKG --exclude=$EXCLDPKG --extra-suites=unreleased \
	unstable "$ROOTFS" $DEBIAN
}

target-setup() {
	echo "  > Adding motd..."
	cat ../motd >> "$ROOTFS/etc/motd"

	echo "  > Adding template fstab..."
	cp ../fstab "$ROOTFS/etc/fstab"

	echo "  > Boosting font size..."
	sed -i "s/FONTFACE=\"Fixed\"/FONTFACE=\"TerminusBold\"/g" "$ROOTFS/etc/default/console-setup"
	sed -i "s/FONTSIZE=\"8x16\"/FONTSIZE=\"14x28\"/g" "$ROOTFS/etc/default/console-setup"
	# wild how this isn't the default. love it, debian
	sed -i "s/CHARMAP=\"ISO-8859-15\"/CHARMAP=\"UTF-8\"/g" "$ROOTFS/etc/default/console-setup"

	echo "  > Adding fix-repo..."
	mkdir -p "$ROOTFS/usr/local/share/linux-wiiu"
	cp ./fix-repo.sh "$ROOTFS/usr/local/share/linux-wiiu/fix-repo.sh"
	chmod +x "$ROOTFS/usr/local/share/linux-wiiu/fix-repo.sh"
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

	apt-get clean

	update-initramfs -c -k $KVER
	echo "initrd /boot/initrd.img-$KVER" >> /boot/petitboot.conf

	ch_EOF
}

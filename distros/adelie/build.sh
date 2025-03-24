#!/bin/bash
set -euo pipefail

export DISTRO_ID=adelie

if [ "$TYPE" == "wiiusmp" ] ; then
ARCH=espresso
KEYS=(
	"https://packages.atwilcox.tech/adelie-tier3/keys/espresso@packages.atwilcox.tech.pub"
	"https://packages.atwilcox.tech/adelie-tier3/keys/ppc64@packages.foxkit.us.pub"
)
REPOS=(
	"https://packages.atwilcox.tech/adelie-tier3/current/system"
	"https://packages.atwilcox.tech/adelie-tier3/current/user"
)
else
ARCH=ppc
KEYS=(
	"https://distfiles.adelielinux.org/adelie/keys/ppc/ppc-1%40packages.adelielinux.org.pub"
	"https://distfiles.adelielinux.org/adelie/keys/ppc/ppc-2%40packages.adelielinux.org.pub"
)
REPOS=(
	"https://distfiles.adelielinux.org/adelie/current/system"
	"https://distfiles.adelielinux.org/adelie/current/user"
)
fi

# from https://git.adelielinux.org/adelie/image/-/blob/current/configs/base/base.installfile?ref_type=heads
PKGS=(
	adelie-base-posix dash-binsh ssmtp s6-linux-init s6-linux-init-early-getty openrc eudev sysklogd
	parted cryptsetup diskdev_cmds dosfstools e2fsprogs jfsutils lvm2 mdadm xfsprogs-base
	dracut no-boot
	ca-certificates curl dhcpcd iproute2 iputils mtr net-tools netifrc netifrc-doc s6-dns traceroute
	iw wireless-tools wpa_supplicant
	hdparm pciutils pcmciautils smartmontools usbutils
	bzip2 chrony gnupg kbd-keymaps less links lzop nano openssh tmux
	docs

	# extras
	bluez networkmanager
	libusbmuxd libimobiledevice
)

if ! command -v apk 2>/dev/null >/dev/null
then
	>&2 echo "apk does not seem to be installed! Please run this script on an Adélie Linux system."
	exit 1
fi

target-apk() {
	apk --arch $ARCH --root "$ROOTFS" --cache-dir "$(realpath "$CACHE")" "$@"
}

target-prebootstrap() {
	mkdir -p "$ROOTFS"/etc/apk/keys

	curl --output-dir "$ROOTFS"/etc/apk/keys --remote-name-all "${KEYS[@]}"
	target-apk --initdb add
	printf "%s\n" "${REPOS[@]}" > "$ROOTFS"/etc/apk/repositories
}

target-bootstrap() {
	target-apk update
	target-apk add "${PKGS[@]}"
}

target-setup() {
	echo "  > Adding template fstab..."
	cp ../fstab ./rootfs/etc/fstab

	echo "  > Changing root shell..."
	sed -i "s#:/root:/bin/sh#:/root:/bin/zsh#g" ./rootfs/etc/passwd
}

target-chroot() {
	cat <<- ch_EOF | chroot "$ROOTFS" /bin/bash -i
	source /etc/profile

	useradd wiiu -s /bin/zsh -m
	cat << EOF | chpasswd
	root:wiiu
	wiiu:wiiu
	EOF
	chage -d 0 root
	chage -d 0 wiiu

	rc-update add sysklogd default
	rc-update add udev boot
	rc-update add udev-trigger boot
	rc-update add elogind default
	rc-update add wpa_supplicant default
	rc-update add NetworkManager default

	dracut --kver $KVER
	echo "initrd /boot/initramfs-$KVER.img" >> /boot/petitboot.conf

	ch_EOF
}

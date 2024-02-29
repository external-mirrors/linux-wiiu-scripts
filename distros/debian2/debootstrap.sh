#!/bin/sh

apt-get install -y debian-ports-archive-keyring qemu-user-static

mkdir -p debroot
chown root:root debroot
# https://buildd.debian.org/status/logs.php?pkg=vim&arch=powerpc
debootstrap --arch=powerpc --include=console-setup,dbus-user-session,bluetooth,network-manager,debian-ports-archive-keyring --exclude=vim-tiny,powerpc-utils,powerpc-ibm-utils --keyring=/usr/share/keyrings/debian-ports-archive-keyring.gpg sid ./debroot http://deb.debian.org/debian-ports/
#chown -R root:root rootfs/
cp -rv rootfs/* debroot

#!/bin/bash
set -euo pipefail

{
    mkdir -p ./rootfs/usr/share/pacman ./cache
    newroot="./rootfs"

    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 0755 -p "$newroot"/var/{cache/pacman/pkg,lib/pacman,log} "$newroot"/{dev,run,etc/pacman.d}
    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 1777 -p "$newroot"/tmp
    # shellcheck disable=SC2174 # permissions are perfectly fine here
    mkdir -m 0555 -p "$newroot"/{sys,proc}
    
    cp -r ./keyrings $newroot/usr/share/pacman
    cp ./pacman-espresso.conf $newroot/etc/pacman.conf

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

    target-pacman -Sy base

    # todo: install kernel, package tarball, disk image
}
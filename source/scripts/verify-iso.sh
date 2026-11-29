#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Inspect a built ISO without booting it: boot menu entries, ISO metadata and
# the contents of the root squashfs (files, modes, service links, packages).
#
# Usage: scripts/verify-iso.sh [ISO]
set -euo pipefail

cd "$(dirname "$0")/.."

iso=${1:-$(ls -t out/*.iso 2>/dev/null | head -n1)}
[ -f "$iso" ] || { echo "no ISO found; run make build first" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failures=0
pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; failures=$((failures + 1)); }
check() { local desc=$1; shift; if "$@" >/dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi; }

extract() { osirrox -indev "$iso" -extract "$1" "$2" >/dev/null 2>&1; }

echo "ISO: $iso"

echo "Metadata"
meta=$(xorriso -indev "$iso" -pvd_info 2>/dev/null)
check "volume id starts with CONTUXT_" grep -q '^Volume Id *: CONTUXT_' <<<"$meta"
# ISO 9660 upper-cases these fields.
check "publisher is Contuxt Linux" grep -qi '^Publisher Id *: Contuxt Linux' <<<"$meta"
check "application is Contuxt Linux" grep -qi '^App Id *: Contuxt Linux' <<<"$meta"
check "file name is contuxt-*.iso" test "$(basename "$iso" | cut -d- -f1)" = contuxt

echo "Boot menus"
extract /boot/syslinux "$tmp/syslinux"
check "syslinux entries say Contuxt Linux" grep -q 'MENU LABEL Contuxt Linux' "$tmp/syslinux/archiso_sys-linux.cfg"
check "syslinux title is Contuxt Linux" grep -q 'MENU TITLE Contuxt Linux' "$tmp/syslinux/archiso_head.cfg"
check "syslinux splash is 640x480" sh -c "file '$tmp/syslinux/splash.png' | grep -q '640 x 480'"
check "no Arch Linux labels left in syslinux" sh -c "! grep -rq 'Arch Linux install medium' '$tmp/syslinux'"

# The systemd-boot entries live inside the El Torito EFI image.
efiimg=$tmp/efiboot.img
xorriso -osirrox on -indev "$iso" -extract_boot_images "$tmp/boot-images" >/dev/null 2>&1 || true
uefi_img=$(ls "$tmp"/boot-images/eltorito_img*_uefi.img 2>/dev/null | head -n1)
if [ -n "$uefi_img" ]; then
    cp "$uefi_img" "$efiimg"
    mcopy -n -i "$efiimg" ::/loader/entries/01-archiso-linux.conf "$tmp/uefi-entry.conf" 2>/dev/null || true
    check "systemd-boot entry says Contuxt Linux" grep -q '^title *Contuxt Linux' "$tmp/uefi-entry.conf"
else
    fail "could not extract the UEFI boot image"
fi

echo "Root filesystem"
install_dir=$(sed -n 's/.*archisobasedir=\([^ ]*\).*/\1/p' "$tmp/syslinux/archiso_sys-linux.cfg" | head -n1)
extract "/$install_dir/x86_64/airootfs.sfs" "$tmp/airootfs.sfs"
unsquashfs -no-progress -lln "$tmp/airootfs.sfs" >"$tmp/listing"
root=$tmp/root
unsquashfs -no-progress -q -d "$root" "$tmp/airootfs.sfs" \
    etc usr/lib/os-release usr/local usr/share/contuxt usr/share/backgrounds/contuxt \
    usr/share/icons/hicolor/scalable/apps/contuxt-logo.svg >/dev/null

# Prints the mode and owner of a path inside the squashfs.
mode_of() { awk -v p="squashfs-root/$1" '$NF == p { print $1, $2 }' "$tmp/listing"; }
link_of() { awk -v p="squashfs-root/$1" '$(NF-2) == p && $(NF-1) == "->" { print $NF }' "$tmp/listing"; }

check "os-release ID=contuxt" grep -qx 'ID=contuxt' "$root/usr/lib/os-release"
check "os-release ID_LIKE=arch" grep -qx 'ID_LIKE=arch' "$root/usr/lib/os-release"
check "os-release NAME" grep -qx 'NAME="Contuxt Linux"' "$root/usr/lib/os-release"
check "/etc/issue branded" grep -q 'Contuxt Linux' "$root/etc/issue"
check "/etc/motd branded" grep -q 'Contuxt Linux' "$root/etc/motd"
check "hostname is contuxt" grep -qx contuxt "$root/etc/hostname"
check "build-only pacman hooks removed" sh -c "! grep -rqs 'remove from airootfs' '$root/etc/pacman.d/hooks'"
check "fastfetch config present" test -s "$root/etc/xdg/fastfetch/config.jsonc"
check "prompt script present" test -s "$root/etc/profile.d/contuxt-prompt.sh"
check "wallpaper present" test -s "$root/usr/share/backgrounds/contuxt/contuxt-1920x1080.png"
check "logo icon present" test -s "$root/usr/share/icons/hicolor/scalable/apps/contuxt-logo.svg"

check "live user in passwd" grep -q '^contuxt:x:1000:1000:' "$root/etc/passwd"
check "live user has a password hash" grep -q '^contuxt:\$6\$' "$root/etc/shadow"
check "live user in wheel" grep -Eq '^wheel:x:[0-9]+:(.*,)?contuxt(,|$)' "$root/etc/group"
check "live user in autologin" grep -Eq '^autologin:x:[0-9]+:(.*,)?contuxt(,|$)' "$root/etc/group"
check "sudoers drop-in is 0440 root" test "$(mode_of etc/sudoers.d/10-contuxt-live)" = "-r--r----- 0/0"
check "shadow is 0400 root" test "$(mode_of etc/shadow)" = "-r-------- 0/0"
for bin in contuxt-sysreport contuxt-welcome contuxt-session-setup; do
    check "$bin is 0755" test "$(mode_of "usr/local/bin/$bin")" = "-rwxr-xr-x 0/0"
done
check "LightDM autologin drop-in" grep -q '^autologin-user=contuxt' "$root/etc/lightdm/lightdm.conf.d/50-contuxt.conf"

echo "Services"
sys=etc/systemd/system
check "display-manager -> lightdm" test "$(link_of $sys/display-manager.service)" = /usr/lib/systemd/system/lightdm.service
check "NetworkManager enabled" test -n "$(link_of $sys/multi-user.target.wants/NetworkManager.service)"
check "contuxt-firewall enabled" test -n "$(link_of $sys/sysinit.target.wants/contuxt-firewall.service)"
check "contuxt-sysreport enabled" test -n "$(link_of $sys/multi-user.target.wants/contuxt-sysreport.service)"
check "systemd-networkd not enabled" test -z "$(link_of $sys/multi-user.target.wants/systemd-networkd.service)"
check "systemd-resolved not enabled" test -z "$(link_of $sys/multi-user.target.wants/systemd-resolved.service)"
check "iwd not enabled" test -z "$(link_of $sys/multi-user.target.wants/iwd.service)"
# First boot applies presets, which would re-enable networkd and resolved.
check "preset keeps networkd off" grep -qx 'disable systemd-networkd.service' "$root/etc/systemd/system-preset/10-contuxt.preset"
check "preset keeps resolved off" grep -qx 'disable systemd-resolved.service' "$root/etc/systemd/system-preset/10-contuxt.preset"

echo "System changes"
check "zram-generator config" grep -q 'compression-algorithm = zstd' "$root/etc/systemd/zram-generator.conf"
check "zram sysctl" grep -q 'vm.swappiness = 180' "$root/etc/sysctl.d/99-contuxt-zram.conf"
check "hardening sysctl" grep -q 'kernel.kptr_restrict = 2' "$root/etc/sysctl.d/99-contuxt-hardening.conf"
check "firewall ruleset" grep -q 'policy drop' "$root/etc/contuxt/firewall.nft"
check "journald drop-in" grep -q 'RuntimeMaxUse=64M' "$root/etc/systemd/journald.conf.d/contuxt.conf"

echo "Packages"
for pkg in xfce4-session lightdm networkmanager firefox btop neovim git fastfetch tmux \
           gparted keepassxc flameshot testdisk yad zram-generator nftables \
           materia-gtk-theme papirus-icon-theme spice-vdagent pipewire; do
    check "$pkg installed" grep -Eq "squashfs-root/var/lib/pacman/local/$pkg-[^-/]+-[^-/]+$" "$tmp/listing"
done

echo
if [ "$failures" -gt 0 ]; then
    echo "$failures check(s) failed"
    exit 1
fi
echo "All checks passed"

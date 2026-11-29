#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Boot the ISO through its real bootloaders in QEMU and capture the screenshots
# used in demo/DEMO.md: both boot menus, the desktop, the application menu,
# running applications, and the demo commands typed into a terminal.
#
# Usage: scripts/screenshots.sh [ISO]
# Env:   RESOLUTION (default 1920x1080), TIMEOUT (seconds to wait for boot)
set -euo pipefail

cd "$(dirname "$0")/.."

iso=${1:-$(ls -t out/*.iso 2>/dev/null | head -n1)}
[ -f "$iso" ] || { echo "no ISO found; run make build first" >&2; exit 1; }

resolution=${RESOLUTION:-1920x1080}
width=${resolution%x*}
height=${resolution#*x}
outdir=../demo/screenshots
mkdir -p "$outdir" out

if [ -w /dev/kvm ]; then
    accel=(-enable-kvm -cpu host)
    timeout=${TIMEOUT:-300}
    slow=1
else
    accel=(-cpu max)
    timeout=${TIMEOUT:-1200}
    slow=4
fi

ovmf=
for f in /usr/share/edk2/x64/OVMF.4m.fd /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/ovmf/OVMF.fd; do
    [ -f "$f" ] && { ovmf=$f; break; }
done

tmp=$(mktemp -d)
qemu_pid=
cleanup() {
    [ -n "$qemu_pid" ] && kill "$qemu_pid" 2>/dev/null || true
    rm -rf "$tmp"
}
trap cleanup EXIT

mon() { echo "$*" | socat - "UNIX-CONNECT:$tmp/monitor" >/dev/null; }
pause() { sleep $(( $1 * slow )); }
key() { mon "sendkey $1"; sleep 0.3; }

capture() {
    mon "screendump $tmp/$1 -f png"
    sleep 2
    mogrify -strip "$tmp/$1"
    mv "$tmp/$1" "$outdir/$1"
    echo "  $outdir/$1"
}

shot() {
    # Park the pointer at the screen edge so no tooltip or hover effect shows.
    mon "mouse_move $((width - 5)) $((height / 3))"
    sleep 1
    capture "$1"
}

# Type a string with sendkey, one character at a time.
type_text() {
    local s=$1 c k i
    for ((i = 0; i < ${#s}; i++)); do
        c=${s:i:1}
        case $c in
            [a-z0-9]) k=$c ;;
            [A-Z]) k="shift-${c,,}" ;;
            ' ') k=spc ;;
            -) k=minus ;;
            .) k=dot ;;
            /) k=slash ;;
            ,) k=comma ;;
            ';') k=semicolon ;;
            =) k=equal ;;
            _) k=shift-minus ;;
            '&') k=shift-7 ;;
            '|') k=shift-backslash ;;
            '>') k=shift-dot ;;
            *) echo "cannot type '$c'" >&2; return 1 ;;
        esac
        mon "sendkey $k"
        sleep 0.04
    done
}

# Run commands in the focused terminal on a cleared screen, one per prompt, so
# each command stays visible above its output.
run() {
    key ctrl-l
    local cmd
    for cmd in "$@"; do
        type_text "$cmd"
        key ret
        pause 2
    done
    pause 1
}

start_vm() {
    rm -f "$tmp/monitor"
    : > out/screenshots-serial.log
    # -nodefaults drops the floppy drive, which would show up on the desktop.
    qemu-system-x86_64 -nodefaults "${accel[@]}" -m 4096 -smp 2 \
        -device virtio-vga,xres="$width",yres="$height" \
        -drive file="$iso",media=cdrom,readonly=on \
        -nic user,model=virtio-net-pci \
        -device virtio-tablet-pci \
        -display none -monitor unix:"$tmp/monitor",server,nowait \
        -serial file:out/screenshots-serial.log "$@" &
    qemu_pid=$!
    for _ in $(seq 50); do [ -S "$tmp/monitor" ] && return; sleep 0.2; done
    echo "QEMU monitor did not come up" >&2
    exit 1
}

stop_vm() {
    mon quit || true
    wait "$qemu_pid" 2>/dev/null || true
    qemu_pid=
}

wait_for_boot() {
    local start=$SECONDS
    # tty0 is the primary console here, so the boot report goes to the screen
    # rather than the serial port; the serial getty's prompt means boot is done.
    until grep -aq 'contuxt login:' out/screenshots-serial.log; do
        if [ $((SECONDS - start)) -ge "$timeout" ]; then
            echo "system did not finish booting within ${timeout}s" >&2
            exit 1
        fi
        sleep 3
    done
}

# Autologin, xfdesktop and the welcome window take a varying amount of time,
# so wait until the screen is no longer blank and has stopped changing.
wait_for_desktop() {
    local start=$SECONDS prev= sum stable=0
    while [ "$stable" -lt 3 ]; do
        if [ $((SECONDS - start)) -ge "$timeout" ]; then
            echo "desktop did not settle within ${timeout}s" >&2
            exit 1
        fi
        sleep 5
        mon "screendump $tmp/probe.png -f png"
        sleep 1
        if [ "$(stat -c %s "$tmp/probe.png")" -lt 20000 ]; then
            stable=0; prev=; continue
        fi
        sum=$(md5sum < "$tmp/probe.png")
        if [ "$sum" = "$prev" ]; then stable=$((stable + 1)); else stable=0; fi
        prev=$sum
    done
}

if [ -n "$ovmf" ]; then
    echo "UEFI boot menu"
    start_vm -drive if=pflash,format=raw,readonly=on,file="$ovmf"
    pause 6
    key down   # stops the countdown
    key up
    pause 1
    capture 04-boot-menu-uefi.png
    stop_vm
else
    echo "OVMF not found, skipping the UEFI menu"
fi

echo "BIOS boot and desktop"
start_vm
pause 4
key down
key up
pause 1
capture 03-boot-menu-bios.png

# Add a serial console to the kernel command line so we can tell when the
# system is up, then boot.
key tab
type_text " console=ttyS0,115200 console=tty0"
key ret
wait_for_boot

wait_for_desktop
shot 05-desktop-welcome.png
# Esc closes the welcome window; unlike alt-f4 it cannot open the log-out
# dialog if the window is not there.
key esc
pause 2

# Open the Whisker menu through the run dialog; it pops up at its panel button.
key alt-f2
pause 2
type_text "xfce4-popup-whiskermenu"
key ret
pause 3
capture 06-app-menu.png
key esc
pause 1

# A maximised terminal for the command screenshots.
key ctrl-alt-t
pause 5
key alt-f10
pause 2

run "fastfetch" "cat /etc/os-release"
shot 07-branding.png

# The live image ships no sync databases, so pacman warns about them; hide that.
run "pacman -Q firefox btop neovim git fastfetch gparted keepassxc flameshot networkmanager pipewire yad 2>/dev/null"
shot 08-packages.png

run "zramctl" "swapon --show" "sysctl vm.swappiness vm.page-cluster"
shot 10-zram.png

run "systemctl status contuxt-firewall --no-pager" "sudo nft list ruleset"
pause 4   # the first sudo call is slow to start
shot 11-firewall.png

run "sysctl kernel.kptr_restrict kernel.dmesg_restrict net.ipv4.conf.all.rp_filter" "journalctl --disk-usage"
shot 12-hardening.png

run "contuxt-sysreport"
shot 13-sysreport.png

run "nmcli general status" "systemctl is-active NetworkManager systemd-networkd iwd"
shot 14-network.png

# Applications: restore the terminal, then start Firefox, btop and GParted.
key alt-f10
# One command line, because each new window takes the keyboard focus.
run "gparted & firefox archlinux.org & xfce4-terminal --geometry 110x32 -x btop &"
pause 20
shot 09-apps.png

stop_vm
echo "Screenshots written to $outdir"

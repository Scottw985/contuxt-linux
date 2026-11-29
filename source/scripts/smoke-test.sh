#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Headless boot test. Boots the ISO's own kernel and initramfs directly with a
# serial console and waits for the marker contuxt-sysreport.service prints once
# the system has finished booting.
#
# Usage: scripts/smoke-test.sh [ISO]
# Env:   TIMEOUT (seconds), MARKER
set -euo pipefail

cd "$(dirname "$0")/.."

iso=${1:-$(ls -t out/*.iso 2>/dev/null | head -n1)}
[ -f "$iso" ] || { echo "no ISO found; run make build first" >&2; exit 1; }
marker=${MARKER:-CONTUXT_BOOT_OK}

if [ -w /dev/kvm ]; then
    accel=(-enable-kvm -cpu host)
    timeout=${TIMEOUT:-300}
else
    # Pure emulation is roughly ten times slower.
    accel=(-cpu max)
    timeout=${TIMEOUT:-900}
fi

tmp=$(mktemp -d)
qemu_pid=
cleanup() {
    [ -n "$qemu_pid" ] && kill "$qemu_pid" 2>/dev/null || true
    rm -rf "$tmp"
}
trap cleanup EXIT

# Take kernel, initramfs and command line from the BIOS boot entry so the test
# always matches what the bootloader would do.
osirrox -indev "$iso" -extract /boot/syslinux/archiso_sys-linux.cfg "$tmp/sys.cfg" >/dev/null 2>&1
kernel=$(awk '$1 == "LINUX" { print $2; exit }' "$tmp/sys.cfg")
initrd=$(awk '$1 == "INITRD" { print $2; exit }' "$tmp/sys.cfg")
append=$(awk '$1 == "APPEND" { $1 = ""; print; exit }' "$tmp/sys.cfg")
osirrox -indev "$iso" -extract "$kernel" "$tmp/vmlinuz" -extract "$initrd" "$tmp/initrd" >/dev/null 2>&1

mkdir -p out
log=out/serial.log
: > "$log"

echo "Booting $iso (timeout ${timeout}s)"
qemu-system-x86_64 -nodefaults "${accel[@]}" -m 3072 -smp 2 \
    -kernel "$tmp/vmlinuz" -initrd "$tmp/initrd" \
    -append "$append console=ttyS0,115200" \
    -drive file="$iso",media=cdrom,readonly=on \
    -nic user,model=virtio-net-pci \
    -display none -monitor none -serial file:"$log" -no-reboot &
qemu_pid=$!

start=$SECONDS
result=timeout
while [ $((SECONDS - start)) -lt "$timeout" ]; do
    if grep -q "$marker" "$log"; then
        result=pass
        break
    fi
    if ! kill -0 "$qemu_pid" 2>/dev/null; then
        result=exited
        break
    fi
    sleep 5
done

# Give units that start alongside the marker a moment to report.
[ "$result" = pass ] && sleep 10

failed=$(grep -a 'Failed to start' "$log" | sed 's/\x1b\[[0-9;]*m//g' || true)
if [ -n "$failed" ]; then
    echo "Units that failed to start:"
    echo "$failed"
fi

case $result in
    pass)
        if grep -qi contuxt <<<"$failed"; then
            echo "FAIL: a Contuxt unit failed to start"
            exit 1
        fi
        echo "PASS: '$marker' seen after $((SECONDS - start))s"
        ;;
    exited)
        echo "FAIL: QEMU exited before '$marker' appeared; see $log"
        exit 1
        ;;
    *)
        echo "FAIL: '$marker' not seen within ${timeout}s; see $log"
        tail -n 30 "$log"
        exit 1
        ;;
esac

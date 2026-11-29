#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Boot the ISO interactively in QEMU.
#
# Usage: scripts/run-vm.sh [--uefi] [--vnc] [ISO]
#
# With a local QEMU the VM opens in a window. Without one, QEMU runs inside the
# builder container and the display is served over VNC on localhost:5900.
set -euo pipefail

cd "$(dirname "$0")/.."

uefi=0
vnc=0
iso=
for arg in "$@"; do
    case $arg in
        --uefi) uefi=1 ;;
        --vnc) vnc=1 ;;
        -*) echo "unknown option: $arg" >&2; exit 2 ;;
        *) iso=$arg ;;
    esac
done
iso=${iso:-$(ls -t out/*.iso 2>/dev/null | head -n1)}
[ -f "$iso" ] || { echo "no ISO found; run make build first" >&2; exit 1; }

if ! command -v qemu-system-x86_64 >/dev/null; then
    echo "QEMU not installed locally; connect a VNC viewer to localhost:5900"
    fwd=(--vnc)
    [ "$uefi" = 1 ] && fwd+=(--uefi)
    PUBLISH=127.0.0.1:5900:5900 exec scripts/in-container.sh scripts/run-vm.sh "${fwd[@]}" "$iso"
fi

# -nodefaults drops the floppy drive, which would show up on the desktop.
args=(-nodefaults -m 4096 -smp 2 -vga virtio -monitor vc
      -drive file="$iso",media=cdrom,readonly=on
      -nic user,model=virtio-net-pci
      -device virtio-tablet-pci
      -audiodev none,id=snd0 -device intel-hda -device hda-output,audiodev=snd0)

if [ -w /dev/kvm ]; then
    args+=(-enable-kvm -cpu host)
else
    args+=(-cpu max)
fi

if [ "$uefi" = 1 ]; then
    ovmf=
    for f in /usr/share/edk2/x64/OVMF.4m.fd /usr/share/OVMF/OVMF_CODE_4M.fd \
             /usr/share/OVMF/OVMF_CODE.fd /usr/share/ovmf/OVMF.fd; do
        [ -f "$f" ] && { ovmf=$f; break; }
    done
    [ -n "$ovmf" ] || { echo "OVMF firmware not found" >&2; exit 1; }
    args+=(-drive if=pflash,format=raw,readonly=on,file="$ovmf")
fi

if [ "$vnc" = 1 ]; then
    args+=(-display vnc=0.0.0.0:0)
fi

exec qemu-system-x86_64 "${args[@]}"

#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Build the ISO into out/. Runs mkarchiso inside the builder container unless
# --native is given, in which case the host must be Arch with archiso installed.
set -euo pipefail

cd "$(dirname "$0")/.."
. ./build.env

# The profile carries its own copy of the archive URL; refuse to build if it
# has drifted from build.env.
if ! grep -q "repos/${ARCHIVE_DATE}/" profile/pacman.conf; then
    echo "profile/pacman.conf does not point at ARCHIVE_DATE=${ARCHIVE_DATE}" >&2
    exit 1
fi

if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
    SOURCE_DATE_EPOCH=$(git log -1 --format=%ct 2>/dev/null || date +%s)
fi
export SOURCE_DATE_EPOCH

if [ "${CONTUXT_IN_CONTAINER:-}" != 1 ] && [ "${1:-}" != --native ]; then
    exec scripts/in-container.sh scripts/build.sh
fi

sudo=
[ "$(id -u)" -ne 0 ] && sudo=sudo

mkdir -p out
rm -f out/"${DISTRO_ID}"-*.iso out/"${DISTRO_ID}"-*.iso.sha256

workdir=$(mktemp -d /tmp/contuxt-work.XXXXXX)
trap '$sudo rm -rf "$workdir"' EXIT

# Fetch everything into the package cache first, retrying on failure. The
# archive has no mirrors and drops connections under load, and mkarchiso would
# otherwise start over from scratch. An empty dbpath makes pacman resolve the
# full dependency tree instead of skipping what the build host has installed.
mapfile -t packages < <(sed -e 's/#.*//' -e '/^\s*$/d' profile/packages.x86_64)
mkdir -p "$workdir/db"
for attempt in 1 2 3 4 5; do
    if $sudo pacman --config profile/pacman.conf --dbpath "$workdir/db" \
            -Syw --noconfirm --needed "${packages[@]}"; then
        break
    fi
    [ "$attempt" = 5 ] && { echo "package download failed" >&2; exit 1; }
    echo "Download attempt $attempt failed, retrying in 30s" >&2
    sleep 30
done
$sudo rm -rf "$workdir/db"

$sudo mkarchiso -v -w "$workdir" -o out profile

iso=$(cd out && ls "${DISTRO_ID}"-*.iso)
(cd out && sha256sum "$iso" > "$iso.sha256")
echo "Built out/$iso ($(du -h "out/$iso" | cut -f1))"

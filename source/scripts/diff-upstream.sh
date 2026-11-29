#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Write upstream-diff.txt: a recursive diff of the releng profile shipped
# with the pinned archiso against profile/. Binary files are listed, not dumped.
set -euo pipefail

cd "$(dirname "$0")/.."
src=$PWD

upstream=${UPSTREAM:-/opt/releng-upstream}
[ -d "$upstream" ] || upstream=/usr/share/archiso/configs/releng
[ -d "$upstream" ] || { echo "releng profile not found; run via make diff" >&2; exit 1; }

version=$(cat /opt/releng-upstream.version 2>/dev/null || pacman -Q archiso)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ln -s "$upstream" "$tmp/releng"
ln -s "$src/profile" "$tmp/profile"

{
    echo "# diff -ruN releng/ (from $version) profile/"
    echo
    # Timestamps are stripped from the file headers so the output only changes
    # when the profile does.
    (cd "$tmp" && diff -ruN --no-dereference releng/ profile/ 2>/dev/null || true) \
        | sed -E 's/^((---|\+\+\+) [^\t]+)\t.*/\1/'

    # diff -N skips symlinks that exist on one side only, and archiso enables
    # services through symlinks, so list them separately.
    echo
    echo "# Symlinks (service enablement): - releng only, + profile only"
    echo
    links() { (cd "$1" && find . -type l -printf '%P -> %l\n' | LC_ALL=C sort); }
    diff <(links "$upstream") <(links "$src/profile") | sed -n 's/^< /- /p; s/^> /+ /p' || true
} > upstream-diff.txt

echo "Wrote upstream-diff.txt ($(grep -c '^diff ' upstream-diff.txt) files differ)"

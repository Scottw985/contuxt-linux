#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Render the PNGs shipped in the profile from the SVG sources in this
# directory. Needs rsvg-convert and ImageMagick (both are in the builder image).
set -euo pipefail

cd "$(dirname "$0")/.."

root=profile/airootfs
icons=$root/usr/share/icons/hicolor
backgrounds=$root/usr/share/backgrounds/contuxt

mkdir -p "$backgrounds" "$icons/scalable/apps" "$root/usr/share/pixmaps"

for size in 1920x1080 2560x1440; do
    rsvg-convert -w "${size%x*}" -h "${size#*x}" assets/wallpaper.svg \
        -o "$backgrounds/contuxt-$size.png"
done

for size in 16 24 32 48 64 128 256; do
    mkdir -p "$icons/${size}x${size}/apps"
    rsvg-convert -w "$size" -h "$size" assets/logo.svg \
        -o "$icons/${size}x${size}/apps/contuxt-logo.png"
done
cp assets/logo.svg "$icons/scalable/apps/contuxt-logo.svg"
cp "$icons/128x128/apps/contuxt-logo.png" "$root/usr/share/pixmaps/contuxt-logo.png"

# vesamenu wants a plain 640x480 RGB PNG.
rsvg-convert -w 640 -h 480 assets/splash.svg -o profile/syslinux/splash.png
mogrify -alpha off -type TrueColor profile/syslinux/splash.png

# Drop text chunks and timestamps so the files carry no tool metadata and
# re-rendering produces identical bytes.
find "$backgrounds" "$icons" "$root/usr/share/pixmaps" profile/syslinux \
    -name '*.png' -exec mogrify -strip -define png:exclude-chunks=date,time {} +

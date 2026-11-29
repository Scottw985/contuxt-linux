#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Run a command inside the pinned builder image. The whole repository is
# mounted at /repo and the command runs in /repo/source, so scripts can also
# write to ../demo. Files the command creates are handed back to the caller.
set -euo pipefail

cd "$(dirname "$0")/.."
. ./build.env
repo=$(cd .. && pwd)

docker build --quiet \
    --build-arg BASE_IMAGE="$BASE_IMAGE" \
    --build-arg ARCHIVE_DATE="$ARCHIVE_DATE" \
    -t "$BUILDER_IMAGE" . >/dev/null

# Packages are kept in a named volume so repeated builds only download from
# the archive once.
args=(--rm --privileged -v "$repo":/repo -w /repo/source
      -v "${PKG_CACHE:-contuxt-pkgcache}":/var/cache/pacman/pkg
      -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" -e CONTUXT_IN_CONTAINER=1)
for var in SOURCE_DATE_EPOCH TIMEOUT RESOLUTION MARKER; do
    [ -n "${!var:-}" ] && args+=(-e "$var")
done
[ -e /dev/kvm ] && args+=(--device /dev/kvm)
[ -t 0 ] && [ -t 1 ] && args+=(-it)
[ -n "${PUBLISH:-}" ] && args+=(-p "$PUBLISH")

# shellcheck disable=SC2016
exec docker run "${args[@]}" "$BUILDER_IMAGE" bash -c '
    "$@"; rc=$?
    chown -R "$HOST_UID:$HOST_GID" out assets profile upstream-diff.txt ../demo 2>/dev/null
    exit $rc' bash "$@"

#!/usr/bin/env bash
# nixos-tarball.sh PKG OUT.tar.gz: the release tarball build-aux/nixos-flake
# installs from. PKG is the output of `nix build .#chatot`; the tarball holds
# its bare binary (no wrapper, no RPATH: the flake's package links it against
# the user's nixpkgs) and its share/ (desktop entry, metainfo, icons) under
# chatot/. Needs patchelf on PATH.
set -euo pipefail
pkg=$(cd "$1" && pwd -P)
out=$2
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

mkdir -p "$stage/chatot/bin"
install -m755 "$pkg/bin/.chatot-wrapped" "$stage/chatot/bin/chatot"
patchelf --remove-rpath "$stage/chatot/bin/chatot"
cp -r "$pkg/share" "$stage/chatot/share"
chmod -R u+w,go-w "$stage/chatot"

tar -C "$stage" --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -czf "$out" chatot

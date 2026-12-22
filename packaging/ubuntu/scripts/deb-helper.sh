#!/usr/bin/env bash
set -euo pipefail

# packages.tsv is the one place package versions are set.
pkg_field() {
  awk -F'\t' -v name="$1" -v field="$2" '$1 == name { print $field; found = 1 } END { exit !found }' \
    "$(dirname "${BASH_SOURCE[0]}")/packages.tsv" || { echo "No $1 in packages.tsv" >&2; return 1; }
}
pkg_ver() { pkg_field "$1" 2; }
pkg_rev() { pkg_field "$1" 3; }

# Build a .deb from a staged root directory.
# Usage:
#   make_deb <name> <version> <arch> <stagedir> <outdir> <description> [depends] [provides] [conflicts] [replaces] [ldconfig:0|1]
make_deb() {
  local name="$1"
  local version="$2"
  local arch="$3"
  local stagedir="$4"
  local outdir="$5"
  local desc="$6"
  local depends="${7:-}"
  local provides="${8:-}"
  local conflicts="${9:-}"
  local replaces="${10:-}"
  local run_ldconfig="${11:-0}"

  mkdir -p "$stagedir/DEBIAN" "$outdir"
  local size_kb
  size_kb=$(du -sk "$stagedir" | awk "{print \$1}")

  {
    echo "Package: $name"
    echo "Version: $version"
    echo "Section: x11"
    echo "Priority: optional"
    echo "Architecture: $arch"
    echo "Installed-Size: $size_kb"
    echo "Maintainer: Omarchy Ubuntu Port <omarchy-ubuntu@local>"
    [[ -n "$depends" ]] && echo "Depends: $depends"
    [[ -n "$provides" ]] && echo "Provides: $provides"
    [[ -n "$conflicts" ]] && echo "Conflicts: $conflicts"
    [[ -n "$replaces" ]] && echo "Replaces: $replaces"
    echo "Description: $desc"
  } > "$stagedir/DEBIAN/control"

  if [[ "$run_ldconfig" == "1" ]]; then
    cat <<"POST" > "$stagedir/DEBIAN/postinst"
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
  ldconfig
fi
POST
    chmod 0755 "$stagedir/DEBIAN/postinst"
    cat <<"POSTRM" > "$stagedir/DEBIAN/postrm"
#!/bin/sh
set -e
if [ "$1" = "remove" ] || [ "$1" = "purge" ]; then
  ldconfig
fi
POSTRM
    chmod 0755 "$stagedir/DEBIAN/postrm"
  fi

  local deb_path="$outdir/${name}_${version}_${arch}.deb"
  dpkg-deb --root-owner-group --build "$stagedir" "$deb_path"
  echo "BUILT: $deb_path"
}

fetch_tarball() {
  local url="$1"
  local dest="$2"
  if [[ ! -f "$dest" ]]; then
    echo "Fetching $url ..."
    curl -fL --retry 3 --retry-delay 2 -o "$dest.tmp" "$url"
    mv "$dest.tmp" "$dest"
  fi
}

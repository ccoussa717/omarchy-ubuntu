#!/usr/bin/env bash
set -euo pipefail

# gliff (remote desktop over SSH) is not installed by default, so it is not in
# the bundle: it is published beside it and listed in extras.tsv.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/deb-helper.sh"

name="gliff" ver="${GLIFF_VERSION:-0.5.1}"
deb="${name}_${ver}-1ubuntu1~omarchy1_$(dpkg --print-architecture).deb"
[[ ! -f /extras/$deb ]] || { echo "==> $deb already built"; exit 0; }

apt-get update -qq
apt-get install -y -qq --no-install-recommends cargo nasm libgtk-4-dev libadwaita-1-dev libva-dev \
  libdrm-dev libgbm-dev libxkbcommon-dev libwayland-dev libvulkan-dev libdbus-1-dev clang >/dev/null
fetch_tarball "https://github.com/omacom/gliff/archive/refs/tags/v${ver}.tar.gz" "/cache/gliff-${ver}.tar.gz"
work=/tmp/build-gliff; mkdir -p "$work/src" "$work/stage"
tar -xf "/cache/gliff-${ver}.tar.gz" -C "$work/src" --strip-components=1
cd "$work/src"
cargo build --locked --release -j "${JOBS:-$(nproc)}"
for bin in gliff gliff-server gliff-probe; do install -Dm755 "target/release/$bin" "$work/stage/usr/bin/$bin"; done
install -Dm644 LICENSE "$work/stage/usr/share/licenses/gliff/LICENSE"
install -Dm644 NOTICE "$work/stage/usr/share/licenses/gliff/NOTICE"
install -Dm644 pkgbuild/gliff.svg "$work/stage/usr/share/icons/hicolor/scalable/apps/gliff.svg"
install -Dm644 pkgbuild/gliff.desktop "$work/stage/usr/share/applications/gliff.desktop"
# Let dpkg name the libraries the binaries really link to.
mkdir -p debian && printf 'Source: gliff\n\nPackage: gliff\nArchitecture: any\n' >debian/control
depends=$(dpkg-shlibdeps -O "$work"/stage/usr/bin/* 2>/dev/null | sed -n 's/^shlibs:Depends=//p')
make_deb "$name" "${ver}-1ubuntu1~omarchy1" "$(dpkg --print-architecture)" "$work/stage" /extras \
  "Hyprland remote desktop over SSH" "${depends:?no library dependencies found}, openssh-client" "" "" "" 0

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/deb-helper.sh"

ARCH="$(dpkg --print-architecture)"
OUT_DIR="${OUT_DIR:-/out}"
CACHE_DIR="${CACHE_DIR:-/cache}"
PATCH_DIR="${PATCH_DIR:-/patches}"
BUILD_ROOT="/tmp/build-quickshell"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$OUT_DIR" "$CACHE_DIR" "$BUILD_ROOT"

name="quickshell"
ver="0.3.2.r7.g2b4501a"
commit="2b4501a282689792b62e94f3fb30d8f512324fe6"
deb_ver="${ver}-18ubuntu1~omarchy1"
deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"

if [[ -f "$deb_file" ]]; then
  echo "==> Quickshell already built: $deb_file"
  exit 0
fi

echo "==> Building $name $ver (commit $commit)"
tarfile="$CACHE_DIR/${name}-${commit}.tar.gz"
fetch_tarball "https://github.com/quickshell-mirror/quickshell/archive/${commit}.tar.gz" "$tarfile"

work="$BUILD_ROOT/$name"
rm -rf "$work"
mkdir -p "$work/src" "$work/stage"
tar -xf "$tarfile" -C "$work/src" --strip-components=1

pushd "$work/src" >/dev/null
# Apply Omarchy patches (using Qt 6.10-safe pragma patch instead of Arch Qt 6.12 -> 6.11 rewrite)
for p in \
  accept-omarchy-pragma-qt610.patch \
  quickshell-layershell-cursor.patch \
  quickshell-async-powerprofiles.patch; do
  echo "   Applying patch: $p"
  patch -Np1 --fuzz=0 -i "$PATCH_DIR/quickshell/$p"
done
popd >/dev/null

# Detect Ubuntu multiarch Qt6 QML path relative to /usr
qml_dir=$(qtpaths6 --query QT_INSTALL_QML)
qml_prefix="${qml_dir#/usr/}"
echo "   Qt6 QML install prefix: $qml_prefix"

cmake -S "$work/src" -B "$work/build" -G Ninja -W no-dev \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DDISTRIBUTOR="Omarchy" \
  -DCRASH_HANDLER=OFF -DCRASH_REPORTER=OFF \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DINSTALL_QML_PREFIX="$qml_prefix"
cmake --build "$work/build" -j "$JOBS"
DESTDIR="$work/stage" cmake --install "$work/build"
install -Dm644 "$work/src/LICENSE" "$work/stage/usr/share/licenses/quickshell/LICENSE"

make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
  "Flexible toolkit for making desktop shells with QtQuick (Omarchy Quattro patched)" \
  "libqt6core6t64, libqt6gui6, libqt6qml6, libqt6quick6, libqt6svg6, libqt6waylandclient6, libpipewire-0.3-0t64, libjemalloc2, libpam0g, libpolkit-gobject-1-0" \
  "" "" "" 1

rm -rf "$work"
echo "==> Quickshell build complete!"

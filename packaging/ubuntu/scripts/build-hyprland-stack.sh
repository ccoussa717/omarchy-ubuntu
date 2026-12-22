#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/deb-helper.sh"

ARCH="$(dpkg --print-architecture)"
OUT_DIR="${OUT_DIR:-/out}"
CACHE_DIR="${CACHE_DIR:-/cache}"
PATCH_DIR="${PATCH_DIR:-/patches}"
BUILD_ROOT="/tmp/build-hypr"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$OUT_DIR" "$CACHE_DIR" "$BUILD_ROOT"

export PKG_CONFIG_PATH="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig:${PKG_CONFIG_PATH:-}"
export CMAKE_PREFIX_PATH="/usr:${CMAKE_PREFIX_PATH:-}"

install_or_build_cmake() {
  local name="$1"
  local ver="$2"
  local url="$3"
  local desc="$4"
  local ldcfg="${5:-1}"
  local extra_cmake="${6:-}"
  local deb_ver="${ver}-$(pkg_rev "$name")"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"

  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping build for $name ($deb_ver), installing cached .deb"
    dpkg -i --force-overwrite "$deb_file"
    return 0
  fi

  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "$url" "$tarfile"

  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_CXX_FLAGS="-I/usr/include/lua5.4"  \
    $extra_cmake
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"

  local ubuntu_repl=""
  case "$name" in
    hyprcursor)   ubuntu_repl="libhyprcursor0" ;;
    hyprlang)     ubuntu_repl="libhyprlang2" ;;
    hyprwire)     ubuntu_repl="libhyprwire3" ;;
    hyprutils)    ubuntu_repl="libhyprutils10" ;;
    hyprgraphics) ubuntu_repl="libhyprgraphics4" ;;
    aquamarine)   ubuntu_repl="libaquamarine9" ;;
  esac
  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" "$desc" "" "$ubuntu_repl" "$ubuntu_repl" "$ubuntu_repl" "$ldcfg"
  dpkg -i --force-overwrite "$deb_file"
  rm -rf "$work"
}

# 1. hyprland-protocols (meson, arch=all)
build_hyprland_protocols() {
  local name="hyprland-protocols"
  local ver="$(pkg_ver hyprland-protocols)"
  local deb_ver="${ver}-$(pkg_rev hyprland-protocols)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_all.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Installing cached $name"
    dpkg -i --force-overwrite "$deb_file"
    return 0
  fi
  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/hyprwm/hyprland-protocols/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1
  cmake -S "$work/src" -B "$work/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build" 
  make_deb "$name" "$deb_ver" "all" "$work/stage" "$OUT_DIR" "Wayland protocol extensions for Hyprland" "" "" "" "" 0
  dpkg -i --force-overwrite "$deb_file"
  rm -rf "$work"
}

build_hyprland_protocols

# 2. hyprwayland-scanner
install_or_build_cmake "hyprwayland-scanner" "$(pkg_ver hyprwayland-scanner)" \
  "https://github.com/hyprwm/hyprwayland-scanner/archive/refs/tags/v$(pkg_ver hyprwayland-scanner).tar.gz" \
  "Hyprland implementation of wayland-scanner" 0

# 3. hyprutils
install_or_build_cmake "hyprutils" "$(pkg_ver hyprutils)" \
  "https://github.com/hyprwm/hyprutils/archive/refs/tags/v$(pkg_ver hyprutils).tar.gz" \
  "Hyprland utilities library" 1

# 4. hyprgraphics
install_or_build_cmake "hyprgraphics" "$(pkg_ver hyprgraphics)" \
  "https://github.com/hyprwm/hyprgraphics/archive/refs/tags/v$(pkg_ver hyprgraphics).tar.gz" \
  "Hyprland graphics and resource utilities" 1

# 5. hyprlang
install_or_build_cmake "hyprlang" "$(pkg_ver hyprlang)" \
  "https://github.com/hyprwm/hyprlang/archive/refs/tags/v$(pkg_ver hyprlang).tar.gz" \
  "Official implementation library for the hypr config language" 1

# 6. hyprcursor
install_or_build_cmake "hyprcursor" "$(pkg_ver hyprcursor)" \
  "https://github.com/hyprwm/hyprcursor/archive/refs/tags/v$(pkg_ver hyprcursor).tar.gz" \
  "Hyprland cursor format, library and utilities" 1

# 7. hyprwire
install_or_build_cmake "hyprwire" "$(pkg_ver hyprwire)" \
  "https://github.com/hyprwm/hyprwire/archive/refs/tags/v$(pkg_ver hyprwire).tar.gz" \
  "Fast and consistent wire protocol for IPC" 1

# 8. aquamarine (with 7 Omarchy patches)
build_aquamarine() {
  local name="aquamarine"
  local ver="$(pkg_ver aquamarine)"
  local deb_ver="${ver}-$(pkg_rev aquamarine)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Installing cached $name"
    dpkg -i --force-overwrite "$deb_file"
    return 0
  fi
  echo "==> Building $name $ver (with 7 Omarchy patches)"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/hyprwm/aquamarine/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  for p in \
    0001-drm-re-read-possible-CRTCs-when-rescanning-connectors.patch \
    0004-drm-reconnect-an-output-whose-connector-gained-modes.patch \
    aq-ctm-none-is-identity.patch \
    aq-splash-adopt.patch \
    aq-hdr-none-stays-none.patch \
    drm-skip-modifiers-already-in-the-plane-format-list.patch \
    aquamarine-0001-gbm-egl-fallback.patch; do
    echo "   Applying patch: $p"
    patch -Np1 --fuzz=0 -i "$PATCH_DIR/aquamarine/$p"
  done
  popd >/dev/null

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_CXX_FLAGS="-I/usr/include/lua5.4" 
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Very light Linux rendering backend library (Omarchy patched)" \
    "hyprutils" "" "" "" 1
  dpkg -i --force-overwrite "$deb_file"
  rm -rf "$work"
}

build_aquamarine

# 8.5. wayland-protocols 1.49 (build-time XML protocols needed by Hyprland 0.57.2)
build_wayland_protocols() {
  local ver="1.49"
  if pkg-config --atleast-version="$ver" wayland-protocols 2>/dev/null; then
    return 0
  fi
  echo "==> Installing build-time wayland-protocols $ver"
  local tarfile="$CACHE_DIR/wayland-protocols-${ver}.tar.xz"
  fetch_tarball "https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/${ver}/downloads/wayland-protocols-${ver}.tar.xz" "$tarfile"
  local work="$BUILD_ROOT/wayland-protocols"
  rm -rf "$work"
  mkdir -p "$work/src"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1
    sed -i "/--strict/d" "$work/src/include/wayland-protocols/meson.build"
  meson setup "$work/build" "$work/src" --prefix=/usr -Dtests=false
  ninja -C "$work/build" install
  rm -rf "$work"
}
build_wayland_protocols

# 9. hyprland (with 8 Omarchy patches + Lua enabled)
build_hyprland() {
  local name="hyprland"
  local ver="$(pkg_ver hyprland)"
  local deb_ver="${ver}-$(pkg_rev hyprland)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Installing cached $name"
    dpkg -i --force-overwrite "$deb_file"
    return 0
  fi
  echo "==> Building $name $ver (with 8 Omarchy patches)"
  local tarfile="$CACHE_DIR/hyprland-source-v${ver}.tar.gz"
  fetch_tarball "https://github.com/hyprwm/Hyprland/releases/download/v${ver}/source-v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  for p in \
    nvidia-egl-teardown.patch \
    wl-output-global-grace.patch \
    monitor-rule-vrr.patch \
    held-pointer-without-keyboard-focus.patch \
    hypr-monitor-added-zoom.patch \
    hypr-startup-hold.patch \
    hypr-startup-cursor.patch \
    modeless-monitor-blur-refresh.patch \
    ubuntu-gcc15-truthy.patch \
    ubuntu-gcc15-subview.patch; do
    echo "   Applying patch: $p"
    patch -Np1 --fuzz=0 -i "$PATCH_DIR/hyprland/$p"
  done
  # Upstream PKGBUILD glaze relaxation
  sed -i -e "/find_package.glaze/s/7\.\.\.<8 //" CMakeLists.txt hyprpm/CMakeLists.txt start/CMakeLists.txt 2>/dev/null || true
  popd >/dev/null

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_CXX_FLAGS="-I/usr/include/lua5.4"  \
    -DCMAKE_SKIP_RPATH=ON \
    -DNO_UWSM=OFF \
    -DBUILD_TESTING=OFF
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"
  rm -f "$work/stage/usr/include/hyprland/src/version.h.in"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Dynamic tiling Wayland compositor (Omarchy Quattro $(pkg_ver hyprland))" \
    "aquamarine, hyprutils, hyprgraphics, hyprlang, hyprcursor, hyprwire" \
    "wayland-compositor" "" "" 1
  dpkg -i --force-overwrite "$deb_file"
  rm -rf "$work"
}

build_hyprland

# 10. omarchy-hyprland-titlebars (ABI pinned to hyprland 0.57.2)
build_titlebars() {
  local name="omarchy-hyprland-titlebars"
  local ver="$(pkg_ver omarchy-hyprland-titlebars)"
  local deb_ver="${ver}-$(pkg_rev omarchy-hyprland-titlebars)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Installing cached $name"
    dpkg -i --force-overwrite "$deb_file"
    return 0
  fi
  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/omarchy-hyprland-titlebars/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_CXX_FLAGS="-I/usr/include/lua5.4" 
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"

  # Ensure /usr/lib/omarchy-hyprland-titlebars/titlebars.so exists (Omarchy workspace-modes.lua path)
  if [[ ! -f "$work/stage/usr/lib/omarchy-hyprland-titlebars/titlebars.so" ]]; then
    local found
    found=$(find "$work/stage" -name "titlebars.so" | head -n 1 || true)
    if [[ -n "$found" ]]; then
      mkdir -p "$work/stage/usr/lib/omarchy-hyprland-titlebars"
      cp -a "$found" "$work/stage/usr/lib/omarchy-hyprland-titlebars/titlebars.so"
    fi
  fi

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Titlebars for Omarchy floating workspaces" \
    "hyprland (= $(pkg_ver hyprland)-$(pkg_rev hyprland)), hyprlang, hyprutils" "" "" "" 0
  dpkg -i --force-overwrite "$deb_file"
  rm -rf "$work"
}

build_titlebars

# 10.5. hyprtoolkit (needed by xdg-desktop-portal-hyprland 1.5.0)
install_or_build_cmake "hyprtoolkit" "$(pkg_ver hyprtoolkit)" \
  "https://github.com/hyprwm/hyprtoolkit/archive/refs/tags/v$(pkg_ver hyprtoolkit).tar.gz" \
  "Modern C++ Wayland-native GUI toolkit for Hyprland" 1

# 11. xdg-desktop-portal-hyprland
install_or_build_cmake "xdg-desktop-portal-hyprland" "$(pkg_ver xdg-desktop-portal-hyprland)" \
  "https://github.com/hyprwm/xdg-desktop-portal-hyprland/archive/refs/tags/v$(pkg_ver xdg-desktop-portal-hyprland).tar.gz" \
  "xdg-desktop-portal backend for Hyprland" 0

# 12. hyprpicker & hyprsunset 0.4.0
install_or_build_cmake "hyprpicker" "$(pkg_ver hyprpicker)" \
  "https://github.com/hyprwm/hyprpicker/archive/refs/tags/v$(pkg_ver hyprpicker).tar.gz" \
  "wlroots-compatible Wayland color picker" 0

install_or_build_cmake "hyprsunset" "$(pkg_ver hyprsunset)" \
  "https://github.com/hyprwm/hyprsunset/archive/refs/tags/v$(pkg_ver hyprsunset).tar.gz" \
  "Application to enable a blue-light filter on Hyprland" 0

echo "==> Stage 1 (Hyprland stack) complete!"
ls -lh "$OUT_DIR"

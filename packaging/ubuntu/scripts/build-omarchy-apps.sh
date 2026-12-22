#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/deb-helper.sh"

ARCH="$(dpkg --print-architecture)"
OUT_DIR="${OUT_DIR:-/out}"
CACHE_DIR="${CACHE_DIR:-/cache}"
BUILD_ROOT="/tmp/build-apps"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$OUT_DIR" "$CACHE_DIR" "$BUILD_ROOT"
export CMAKE_BUILD_PARALLEL_LEVEL="$JOBS"
export MAKEFLAGS="-j$JOBS"

# Helper for omacom Qt6 apps that use ./bin/build
build_omacom_qt_app() {
  local name="$1"
  local ver="$2"
  local url="$3"
  local desc="$4"
  local deps="$5"
  local icon_rel="$6"
  local desktop_rel="$7"
  local extra_license="${8:-}"
  local deb_ver="${ver}-$(pkg_rev "$name")"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"

  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi

  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "$url" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  ./bin/build
  install -Dm755 "build/$name" "$work/stage/usr/bin/$name"
  [[ -f LICENSE ]] && install -Dm644 LICENSE "$work/stage/usr/share/licenses/$name/LICENSE"
  [[ -n "$extra_license" && -f "$extra_license" ]] && install -Dm644 "$extra_license" "$work/stage/usr/share/licenses/$name/$(basename "$extra_license")"
  [[ -f "$icon_rel" ]] && install -Dm644 "$icon_rel" "$work/stage/usr/share/icons/hicolor/scalable/apps/$name.svg"
  [[ -f "$desktop_rel" ]] && install -Dm644 "$desktop_rel" "$work/stage/usr/share/applications/$name.desktop"
  [[ -f README.md ]] && install -Dm644 README.md "$work/stage/usr/share/doc/$name/README.md"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" "$desc" "$deps" "" "" "" 0
  rm -rf "$work"
}

# 1. HYPE (slide decks)
build_omacom_qt_app "hype" "$(pkg_ver hype)" \
  "https://github.com/omacom/hype/archive/refs/tags/v$(pkg_ver hype).tar.gz" \
  "Simple Markdown presentations with a visual slide editor" \
  "ffmpeg, hicolor-icon-theme, libqt6core6t64, libqt6qml6, libqt6quick6, libqt6multimedia6, libqt6svg6, libqt6waylandclient6, libsource-highlight4t64, libwebp7, zlib1g, xdg-desktop-portal" \
  "pkgbuild/hype.svg" "pkgbuild/hype.desktop"

# 2. MONOLOGUE (webcam recording) - needs TurboJPEG 3 API (Ubuntu 26.04 ships 2.1.5)
build_monologue() {
  local name="monologue"
  local ver="$(pkg_ver monologue)"
  local deb_ver="${ver}-$(pkg_rev monologue)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi

  # Build static libjpeg-turbo 3.1.0 into /tmp/tj3 (no conflict with system libturbojpeg0)
  local tj_prefix="/tmp/tj3"
  if [[ ! -f "$tj_prefix/lib/libturbojpeg.a" && ! -f "$tj_prefix/lib64/libturbojpeg.a" ]]; then
    echo "==> Building static libjpeg-turbo 3.1.0 for monologue"
    local tj_tar="$CACHE_DIR/libjpeg-turbo-3.1.0.tar.gz"
    fetch_tarball "https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/3.1.0/libjpeg-turbo-3.1.0.tar.gz" "$tj_tar"
    local tj_work="$BUILD_ROOT/tj3"
    rm -rf "$tj_work"
    mkdir -p "$tj_work/src"
    tar -xf "$tj_tar" -C "$tj_work/src" --strip-components=1
    cmake -S "$tj_work/src" -B "$tj_work/build" -G Ninja       -DCMAKE_BUILD_TYPE=Release       -DCMAKE_INSTALL_PREFIX="$tj_prefix"       -DCMAKE_INSTALL_LIBDIR=lib       -DCMAKE_POSITION_INDEPENDENT_CODE=ON       -DENABLE_SHARED=OFF       -DENABLE_STATIC=ON       -DWITH_SIMD=OFF
    cmake --build "$tj_work/build" -j "$JOBS"
    cmake --install "$tj_work/build"
    rm -rf "$tj_work"
  fi

  PKG_CONFIG_PATH="$tj_prefix/lib/pkgconfig:${PKG_CONFIG_PATH:-}"   build_omacom_qt_app "monologue" "$(pkg_ver monologue)"     "https://github.com/omacom/monologue/archive/refs/tags/v$(pkg_ver monologue).tar.gz"     "Simple, theme-synced webcam recorder for Omarchy"     "ffmpeg, hicolor-icon-theme, libpulse0, libqt6core6t64, libqt6qml6, libqt6quick6, libqt6multimedia6, libqt6svg6, libqt6waylandclient6, xdg-desktop-portal"     "pkgbuild/monologue.svg" "pkgbuild/monologue.desktop"
}
build_monologue

# 3. DISKTREE (disk utilities - prebuilt binary tarball)
build_disktree() {
  local name="disktree"
  local ver="$(pkg_ver disktree)"
  local deb_ver="${ver}-$(pkg_rev disktree)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Packaging $name $ver (prebuilt binary)"
  local carch="x86_64"
  [[ "$ARCH" == "arm64" ]] && carch="aarch64"
  local tarfile="$CACHE_DIR/${name}-${ver}-${carch}-linux.tar.gz"
  fetch_tarball "https://github.com/tobi/disktree/releases/download/v${ver}/${name}-${ver}-${carch}-linux.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  install -Dm755 "$name" "$work/stage/usr/bin/$name"
  mkdir -p "$work/stage/usr/share/applications"
  sed -e "s|@BINDIR@/||" -e "s|@VERSION@|$ver|" "${name}.desktop.in" \
    > "$work/stage/usr/share/applications/${name}.desktop"
  chmod 644 "$work/stage/usr/share/applications/${name}.desktop"
  install -Dm644 "${name}.svg" "$work/stage/usr/share/icons/hicolor/scalable/apps/${name}.svg"
  install -Dm644 LICENSE "$work/stage/usr/share/licenses/${name}/LICENSE"
  install -Dm644 README.md "$work/stage/usr/share/doc/${name}/README.md"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Disk space treemap for Omarchy: see what fills a disk by kind, mark what should go, and remove it" \
    "libxcb1, libxkbcommon0, libxkbcommon-x11-0, libwayland-client0, libvulkan1" \
    "disktree-bin" "" "" 0
  rm -rf "$work"
}
build_disktree

# 4. OMAWRITE
build_omacom_qt_app "omawrite" "$(pkg_ver omawrite)" \
  "https://github.com/omacom/omawrite/archive/refs/tags/v$(pkg_ver omawrite).tar.gz" \
  "Dead-simple Markdown writing app built with Qt Quick" \
  "hicolor-icon-theme, libqt6core6t64, libqt6qml6, libqt6quick6, libqt6waylandclient6, xdg-desktop-portal" \
  "pkgbuild/omawrite.svg" "pkgbuild/omawrite.desktop" "fonts/OFL.txt"

# 5. OMAVIEW
build_omacom_qt_app "omaview" "$(pkg_ver omaview)" \
  "https://github.com/omacom/omaview/archive/refs/tags/v$(pkg_ver omaview).tar.gz" \
  "Omarchy picture viewer and media player" \
  "ffmpeg, hicolor-icon-theme, libqt6core6t64, libqt6qml6, libqt6quick6, libqt6multimedia6, libqt6svg6, libqt6waylandclient6, wl-clipboard, xdg-desktop-portal" \
  "share/omaview.svg" "share/omaview.desktop"

# 6. OMACALC
build_omacom_qt_app "omacalc" "$(pkg_ver omacalc)" \
  "https://github.com/omacom-io/omacalc/archive/refs/tags/v$(pkg_ver omacalc).tar.gz" \
  "Dead-simple calculator built with Qt Quick" \
  "hicolor-icon-theme, libqt6core6t64, libqt6qml6, libqt6quick6, libqt6waylandclient6, xdg-desktop-portal" \
  "pkgbuild/omacalc.svg" "pkgbuild/omacalc.desktop" "fonts/OFL.txt"

# 7. OMASNAP
build_omasnap() {
  local name="omasnap"
  local ver="$(pkg_ver omasnap)"
  local deb_ver="${ver}-$(pkg_rev omasnap)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/omasnap/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"
  install -Dm644 "$work/src/README.md" "$work/stage/usr/share/doc/$name/README.md"
  install -Dm644 "$work/src/LICENSE" "$work/stage/usr/share/licenses/$name/LICENSE"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Native Wayland screenshot and annotation overlay for Hyprland" \
    "liblayershellqtinterface6, libdeflate0, libqt6core6t64, libqt6gui6, libqt6widgets6, tesseract-ocr, tesseract-ocr-eng, wl-clipboard, xdg-utils" \
    "" "" "" 0
  rm -rf "$work"
}
build_omasnap

# 8. OWE (Wallpaper Engine)
build_owe() {
  local name="owe"
  local ver="$(pkg_ver owe)"
  local deb_ver="${ver}-$(pkg_rev owe)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/owe/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  meson setup "$work/build" "$work/src" -Dbuildtype=release -Dprefix=/usr
  ninja -C "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" ninja -C "$work/build" install

  mkdir -p "$work/stage/usr/lib/systemd/user"
  sed "s|%h/.local/bin/owed|/usr/bin/owed|" "$work/src/systemd/owed.service" \
    > "$work/stage/usr/lib/systemd/user/owed.service"
  install -Dm755 "$work/src/hooks/owe-idle" "$work/stage/usr/bin/owe-idle"
  install -Dm644 "$work/src/hooks/theme-set.d/10-owe-sync" "$work/stage/usr/share/owe/10-owe-sync"
  install -Dm644 "$work/src/config/config.toml" "$work/stage/usr/share/doc/$name/config.toml.example"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "High-performance wallpaper engine for Omarchy (mp4, gif, stills)" \
    "libmpv2, ffmpeg, libwayland-client0, libepoxy0, socat" \
    "" "" "" 0
  rm -rf "$work"
}
build_owe

# 9. QTENGINE (Qt6 platform theme)
build_qtengine() {
  local name="qtengine"
  local ver="$(pkg_ver qtengine)"
  local deb_ver="${ver}-$(pkg_rev qtengine)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver (Qt6)"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/kossLAN/qtengine/archive/refs/tags/${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  local qt6_plugins
  qt6_plugins=$(qtpaths6 --query QT_INSTALL_PLUGINS)
  qt6_plugins="${qt6_plugins#/usr/}"

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_SKIP_INSTALL_RPATH=ON \
    -DCMAKE_REQUIRE_FIND_PACKAGE_Qt6QuickControls2=ON \
    -DBUILD_QT5=OFF \
    -DQT6_PLUGINDIR="$qt6_plugins"
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"
  install -Dm644 "$work/src/LICENSE" "$work/stage/usr/share/licenses/$name/LICENSE"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Configurable Qt6 platform theme using KDE color schemes" \
    "libqt6core6t64, libqt6gui6, libqt6widgets6, libqt6quickcontrols2-6, libkf6colorscheme6, libkf6configcore6, libkf6iconthemes6" \
    "" "" "" 1
  rm -rf "$work"
}
build_qtengine

# 10. TTFX (Rust)
build_ttfx() {
  local name="ttfx"
  local ver="$(pkg_ver ttfx)"
  local deb_ver="${ver}-$(pkg_rev ttfx)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver (Rust)"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/ttfx/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  cargo build --locked --release -j "$JOBS"
  install -Dm755 target/release/ttfx "$work/stage/usr/bin/ttfx"
  install -Dm644 LICENSE "$work/stage/usr/share/licenses/$name/LICENSE"
  [[ -f NOTICE ]] && install -Dm644 NOTICE "$work/stage/usr/share/licenses/$name/NOTICE"
  install -Dm644 README.md "$work/stage/usr/share/doc/$name/README.md"
  target/release/ttfx --print-completion bash | install -Dm644 /dev/stdin "$work/stage/usr/share/bash-completion/completions/ttfx"
  target/release/ttfx --print-completion zsh | install -Dm644 /dev/stdin "$work/stage/usr/share/zsh/vendor-completions/_ttfx"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Terminal text effects as a single static binary" \
    "" "" "" "" 0
  rm -rf "$work"
}
build_ttfx

# 11. OMARCHY-SCREENSAVER (Rust)
build_screensaver() {
  local name="omarchy-screensaver"
  local ver="$(pkg_ver omarchy-screensaver)"
  local deb_ver="${ver}-$(pkg_rev omarchy-screensaver)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver (Rust)"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/omarchy-screensaver/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  cargo build --locked --release -j "$JOBS"
  install -Dm755 target/release/omarchy-launch-screensaver "$work/stage/usr/lib/$name/omarchy-screensaver"
  install -Dm644 LICENSE "$work/stage/usr/share/licenses/$name/LICENSE"
  install -Dm644 README.md "$work/stage/usr/share/doc/$name/README.md"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Native Wayland screensaver for Omarchy" \
    "libxkbcommon0, libfontconfig1" "" "" "" 0
  rm -rf "$work"
}
build_screensaver

# 12. OMARCHY-LOCAL-AI (arch=all)
build_local_ai() {
  local name="omarchy-local-ai"
  local ver="$(pkg_ver omarchy-local-ai)"
  local deb_ver="${ver}-$(pkg_rev omarchy-local-ai)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_all.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Packaging $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/omarchy-local-ai/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage/usr/share/$name" "$work/stage/usr/bin"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  cp -a catalog.toml best.toml recipes runtimes reviews measurements "$work/stage/usr/share/$name/"
  install -Dm644 agent_local.py "$work/stage/usr/share/$name/agent_local.py"
  install -Dm755 omarchy-local-ai "$work/stage/usr/share/$name/omarchy-local-ai"
  ln -s "/usr/share/$name/omarchy-local-ai" "$work/stage/usr/bin/$name"
  install -Dm644 README.md "$work/stage/usr/share/doc/$name/README.md"
  [[ -f docs/engine.md ]] && install -Dm644 docs/engine.md "$work/stage/usr/share/doc/$name/engine.md"
  install -Dm644 LICENSE "$work/stage/usr/share/licenses/$name/LICENSE"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "all" "$work/stage" "$OUT_DIR" \
    "Run open models locally for Omarchy coding agents, with curated recipes per machine" \
    "python3, systemd" "" "" "" 0
  rm -rf "$work"
}
build_local_ai

# 13. Theme media packages (stills, intros, loops)
build_theme_media() {
  local name="$1"
  local ver="$2"
  local subdir="$3"
  local desc="$4"
  local deb_ver="${ver}-$(pkg_rev omarchy-local-ai)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_all.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Packaging $name $ver"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/${name}/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  pushd "$work/src" >/dev/null
  shopt -s nullglob
  for item in */*; do
    [[ -f "$item" ]] || continue
    local theme="${item%%/*}"
    local fname="${item#*/}"
    if [[ -n "$subdir" ]]; then
      install -Dm644 "$item" "$work/stage/usr/share/omarchy/themes/$theme/backgrounds/$subdir/$fname"
    else
      install -Dm644 "$item" "$work/stage/usr/share/omarchy/themes/$theme/backgrounds/$fname"
    fi
  done
  [[ -f LICENSE ]] && install -Dm644 LICENSE "$work/stage/usr/share/licenses/$name/LICENSE"
  popd >/dev/null

  make_deb "$name" "$deb_ver" "all" "$work/stage" "$OUT_DIR" "$desc" "" "" "" "" 0
  rm -rf "$work"
}

build_theme_media "omarchy-themes-backgrounds" "$(pkg_ver omarchy-themes-backgrounds)" "" "Background stills for Omarchy themes"
build_theme_media "omarchy-themes-intros" "$(pkg_ver omarchy-themes-intros)" "intros" "Background intro videos for Omarchy themes"
build_theme_media "omarchy-themes-loops" "$(pkg_ver omarchy-themes-loops)" "loops" "Live background loops for Omarchy themes"


# ---------------------------------------------------------------------------
# folio (Omarchy native Qt6 file manager & FileChooser portal)
# ---------------------------------------------------------------------------
build_folio() {
  local name="folio"
  local ver="$(pkg_ver folio)"
  local deb_ver="${ver}-$(pkg_rev folio)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_${ARCH}.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Building $name $ver (Qt6)"
  local tarfile="$CACHE_DIR/${name}-${ver}.tar.gz"
  fetch_tarball "https://github.com/omacom/folio/archive/refs/tags/v${ver}.tar.gz" "$tarfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage"
  tar -xf "$tarfile" -C "$work/src" --strip-components=1

  cmake -S "$work/src" -B "$work/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DBUILD_TESTING=OFF
  cmake --build "$work/build" -j "$JOBS"
  DESTDIR="$work/stage" cmake --install "$work/build"
  # Folio refuses to load plugins if directories or scripts are group/world writable.
  chmod -R go-w "$work/stage/usr/share/folio"

  make_deb "$name" "$deb_ver" "$ARCH" "$work/stage" "$OUT_DIR" \
    "Files: Omarchy file manager, quiet, keyboard-first and following the theme" \
    "hicolor-icon-theme, libarchive13t64, libfontconfig1, libglib2.0-0t64, libqt6concurrent6, libqt6core6t64, libqt6dbus6, libqt6gui6, libqt6multimedia6, libqt6network6, libqt6qml6, libqt6quick6, libqt6quickcontrols2-6, libqt6svg6, libqt6waylandclient6, libwayland-client0, qml6-module-qtcore, qml6-module-qtmultimedia, qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-effects, qml6-module-qtquick-layouts, qml6-module-qtquick-pdf, qml6-module-qtquick-shapes, qml6-module-qtquick-window, qt6-image-formats-plugins, xdg-utils, zlib1g" \
    "" "" "" 0
  rm -rf "$work"
}
build_folio

# ---------------------------------------------------------------------------
# ttf-jetbrains-mono-nerd-basic (Nerd Font glyphs for bar, menu & OSD)
# ---------------------------------------------------------------------------
build_jetbrains_nerd_font() {
  local name="ttf-jetbrains-mono-nerd-basic"
  local ver="$(pkg_ver ttf-jetbrains-mono-nerd-basic)"
  local deb_ver="${ver}-$(pkg_rev ttf-jetbrains-mono-nerd-basic)"
  local deb_file="$OUT_DIR/${name}_${deb_ver}_all.deb"
  if [[ -f "$deb_file" ]]; then
    echo "==> Skipping $name ($deb_ver) - already built"
    return 0
  fi
  echo "==> Packaging $name $ver"
  local zipfile="$CACHE_DIR/JetBrainsMono-${ver}.zip"
  fetch_tarball "https://github.com/ryanoasis/nerd-fonts/releases/download/v${ver}/JetBrainsMono.zip" "$zipfile"
  local work="$BUILD_ROOT/$name"
  rm -rf "$work"
  mkdir -p "$work/src" "$work/stage/usr/share/fonts/TTF" "$work/stage/usr/share/licenses/$name"
  unzip -q -o "$zipfile"     JetBrainsMonoNerdFont-Regular.ttf     JetBrainsMonoNerdFont-Bold.ttf     JetBrainsMonoNerdFont-Italic.ttf     JetBrainsMonoNerdFont-BoldItalic.ttf     OFL.txt -d "$work/src"
  for weight in Regular Bold Italic BoldItalic; do
    install -Dm644 "$work/src/JetBrainsMonoNerdFont-${weight}.ttf"       "$work/stage/usr/share/fonts/TTF/JetBrainsMonoNerdFont-${weight}.ttf"
  done
  install -Dm644 "$work/src/OFL.txt" "$work/stage/usr/share/licenses/$name/OFL.txt"
  make_deb "$name" "$deb_ver" "all" "$work/stage" "$OUT_DIR"     "Basic JetBrains Mono Nerd Font family (Omarchy)" "" "ttf-font-nerd, ttf-jetbrains-mono-nerd" "" "" 0
  rm -rf "$work"
}

build_jetbrains_nerd_font

echo "==> Stage 2 (Omarchy companion apps + themes) complete!"
ls -lh "$OUT_DIR"

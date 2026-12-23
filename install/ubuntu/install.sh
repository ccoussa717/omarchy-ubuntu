#!/usr/bin/env bash
set -euo pipefail

# Omarchy Quattro Installer for Ubuntu 26.04 LTS
# SAFETY GUARANTEES:
#   - NEVER enables LUKS / full-disk encryption
#   - NEVER touches GRUB, systemd-boot, EFI, or initramfs
#   - NEVER disables or modifies sshd or tailscaled
#   - NEVER overwrites existing GNOME or Noctalia desktop configs

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OMARCHY_VERSION="$(<"$REPO_ROOT/VERSION")"
LOCAL_DEBS="$REPO_ROOT/packaging/ubuntu/out"
DOWNLOADS="$REPO_ROOT/packaging/ubuntu/download"
# build-all.sh stamps the packages it built with their version. Any others in
# out/ were left by an earlier release, so download this release's instead.
if [[ -n "${OMARCHY_DEB_DIR:-}" ]]; then
  DEB_DIR="$OMARCHY_DEB_DIR"
elif [[ "$(cat "$LOCAL_DEBS/.version" 2>/dev/null)" == "$OMARCHY_VERSION" ]]; then
  DEB_DIR="$LOCAL_DEBS"
else
  DEB_DIR="$DOWNLOADS/v$OMARCHY_VERSION"
fi
TARGET_USER="${SUDO_USER:-$USER}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

RELEASE_REPO="${OMARCHY_RELEASE_REPO:-https://github.com/ccoussa717/omarchy-ubuntu}"
DEFAULT_RELEASE_TAG="v$OMARCHY_VERSION"
DEFAULT_RELEASE_ASSET="omarchy-ubuntu-debs-${DEFAULT_RELEASE_TAG}-amd64.tar.gz"
DEFAULT_RELEASE_SHA256="$(awk -v f="$DEFAULT_RELEASE_ASSET" '$2 == f { print $1 }' "$REPO_ROOT/packaging/ubuntu/release.sha256")"
RELEASE_TAG="${OMARCHY_RELEASE_TAG:-$DEFAULT_RELEASE_TAG}"
RELEASE_ASSET="${OMARCHY_RELEASE_ASSET:-omarchy-ubuntu-debs-${RELEASE_TAG}-amd64.tar.gz}"
RELEASE_SHA256="${OMARCHY_RELEASE_SHA256:-}"

if [[ -r /etc/os-release ]]; then
  source /etc/os-release
  if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "26.04" ]]; then
    echo "Warning: Designed for Ubuntu 26.04 LTS (detected: ${PRETTY_NAME:-unknown}). Continuing..." >&2
  fi
fi

fetch_prebuilt_debs() {
  local arch
  arch="$(dpkg --print-architecture 2>/dev/null || uname -m)"
  if [[ "$arch" != "amd64" && "$arch" != "x86_64" ]]; then
    echo "Error: Prebuilt release packages target amd64 (detected: $arch)." >&2
    echo "Build from source instead: ./packaging/ubuntu/scripts/build-all.sh" >&2
    exit 1
  fi

  if ! command -v curl >/dev/null 2>&1; then
    echo "==> Installing curl and ca-certificates to fetch prebuilt release packages..."
    sudo apt-get update -qq
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends curl ca-certificates
  fi

  local archive_url sums_url archive_path expected_sha
  _OMARCHY_TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "${_OMARCHY_TMP_DIR:-}"' EXIT
  local tmp_dir="$_OMARCHY_TMP_DIR"

  archive_url="${RELEASE_REPO%/}/releases/download/${RELEASE_TAG}/${RELEASE_ASSET}"
  archive_path="$tmp_dir/$RELEASE_ASSET"

  echo "==> Downloading prebuilt .deb bundle ($RELEASE_ASSET)..."
  curl -fL --retry 3 --retry-delay 2 "$archive_url" -o "$archive_path"

  if [[ -n "$RELEASE_SHA256" ]]; then
    expected_sha="$RELEASE_SHA256"
  elif [[ "$RELEASE_ASSET" == "$DEFAULT_RELEASE_ASSET" && -n "$DEFAULT_RELEASE_SHA256" ]]; then
    expected_sha="$DEFAULT_RELEASE_SHA256"
  else
    sums_url="${RELEASE_REPO%/}/releases/download/${RELEASE_TAG}/SHA256SUMS.txt"
    echo "==> Fetching SHA256SUMS.txt for $RELEASE_TAG..."
    curl -fsSL --retry 3 --retry-delay 2 "$sums_url" -o "$tmp_dir/SHA256SUMS.txt"
    expected_sha="$(awk -v f="$RELEASE_ASSET" '$2 == f { print $1; exit }' "$tmp_dir/SHA256SUMS.txt")"
    if [[ -z "$expected_sha" ]]; then
      echo "Error: Could not find SHA256 entry for $RELEASE_ASSET in $sums_url" >&2
      exit 1
    fi
  fi

  echo "==> Verifying SHA256 digest of $RELEASE_ASSET..."
  printf '%s  %s\n' "$expected_sha" "$archive_path" | sha256sum -c -

  # Unpack beside the target and rename, so an interrupted run leaves no partial set.
  local unpacked="$DEB_DIR.partial"
  rm -rf "$unpacked"
  mkdir -p "$unpacked"
  echo "==> Extracting prebuilt .deb packages into $DEB_DIR..."
  tar -xzf "$archive_path" -C "$unpacked"
  rm -rf "$tmp_dir"
  _OMARCHY_TMP_DIR=""

  if ! compgen -G "$unpacked/*.deb" >/dev/null; then
    echo "Error: Archive extracted without any .deb files" >&2
    exit 1
  fi
  if [[ -d "$DEB_DIR" ]]; then rmdir "$DEB_DIR"; fi
  mv "$unpacked" "$DEB_DIR"
}

# Most releases change no package, so skip the download when all are installed.
packages_installed() {
  local name version build rest
  while IFS=$'\t' read -r name version build rest; do
    [[ $name != \#* ]] || continue
    [[ $(dpkg-query -W -f='${db:Status-Status} ${Version}' "$name" 2>/dev/null) == "installed $version-$build" ]] || return 1
  done <"$REPO_ROOT/packaging/ubuntu/scripts/packages.tsv"
}

if [[ -z "${OMARCHY_DEB_DIR:-}" ]] && packages_installed; then
  DEB_DIR=""
elif [[ ! -d "$DEB_DIR" ]] || ! compgen -G "$DEB_DIR/*.deb" >/dev/null; then
  if [[ "${OMARCHY_NO_DOWNLOAD:-0}" == "1" ]]; then
    echo "Error: No .deb packages found in $DEB_DIR (OMARCHY_NO_DOWNLOAD=1)" >&2
    echo "Build them first with ./packaging/ubuntu/scripts/build-all.sh" >&2
    exit 1
  fi
  fetch_prebuilt_debs
fi

# An existing install already has its migrations; a new one starts past them all.
FRESH_INSTALL=1
[[ ! -f /usr/share/omarchy/VERSION ]] || FRESH_INSTALL=0

echo "==> [1/6] Installing Ubuntu 26.04 runtime packages via apt..."
sudo apt-get update -qq
# Only when missing: naming an installed one upgrades it without its siblings, and
# apt then swaps the running system bus for dbus-broker, which stalls the install.
dbus=()
dpkg-query -W -f '${db:Status-Abbrev}' dbus-user-session 2>/dev/null | grep -q ^ii || dbus=(dbus-user-session)
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${dbus[@]}" \
  adwaita-icon-theme alsa-utils bash-completion bat bluez brightnessctl btop \
  curl ddcutil eza fastfetch fcitx5 fcitx5-frontend-gtk3 \
  fcitx5-frontend-gtk4 fcitx5-frontend-qt6 fd-find ffmpeg ffmpegthumbnailer \
  fontconfig fonts-font-awesome fonts-jetbrains-mono fonts-liberation fonts-noto-color-emoji \
  fonts-noto-core foot fzf gawk ghostty git gnome-disk-utility gnome-keyring \
  gnome-themes-extra grim gum gvfs-backends hicolor-icon-theme imagemagick \
  inotify-tools inxi jq lazygit less libcanberra0 libdeflate0 libdisplay-info3 \
  libeis1 libepoxy0 libgl1 libgl1-mesa-dri libgles2 libiniparser4 libjemalloc2 \
  libjxl0.11 libkf6colorscheme6 libkf6configcore6 libkf6iconthemes6 \
  liblayershellqtinterface6 liblcms2-2 libliftoff0 liblua5.4-0 libmagic1t64 \
  libmpv2 libmuparser2v5 libpam0g libpipewire-0.3-0t64 libpolkit-agent-1-0 \
  libpolkit-gobject-1-0 libpugixml1v5 libpulse0 libqt6concurrent6 libqt6core6t64 libqt6printsupport6 libqt6gui6 \
  libqt6multimedia6 libqt6qml6 libqt6quick6 libqt6quickcontrols2-6 libqt6svg6 \
  libqt6waylandclient6 libqt6widgets6 libre2-11 libsdbus-c++2 libseat1 \
  libsecret-1-0 libsecret-tools libsource-highlight4t64 libspng0 libtomlplusplus3t64 \
  libvulkan1 libwayland-client0 libwayland-egl1 libwayland-server0 libwebp7 \
  libxcb-composite0 libxcb-errors0 libxcb-res0 libxkbcommon-tools libxkbcommon-x11-0 libxkbcommon0 libzip5 mesa-vulkan-drivers \
  neovim pamixer pipewire pipewire-alsa pipewire-pulse plocate polkitd \
  power-profiles-daemon pulseaudio-utils python-is-python3 python3 python3-gi qml6-module-qt-labs-folderlistmodel \
  qml6-module-qt-labs-platform qml6-module-qt5compat-graphicaleffects \
  qml6-module-qtmultimedia qml6-module-qtqml-workerscript qml6-module-qtquick \
  qml6-module-qtquick-controls qml6-module-qtquick-dialogs \
  qml6-module-qtquick-effects qml6-module-qtquick-layouts \
  qml6-module-qtquick-shapes qml6-module-qtquick-window qrencode \
  qt6-image-formats-plugins qt6-svg-plugins qt6-wayland ripgrep rsync seatd slurp socat \
  starship tesseract-ocr tesseract-ocr-eng tmux udisks2 unzip upower uwsm vim \
  wireplumber wl-clipboard wtype x11-xserver-utils xdg-desktop-portal \
  xdg-desktop-portal-gtk xdg-terminal-exec xdg-user-dirs xdg-utils yt-dlp \
  zbar-tools zoxide

# Arch ships every QML module of Qt Declarative in one package, so plugins import
# any of them freely. Ubuntu splits them up: install the full set, plus Qt Quick 3D.
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  qml6-module-qml qml6-module-qmltime qml6-module-qt-labs-animation \
  qml6-module-qt-labs-folderlistmodel qml6-module-qt-labs-platform \
  qml6-module-qt-labs-qmlmodels qml6-module-qt-labs-settings qml6-module-qt-labs-sharedimage \
  qml6-module-qt-labs-synchronizer qml6-module-qt-labs-wavefrontmesh \
  qml6-module-qt5compat-graphicaleffects qml6-module-qtcore qml6-module-qtmultimedia \
  qml6-module-qtnetwork qml6-module-qtqml qml6-module-qtqml-models \
  qml6-module-qtqml-workerscript qml6-module-qtqml-xmllistmodel qml6-module-qtquick \
  qml6-module-qtquick-controls qml6-module-qtquick-dialogs qml6-module-qtquick-effects \
  qml6-module-qtquick-layouts qml6-module-qtquick-localstorage qml6-module-qtquick-particles \
  qml6-module-qtquick-shapes qml6-module-qtquick-shapes-designhelpers \
  qml6-module-qtquick-templates qml6-module-qtquick-timeline \
  qml6-module-qtquick-timeline-blendtrees qml6-module-qtquick-tooling \
  qml6-module-qtquick-vectorimage qml6-module-qtquick-vectorimage-helpers \
  qml6-module-qtquick-window qml6-module-qtquick3d qml6-module-qtquick3d-assetutils \
  qml6-module-qtquick3d-effects qml6-module-qtquick3d-helpers \
  qml6-module-qtquick3d-particleeffects qml6-module-qtquick3d-particles3d \
  qml6-module-qtwayland-client-texturesharing qml6-module-qtwayland-compositor

echo "==> [2/6] Installing Omarchy Quattro .deb packages (Hyprland, Quickshell, folio, hype, monologue, disktree, apps, themes)..."
if [[ -n $DEB_DIR ]]; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --allow-downgrades "$DEB_DIR"/*.deb
else
  echo "  Already installed at the right versions."
fi
sudo ldconfig

echo "==> [3/6] Installing Omarchy system tree to /usr/share/omarchy..."
sudo mkdir -p /usr/share/omarchy
for dir in agents applications bin config default docs icons migrations migrations-ubuntu shell; do
  [[ -d "$REPO_ROOT/$dir" ]] && sudo rsync -a --delete "$REPO_ROOT/$dir/" "/usr/share/omarchy/$dir/"
done
# Of install/, only what the desktop itself runs.
for f in install/helpers/{as-root,browser-policy}.sh install/user/first-run/welcome.sh install/ubuntu/first-login.sh; do
  sudo install -Dm644 "$REPO_ROOT/$f" "/usr/share/omarchy/$f"
done
for f in icon.png icon.txt logo.svg logo.txt version VERSION; do
  [[ -f "$REPO_ROOT/$f" ]] && sudo cp -f "$REPO_ROOT/$f" "/usr/share/omarchy/$f"
done
# The shell is written for Arch's newer Qt.
sudo /usr/share/omarchy/bin/omarchy-ubuntu-qml-compat tree /usr/share/omarchy/shell
# foot before 1.26 knows neither the section the themes put their colors in nor blur,
# and drops the colors with an error.
if dpkg --compare-versions "$(dpkg-query -W -f '${Version}' foot)" lt 1.26; then
  sudo sed -i -e 's/^\[colors-dark\]$/[colors]/' -e '/^blur=/d' /usr/share/omarchy/default/themed/foot.ini.tpl
  sudo sed -i "/^  glass foot\.ini /,/status=1\$/c\\  glass foot.ini '' || status=1" /usr/share/omarchy/bin/omarchy-theme-set-glass
fi
# Merge themes WITHOUT deleting backgrounds/intros/loops provided by omarchy-themes-* .debs
sudo rsync -a "$REPO_ROOT/themes/" "/usr/share/omarchy/themes/"
sudo mkdir -p /usr/share/omarchy/packaging/ubuntu
sudo cp -f "$REPO_ROOT/packaging/ubuntu/pkg-map.json" "$REPO_ROOT/packaging/ubuntu/pkg-map.tsv" "$REPO_ROOT/packaging/ubuntu/extras.tsv" "$REPO_ROOT/packaging/ubuntu/UPSTREAM" /usr/share/omarchy/packaging/ubuntu/
sudo cp -f "$REPO_ROOT/VERSION" /usr/share/omarchy/VERSION
sudo chmod -R a+rX /usr/share/omarchy
sudo chmod a+rx /usr/share/omarchy/bin/*
if [[ -f /usr/share/omarchy/default/fonts/omarchy/omarchy.ttf ]]; then
  sudo install -Dm644 /usr/share/omarchy/default/fonts/omarchy/omarchy.ttf /usr/share/fonts/omarchy/omarchy.ttf
fi
if [[ -f /usr/share/omarchy/default/fontconfig/conf.avail/50-omarchy.conf ]]; then
  sudo install -Dm644 /usr/share/omarchy/default/fontconfig/conf.avail/50-omarchy.conf /usr/share/fontconfig/conf.avail/50-omarchy.conf
  sudo mkdir -p /etc/fonts/conf.d
  sudo ln -sf /usr/share/fontconfig/conf.avail/50-omarchy.conf /etc/fonts/conf.d/50-omarchy.conf
fi
if [[ -f /usr/share/omarchy/icon.png ]]; then
  sudo install -Dm644 /usr/share/omarchy/icon.png /usr/share/pixmaps/omarchy.png
  sudo install -Dm644 /usr/share/omarchy/icon.png /usr/share/icons/hicolor/256x256/apps/omarchy.png
fi
sudo fc-cache -f >/dev/null 2>&1 || true

echo "==> [4/6] Installing CLI shims and Wayland session entry..."
sudo ln -sf /usr/bin/batcat /usr/local/bin/bat
sudo ln -sf /usr/bin/fdfind /usr/local/bin/fd
sudo ln -sf /usr/share/omarchy/bin/omarchy /usr/local/bin/omarchy
# Community plugins install their dependencies with pacman; translate those to apt.
if [[ -e /usr/bin/pacman ]] || { [[ -e /usr/local/bin/pacman ]] && ! grep -q "Omarchy Ubuntu: pacman-to-apt" /usr/local/bin/pacman; }; then
  echo "  Another pacman is installed; leaving it alone. Plugins that install packages may not work."
else
  sudo install -Dm755 "$REPO_ROOT/install/ubuntu/compat/pacman" /usr/local/bin/pacman
fi
sudo install -Dm755 "$REPO_ROOT/install/ubuntu/omarchy-session" /usr/local/bin/omarchy-session
sudo install -Dm644 "$REPO_ROOT/install/ubuntu/omarchy.desktop" /usr/share/wayland-sessions/omarchy.desktop

# Without this the shell refuses to lock the screen.
OMARCHY_PATH=/usr/share/omarchy PATH="/usr/share/omarchy/bin:$PATH" OMARCHY_INSTALL_USER="$TARGET_USER" /usr/share/omarchy/bin/omarchy-apply-lock

echo "==> [5/6] Seeding user config for $TARGET_USER (preserving any existing GNOME/Noctalia setup)..."
sudo -u "$TARGET_USER" bash -c "
  set -e
  export HOME=\"$TARGET_HOME\"
  export OMARCHY_PATH=/usr/share/omarchy
  export PATH=\"/usr/share/omarchy/bin:/usr/local/bin:\$PATH\"

  if (( $FRESH_INSTALL )); then
    mkdir -p \"\$HOME/.local/state/omarchy/migrations\"
    for migration in /usr/share/omarchy/migrations-ubuntu/*.sh; do
      [[ ! -f \$migration ]] || touch \"\$HOME/.local/state/omarchy/migrations/\${migration##*/}\"
    done
  fi

  mkdir -p \"\$HOME/.config/omarchy\" \"\$HOME/.config/qtengine\"

  # Never clobber an existing non-Omarchy Hyprland config (e.g. Noctalia using hyprland.conf)
  if [[ -f \"\$HOME/.config/hypr/hyprland.conf\" && ! -f \"\$HOME/.config/hypr/hyprland.lua\" ]]; then
    mkdir -p \"\$HOME/.config/omarchy-hypr\" \"\$HOME/.config/hypr\"
    cp -a --update=none /usr/share/omarchy/config/hypr/hyprland.lua \"\$HOME/.config/omarchy-hypr/hyprland.lua\"
    for f in /usr/share/omarchy/config/hypr/*.lua; do
      base=\"\$(basename \"\$f\")\"
      [[ \"\$base\" == \"hyprland.lua\" ]] && continue
      cp -a --update=none \"\$f\" \"\$HOME/.config/hypr/\$base\"
    done
  else
    mkdir -p \"\$HOME/.config/hypr\"
    cp -a --update=none /usr/share/omarchy/config/hypr/. \"\$HOME/.config/hypr/\"
  fi

  # Seed other Omarchy default app configs only if missing
  for cfg in foot ghostty btop fastfetch omarchy qtengine; do
    if [[ -d \"/usr/share/omarchy/config/\$cfg\" ]]; then
      mkdir -p \"\$HOME/.config/\$cfg\"
      cp -a --update=none \"/usr/share/omarchy/config/\$cfg/.\" \"\$HOME/.config/\$cfg/\"
    fi
  done

  if (( ! $FRESH_INSTALL )); then /usr/share/omarchy/bin/omarchy-migrate; fi

  # Apply initial Omarchy theme
  if [[ ! -e \"\$HOME/.local/state/omarchy/current/theme\" ]]; then
    /usr/share/omarchy/bin/omarchy-theme-set tokyo-night || true
  fi
"

echo "==> [6/6] Verifying installation & remote SSH safety..."
hyprland --version | head -n 2
quickshell --version || true
for app in folio hype monologue disktree omawrite omaview omacalc omasnap owed ttfx omarchy-local-ai; do
  command -v "$app" >/dev/null && echo "  OK: $app -> $(command -v "$app")" || echo "  MISSING: $app"
done
if systemctl is-active --quiet ssh 2>/dev/null || systemctl is-active --quiet sshd 2>/dev/null; then
  echo "  OK: SSH daemon active and untouched"
fi

echo ""
echo "Omarchy for Ubuntu $OMARCHY_VERSION (Omarchy $(<"$REPO_ROOT/packaging/ubuntu/UPSTREAM")) installed cleanly!"
echo "Select Omarchy at your login screen (GDM/SDDM) or run /usr/local/bin/omarchy-session."

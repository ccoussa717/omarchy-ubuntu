# Omarchy for Ubuntu 26.04 LTS (Quattro v4.6.1 Port)

A true 1:1 open-source port of [Omarchy Quattro](https://github.com/omacom/omarchy) (`v4.6.1`) to **Ubuntu 26.04 LTS** — running upstream Omarchy `shell/shell.qml` (Quickshell), `default/hypr/*.lua` (Hyprland `0.57.2` with Lua), the 3D Theme Carousel (all 24 themes with stills, intros, and live loops), top menu bar, dock, AI-native tools, and native Omarchy companion apps directly on Ubuntu.

## Highlights
- **True Quattro Experience**:
  - **Hyprland `0.57.2`** (Lua config + all Omarchy patches) + **Aquamarine `0.16.0`** (all Omarchy patches) + **`omarchy-hyprland-titlebars` `0.7.4`**
  - **Quickshell `0.3.2.r7.g2b4501a`** (with Omarchy patches adapted cleanly for Ubuntu 26.04 Qt 6.10.2)
  - **Theme Carousel + Live Wallpapers**: `owe` (`0.2.21`) + `qtengine` (`0.2.4`) + `ttf-jetbrains-mono-nerd-basic` (`3.5.1`) + `omarchy-themes-backgrounds`, `omarchy-themes-intros`, `omarchy-themes-loops`
  - **Native Companion Apps**: `hype` (slide decks), `monologue` (webcam/audio recording), `disktree` (visual disk treemap), `omawrite`, `omaview`, `omacalc`, `omasnap`, `omarchy-local-ai`, `omarchy-screensaver`, `ttfx`
- **Ubuntu-Native Package Abstraction**:
  - `omarchy-pkg-*` and Quickshell `MenuModel.js` work natively with `apt` / `dpkg-query` + `packaging/ubuntu/pkg-map.json` while keeping upstream diffs minimal so `omacom/omarchy` updates merge cleanly.
- **Safe Side-by-Side & Remote-Friendly by Design**:
  - **Never enables LUKS full-disk encryption** by default.
  - **Never modifies GRUB, systemd-boot, EFI, or initramfs**.
  - **Never disables or disrupts `sshd` or `tailscaled`** — headless and remote workstations boot unattended and stay reachable over SSH even when logged out.
  - Installs as a standalone Wayland login session (`/usr/share/wayland-sessions/omarchy.desktop`) without clobbering existing GNOME or other Hyprland desktop configs.

## Quick Install on Ubuntu 26.04 LTS (amd64)
```bash
git clone https://github.com/ccoussa717/omarchy-ubuntu.git
cd omarchy-ubuntu
./install/ubuntu/install.sh
```
If `packaging/ubuntu/out/` does not contain local `.deb` files, the installer automatically downloads the prebuilt `v4.6.1-ubuntu` package bundle from GitHub Releases.

Then select **Omarchy** at your display manager (GDM/SDDM), or launch `/usr/local/bin/omarchy-session`.

## Building All 31 `.deb` Packages From Source (Reproducible Docker Pipeline)
```bash
./packaging/ubuntu/scripts/build-all.sh
```
All `.deb` packages are written to `packaging/ubuntu/out/`.

## Uninstalling
```bash
./install/ubuntu/uninstall.sh                  # removes session, fonts & /usr/share/omarchy
./install/ubuntu/uninstall.sh --purge-packages # also removes Omarchy .deb packages
```

## Upstream Credit & License
Based on [omacom/omarchy](https://github.com/omacom/omarchy) (`v4.6.1`). Licensed under the MIT License (see `LICENSE`).

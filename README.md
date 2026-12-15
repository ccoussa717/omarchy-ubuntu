# Omarchy for Ubuntu 26.04 LTS

> **A true 1:1 open-source port of [Omarchy Quattro](https://github.com/omacom/omarchy) (`v4.6.1`) to Ubuntu 26.04 LTS — not a theme skin or partial clone.**

This repository brings the real **Omarchy Quattro** desktop stack — **Hyprland `0.57.2` (Lua)**, **Aquamarine `0.16.0`**, **Quickshell `0.3.2`**, the **3D Theme Carousel** (all 24 themes with stills, intros, and live loops), top menu bar, dock, AI-native workflows, the full `omarchy` CLI (ported to `apt`/`dpkg`), and Omarchy's native companion apps (`folio`, `hype`, `monologue`, `disktree`, `omawrite`, `omaview`, `omacalc`, `omasnap`, and more) — directly to **Ubuntu 26.04 LTS** as **32 prebuilt `.deb` packages**.

---

## Screenshots (Ubuntu 26.04 LTS)

| Desktop, Top Bar & Dock | Native Omarchy Menu |
| :---: | :---: |
| ![Omarchy Quattro Desktop on Ubuntu 26.04](docs/ubuntu/screenshots/desktop.png) | ![Omarchy Menu on Ubuntu 26.04](docs/ubuntu/screenshots/menu.png) |

| 3D Theme Carousel (24 Themes + Live Loops) | `disktree`, `Hype` & `Monologue` Live |
| :---: | :---: |
| ![Omarchy 3D Theme Carousel](docs/ubuntu/screenshots/theme-carousel.png) | ![disktree, Hype, and Monologue on Ubuntu 26.04](docs/ubuntu/screenshots/apps.png) |

---

## Quick Install (Ubuntu 26.04 LTS, `amd64`)

### Option 1 — One-Line `curl` Installer (Fastest)
Clones this repository to `~/.local/share/omarchy-ubuntu`, automatically downloads the 32 prebuilt `.deb` packages from [GitHub Releases](https://github.com/ccoussa717/omarchy-ubuntu/releases/tag/v4.6.1-ubuntu), installs everything cleanly, and registers **Omarchy** as a Wayland login session:

```bash
curl -fsSL https://raw.githubusercontent.com/ccoussa717/omarchy-ubuntu/ubuntu/install/ubuntu/boot.sh | bash
```

> Prefer inspecting the script first? View [`install/ubuntu/boot.sh`](install/ubuntu/boot.sh) and [`install/ubuntu/install.sh`](install/ubuntu/install.sh).

### Option 2 — Clone & Run the Installer Yourself
```bash
git clone --depth=1 --branch ubuntu https://github.com/ccoussa717/omarchy-ubuntu.git
cd omarchy-ubuntu
./install/ubuntu/install.sh
```
If `packaging/ubuntu/out/` does not already contain `.deb` files, `./install/ubuntu/install.sh` automatically downloads `omarchy-ubuntu-debs-v4.6.1-ubuntu-amd64.tar.gz` from the [v4.6.1-ubuntu Release](https://github.com/ccoussa717/omarchy-ubuntu/releases/tag/v4.6.1-ubuntu), verifies its SHA256 digest before extracting, and stages all 32 `.deb` packages into `packaging/ubuntu/out/`.

### Option 3 — Download & Verify the Prebuilt `.deb` Bundle Manually
Want to inspect, verify, or mirror the 32 `.deb` packages before installing? Download them from the [v4.6.1-ubuntu Release](https://github.com/ccoussa717/omarchy-ubuntu/releases/tag/v4.6.1-ubuntu):

```bash
git clone --depth=1 --branch ubuntu https://github.com/ccoussa717/omarchy-ubuntu.git
cd omarchy-ubuntu

curl -fLO https://github.com/ccoussa717/omarchy-ubuntu/releases/download/v4.6.1-ubuntu/omarchy-ubuntu-debs-v4.6.1-ubuntu-amd64.tar.gz
curl -fLO https://github.com/ccoussa717/omarchy-ubuntu/releases/download/v4.6.1-ubuntu/SHA256SUMS.txt
grep -F "omarchy-ubuntu-debs-v4.6.1-ubuntu-amd64.tar.gz" SHA256SUMS.txt | sha256sum -c -

mkdir -p packaging/ubuntu/out
tar -xzf omarchy-ubuntu-debs-v4.6.1-ubuntu-amd64.tar.gz -C packaging/ubuntu/out
(cd packaging/ubuntu/out && grep "\.deb$" ../../../SHA256SUMS.txt | sha256sum -c -)

./install/ubuntu/install.sh
```

### Option 4 — Build All 32 `.deb` Packages From Source (Reproducible Docker Pipeline)
Every package can be compiled from scratch inside an Ubuntu 26.04 Docker container:

```bash
git clone --branch ubuntu https://github.com/ccoussa717/omarchy-ubuntu.git
cd omarchy-ubuntu
./packaging/ubuntu/scripts/build-all.sh
./install/ubuntu/install.sh
```
Or pass `OMARCHY_UBUNTU_BUILD_FROM_SOURCE=1` to the one-line bootstrapper.

---

## Logging Into Omarchy

After installation finishes:
1. Log out of your current desktop session.
2. On the login screen (GDM / SDDM), click the session selector (gear icon) and choose **Omarchy**.
3. Log in — you'll land directly in **Omarchy Quattro** (`Tokyo Night` default theme).

---

## Safety & Side-by-Side Guarantees

Unlike a full-disk distro install, **Omarchy for Ubuntu** is designed to be safe on workstations, dual-boot machines, and remote/headless hosts:

- **Never enables LUKS full-disk encryption** by default.
- **Never modifies GRUB, `systemd-boot`, EFI, or `initramfs`** (all Arch boot/LUKS/secure-boot commands are guarded as safe no-ops on Ubuntu).
- **Never disables or disrupts `sshd` or `tailscaled`** — remote servers and workstations boot unattended and remain reachable over SSH even when logged out.
- **Installs cleanly side-by-side** as a standalone Wayland session (`/usr/share/wayland-sessions/omarchy.desktop`) without overwriting your existing GNOME session or an existing `~/.config/hypr/hyprland.conf` (if `hyprland.conf` is detected, Omarchy isolates its entry config to `~/.config/omarchy-hypr/hyprland.lua`).

---

## What's Included (32 Prebuilt `.deb` Packages)

### Core Quattro Wayland & Shell Stack (15 `.deb`s)
| Package | Version | Notes |
| :--- | :--- | :--- |
| `hyprland` | `0.57.2` | Built with Lua config engine + all upstream Omarchy patches |
| `aquamarine` | `0.16.0` | Rendering backend with all Omarchy DRM/GBM/splash patches |
| `quickshell` | `0.3.2.r7.g2b4501a` | Powers Omarchy's top bar, dock, menu, OSD, notifications & 3D Theme Carousel (Qt 6.10.2) |
| `omarchy-hyprland-titlebars` | `0.7.4` | Native Omarchy Hyprland titlebar plugin |
| `xdg-desktop-portal-hyprland` | `1.5.0` | Screenshare & portal backend matched to Hyprland `0.57.2` |
| `hyprtoolkit`, `hyprpicker`, `hyprsunset`, `hyprutils`, `hyprgraphics`, `hyprlang`, `hyprcursor`, `hyprwire`, `hyprland-protocols`, `hyprwayland-scanner` | Quattro `v4.6.1` | Full matched Hyprland ecosystem libraries & tools |

### Native Companion Apps, Fonts & Themes (17 `.deb`s)
| Package | Version | Purpose |
| :--- | :--- | :--- |
| **`folio`** | `0.8.7` | Omarchy native Qt6 file manager & FileChooser portal (`Super + Shift + F`) |
| **`hype`** | `0.7.1` | Markdown-native slide deck builder & presenter (`hype open`) |
| **`monologue`** | `0.4.1` | Native webcam & audio recorder |
| **`disktree`** | `0.11.0` | Fast visual disk-usage treemap utility |
| **`omawrite`**, **`omaview`**, **`omacalc`**, **`omasnap`** | Quattro `v4.6.1` | Omarchy writer, image viewer, calculator & screenshot suite |
| **`owe`** (`0.2.21`), **`qtengine`** (`0.2.4`), **`ttfx`** (`0.5.1`) | Quattro `v4.6.1` | Wallpaper engine, Qt theming engine & terminal text effects |
| **`omarchy-local-ai`** (`0.25.0`), **`omarchy-screensaver`** (`1.3.1`) | Quattro `v4.6.1` | Local AI integration & screensaver |
| **`ttf-jetbrains-mono-nerd-basic`** | `3.5.1` | JetBrainsMono Nerd Font glyphs + `omarchy.ttf` + `50-omarchy.conf` |
| **`omarchy-themes-backgrounds`**, **`omarchy-themes-intros`**, **`omarchy-themes-loops`** | `2026.12` | Complete 24-theme media library (stills, intro videos & live wallpaper loops) |

### Ubuntu-Native Package Abstraction
- `bin/omarchy-pkg-*` and Quickshell's `MenuModel.js` natively use **`apt` / `dpkg-query`** with a 174-entry Arch → Ubuntu mapping table ([`packaging/ubuntu/pkg-map.json`](packaging/ubuntu/pkg-map.json)).
- Only **39 lines** of upstream `omacom/omarchy` files are modified so future upstream Omarchy releases stay cleanly mergeable.

---

## Essential Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `Super + Space` (or click top-left Omarchy logo) | Open Omarchy Menu |
| `Super + Ctrl + T` (or `Super + Shift + Ctrl + Space`) | Open **3D Theme Carousel** (`omarchy-theme-switcher`) |
| `Super + Ctrl + W` (or `Super + Ctrl + Space`) | Open **Wallpaper / Background Carousel** |
| `Super + K` | Searchable Keybindings Cheat Sheet |
| `Super + Return` | Open Terminal |
| `Super + Esc` | System / Power Menu |

---

## Uninstalling

Remove the Omarchy Wayland session, fonts, and `/usr/share/omarchy` (leaves GNOME, other Hyprland configs, and SSH untouched):
```bash
./install/ubuntu/uninstall.sh
```

To also uninstall all 32 Omarchy `.deb` packages:
```bash
./install/ubuntu/uninstall.sh --purge-packages
```

---

## Upstream Omarchy Manual & Credits

This project is an independent Ubuntu port of [**Omarchy**](https://omarchy.org) by DHH and the [omacom/omarchy](https://github.com/omacom/omarchy) contributors (pinned to `v4.6.1`).

The full upstream Omarchy Manual is included in [`manual/`](manual/):
- [Welcome to Omarchy!](manual/01-welcome-to-omarchy.md)
- [Getting Started](manual/02-getting-started.md) · [Navigation](manual/04-navigation.md) · [The Top Bar](manual/05-the-top-bar.md) · [Themes](manual/06-themes.md) · [Hotkeys](manual/07-hotkeys.md)
- [Omarchy CLI](manual/14-omarchy-cli.md) · [AI](manual/17-ai.md) · [Shell Plugins](manual/32-shell-plugins.md) · [Making Your Own Theme](manual/43-making-your-own-theme.md)

## License

Released under the [MIT License](LICENSE).

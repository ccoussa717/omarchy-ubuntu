# Changelog

Omarchy for Ubuntu has its own version numbers. Each entry names the
[Omarchy release](https://github.com/omacom/omarchy/releases) it is built on.

## 0.1.3 (2026-12-22)

Based on Omarchy 4.6.1. There is no 0.1.2.

**On 0.1.0, or does Update > Omarchy stop at `Unable to locate package dua-cli`?**
Run the one-line installer from the README once. 0.1.0 cannot update itself.
Do the same if you are on 0.1.1 and have installed Arch's `pacman`.

### Fixed

- Update > Omarchy no longer fails when Arch's own `pacman` is installed, for
  example to build a package by hand. The port took such a machine for Arch, tried
  Arch's update, and never offered a new release.
- **The screen locks.** From the menu, when idle and before sleep, it did nothing.
  It opens with your Ubuntu password.
- Log Out in the menu works, and leaves nothing behind that affects other desktops.
- The first login no longer changes your Desktop, Templates and Public folders,
  bookmarks, default browser or keyring. It ran a setup meant for a new Arch
  machine, failed, and tried again at every login. This update puts the three
  folders back if they were changed.
- Terminals and `btop` follow the theme, with the older `foot` that Ubuntu has.
- Changing the theme no longer reports that it was not applied everywhere.

### Changed

- Updates download Omarchy's packages (about 390 MB) only when one of them changed.

## 0.1.1 (2026-12-22)

Based on Omarchy 4.6.1.

If you installed 0.1.0, run the one-line installer from the README once more.
From then on, `omarchy update` keeps you current.

### Added

- **`omarchy update` works.** It updates your Ubuntu packages, and installs new
  releases of Omarchy for Ubuntu. The update icon in the bar appears when there
  is one. It never reboots the machine by itself.
- **Plugins from [plugins.omarchy.org](https://plugins.omarchy.org) work.**
  - Plugins that use names Ubuntu's older Qt reserves, such as `final`, are
    adapted as they are installed. Updating them works as usual.
  - Plugins that install what they need with `pacman` get the matching Ubuntu
    packages through `apt`.
  - All the Qt Quick modules plugins expect are installed, including Qt Quick 3D.
  - Tested with all 17 [plugins by 28allday](https://plugins.omarchy.org/?author=28allday).
- `omarchy pkg add` can install `gliff`, `hey-cli` and `plex-media-server`,
  which Ubuntu does not package. Downloads are checked against pinned checksums.
- This changelog, and version numbers for the port itself. `omarchy version`
  shows both.

### Changed

- Theme backgrounds updated to 2026.12.21.

### Fixed

- `omarchy update` no longer tries to run Omarchy's 432 migrations for Arch
  Linux, which edit system files that differ on Ubuntu.
- Reinstalling over an older version now downloads that release's packages
  instead of reusing the old ones.
- Installing on an Ubuntu with pending updates no longer replaces the system
  message bus halfway through, which could stall the install for minutes.

## 0.1.0 (2026-12-13)

Based on Omarchy 4.6.1. First public release, published as `v4.6.1-ubuntu`.

- Omarchy Quattro on Ubuntu 26.04 LTS as 32 prebuilt `.deb` packages.
- Installs beside GNOME and other desktops, and leaves the bootloader, disk
  encryption, SSH and Tailscale alone.

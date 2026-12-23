# Changelog

Omarchy for Ubuntu has its own version numbers. Each entry names the
[Omarchy release](https://github.com/omacom/omarchy/releases) it is built on.

## 0.2.0 (unreleased)

Based on Omarchy 4.6.2.

Omarchy 4.6.2 is a patch release, mostly fixes. Its
[release notes](https://github.com/omacom/omarchy/releases/tag/v4.6.2) list them
all; much of it is for Arch's kernel, boot and specific laptops, and does not
apply here. These are the parts you may notice on Ubuntu:

### Changed

- The bar checks for updates once, not once per monitor. A check that fails, for
  example offline, no longer counts as being up to date.
- The audio panel names the port in use, such as headphones or line out. This
  needs `pulseaudio-utils`, which is now installed.
- Wi-Fi sign-in pages open in their own browser window, also when more than one
  network is connected. Tailscale DNS pauses until you are signed in.
- The menu and the app grid in the dock no longer open over each other, and
  closing all windows also closes open panels.
- Touch and pen scroll the app launcher.

### Fixed

- Your theme stays. Every login and every update put Tokyo Night back.
- Installing Ubuntu updates no longer freezes the screen for users in the `video`
  group, when the update restarts `seatd`. This takes effect at your next login. If
  it happens while you update to this version, let the update finish and restart.
- The power key no longer opens the system menu behind the lock screen.
- Minimizing a window leaves the pointer where it is.
- Notification buttons stay in place while you reach for them.
- The theme picker in the terminal applies the theme you pick, and removing the
  theme in use switches to another one first.
- Restarting the shell works over SSH and when the shell has frozen.
- A terminal or editor that fails to install no longer becomes the default.
- Commands explain what is wrong with their arguments, and `--help` works on more
  of them.
- Coding agents that need a newer processor say so, instead of crashing.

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

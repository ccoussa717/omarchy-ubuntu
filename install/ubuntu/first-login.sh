#!/usr/bin/env bash
# Run by omarchy-provision-first-run at every login to Omarchy on this port.
#
# Omarchy's own first run sets up a home folder that only Omarchy uses: it removes
# ~/Desktop, rewrites the XDG folders and bookmarks, replaces the default browser and
# keyring, relinks every coding agent's instructions and hides GTK window buttons.
# Here the home folder belongs to another desktop too, so none of that happens.
set -uo pipefail

# Lock the screen before the machine sleeps. Omarchy ships this as a systemd unit that
# every graphical session would start; omarchy-session stops this one at logout.
systemctl --user stop omarchy-sleep-lock.service 2>/dev/null
systemctl --user reset-failed omarchy-sleep-lock.service 2>/dev/null
environment=()
for name in PATH OMARCHY_PATH WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE LANG; do
  [[ -z ${!name:-} ]] || environment+=("--setenv=$name=${!name}")
done
systemd-run --user --quiet --collect --unit=omarchy-sleep-lock \
  --description="Lock Omarchy before suspend" --property=Restart=always --property=RestartSec=2 \
  "${environment[@]}" "$OMARCHY_PATH/bin/omarchy-system-sleep-monitor"

if [[ ${1:-} != "--force" ]] && omarchy-done check first-run-user; then
  exit 0
fi
# btop's config names this theme.
mkdir -p ~/.config/btop/themes
[[ -e ~/.config/btop/themes/current.theme ]] || ln -sfn ~/.local/state/omarchy/current/theme/btop.theme ~/.config/btop/themes/current.theme

omarchy-notification-wait
bash "$OMARCHY_PATH/install/user/first-run/welcome.sh" && omarchy-done mark first-run-user

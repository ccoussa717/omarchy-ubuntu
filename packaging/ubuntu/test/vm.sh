#!/usr/bin/env bash
# Test the committed version in throwaway VMs, before anything is published.
#
#   vm.sh fresh      One-line install on a clean Ubuntu, then the checks
#   vm.sh upgrade    The same over an existing install of the previous version
#                    (OU_PREVIOUS_IMAGE), then `omarchy update` to a mock release
#
# On a machine that has to stay cool or responsive, cap it:
#   systemd-run --user -p CPUQuota=85% -p WorkingDirectory=$PWD packaging/ubuntu/test/vm.sh fresh
#
# Needs release.sh bundle to have run, and OU_VM_SEED: a directory holding the
# Ubuntu cloud image, a cloud-init seed.iso and its id_ed25519 (user omarchy).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
SEED="${OU_VM_SEED:-$HOME/vms/omarchy-ubuntu-dev}"
WORK="${OU_VM_WORK:-$HOME/vms/omarchy-ubuntu-ci}"
mode="${1:?fresh or upgrade}"
case $mode in
  fresh) port=2241 base="$SEED/ubuntu-26.04-cloudimg-amd64.img" ;;
  upgrade) port=2242 base="${OU_PREVIOUS_IMAGE:-$WORK/base.qcow2}" ;;
  *) sed -n '2,14p' "$0"; exit 1 ;;
esac
run="$WORK/$mode"
server_port=$((port + 100))
url="http://10.0.2.2:$server_port/omarchy-ubuntu"
version="$(git -C "$ROOT" show HEAD:VERSION)"
upstream="$(git -C "$ROOT" show HEAD:packaging/ubuntu/UPSTREAM)"
upstream=${upstream#v}

say() { echo "[$mode $(date +%T)] $*"; }
vm() { ssh -i "$SEED/id_ed25519" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
  -o ConnectTimeout=20 -o ServerAliveInterval=15 -p "$port" omarchy@127.0.0.1 "$@"; }
omarchy() { vm "export OMARCHY_PATH=/usr/share/omarchy OMARCHY_RELEASE_REPO=$url XDG_RUNTIME_DIR=/run/user/\$(id -u) WAYLAND_DISPLAY=wayland-1 HYPRLAND_INSTANCE_SIGNATURE=\$(ls -t /run/user/\$(id -u)/hypr 2>/dev/null | head -1) PATH=/usr/share/omarchy/bin:/usr/local/bin:\$PATH; $*"; }
wait_for() { local tries=$1; shift; for _ in $(seq "$tries"); do "$@" &>/dev/null && return; sleep 1; done; say "FAIL: timed out: $*"; return 1; }
type_password() { for key in $(sed 's/./& /g' <<<"$1") ret; do echo "sendkey $key"; sleep 0.2; done | socat - UNIX-CONNECT:"$run/monitor" >/dev/null; sleep 5; }
cleanup() {
  [[ -z ${server:-} ]] || kill "$server" 2>/dev/null || true
  [[ ${KEEP:-0} == 1 || ! -f $run/vm.pid ]] || kill "$(<"$run/vm.pid")" 2>/dev/null || true
}
trap cleanup EXIT

mkdir -p "$run"
rm -rf "$run/repo.git" "$run/assets"
git clone -q --bare "$ROOT" "$run/repo.git"
git -C "$run/repo.git" tag -l 'v0.*' | xargs -r git -C "$run/repo.git" tag -d >/dev/null
release() { git -C "$run/repo.git" branch -qf ubuntu "$(git -C "$ROOT" rev-parse HEAD)"; git -C "$run/repo.git" tag "v$version" ubuntu; }
# An upgrade starts from what is public now.
if [[ $mode == upgrade ]]; then git -C "$run/repo.git" branch -qf ubuntu "$(git -C "$ROOT" rev-parse origin/ubuntu)"; else release; fi
mkdir "$run/assets"
ln -s "$ROOT"/packaging/ubuntu/dist/*.{gz,deb} "$run/assets/" 2>/dev/null || true
python3 "$ROOT/packaging/ubuntu/test/release-server.py" "$server_port" "$run/repo.git" "$run/assets" &
server=$!

rm -f "$run/disk.qcow2"
qemu-img create -q -f qcow2 -F qcow2 -b "$base" "$run/disk.qcow2" 60G
qemu-system-x86_64 -name "ou-$mode" -enable-kvm -cpu host -smp 8 -m 8192 -machine q35,accel=kvm \
  -drive file="$run/disk.qcow2",if=virtio,format=qcow2 -drive file="$SEED/seed.iso",if=virtio,media=cdrom,readonly=on \
  -netdev user,id=net0,hostfwd=tcp:127.0.0.1:"$port"-:22 -device virtio-net-pci,netdev=net0 \
  -device virtio-vga,xres=1920,yres=1080 -display none -monitor unix:"$run/monitor",server,nowait -serial file:"$run/console.log" -pidfile "$run/vm.pid" -daemonize
wait_for 300 vm true
vm 'cloud-init status --wait >/dev/null 2>&1; true'

if [[ $mode == upgrade ]]; then
  # What the previous one-line installer leaves: a shallow clone, and its .debs in out/.
  vm "set -e; cd ~/.local/share; mv omarchy-ubuntu/packaging/ubuntu/out old-debs; rm -rf omarchy-ubuntu
      git clone -q --depth 1 --branch ubuntu $url omarchy-ubuntu
      rm -rf omarchy-ubuntu/packaging/ubuntu/out; mv old-debs omarchy-ubuntu/packaging/ubuntu/out"
  release
  # A plugin added before the port adapted them.
  vm 'mkdir -p ~/.config/omarchy/plugins; git clone -q --depth 1 https://github.com/28allday/Motion-Wallpaper-Omarchy ~/.config/omarchy/plugins/nosignal.motion-wallpaper'
fi

# What another desktop shares with Omarchy in the home folder.
home="(cd; ls -d */; cat .config/user-dirs.dirs .config/gtk-3.0/bookmarks; ls -d .XCompose .claude .codex .agents; ls .local/share/keyrings
  xdg-mime query default x-scheme-handler/https; gsettings get org.gnome.desktop.wm.preferences button-layout) 2>/dev/null"
if [[ $mode == fresh ]]; then
  vm 'sudo apt-get update -qq; sudo apt-get install -y -qq xdg-user-dirs xdg-utils libglib2.0-bin gsettings-desktop-schemas >/dev/null 2>&1; xdg-user-dirs-update; mkdir -p ~/.local/share'
  omarchy "$home" >"$run/home-before" || true
  grep -q "^Desktop/" "$run/home-before" || { say "FAIL: no home folder to compare with"; exit 1; }
else
  # As the first login of 0.1.1 and older left it.
  vm 'rmdir ~/Desktop ~/Templates ~/Public 2>/dev/null; for d in DESKTOP TEMPLATES PUBLICSHARE; do xdg-user-dirs-update --set $d "$HOME"; done; ls ~/.local/state/omarchy/migrations >.migrations-before 2>/dev/null; true'
fi

say "installing $version with the one-line installer"
vm "curl -fsSL $url/raw/install/ubuntu/boot.sh | OMARCHY_UBUNTU_GIT_URL=$url OMARCHY_RELEASE_REPO=$url bash" >"$run/install.log" 2>&1 ||
  { say "FAIL: installer"; tail -15 "$run/install.log"; exit 1; }

say "logging in to the desktop"
vm 'sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
    printf "[Service]\nExecStart=\nExecStart=-/sbin/agetty --autologin omarchy --noclear %%I linux\n" | sudo tee /etc/systemd/system/getty@tty1.service.d/auto.conf >/dev/null
    printf ". ~/.profile\n[[ \$(tty) == /dev/tty1 ]] && exec /usr/local/bin/omarchy-session\n" >~/.bash_profile
    sudo systemctl daemon-reload; sudo systemctl restart getty@tty1'
wait_for 90 omarchy 'omarchy-plugin-list --json | jq -e length'

failed=0
expect() {
  local what=$1 want=$2 got; shift 2
  got=$(omarchy "$*" 2>&1) || true
  # shellcheck disable=SC2053
  if [[ $got == $want ]]; then say "ok: $what"; else say "FAIL: $what: wanted '$want', got '${got:0:400}'"; failed=1; fi
}
expect "version" "$upstream (Ubuntu port $version)" omarchy version
expect "packages match packages.tsv" "" "$(awk -F'\t' '!/^#/ { printf "[[ $(dpkg-query -W -f=\"\\${Version}\" %s) == \"%s-%s\" ]] || echo %s; ", $1, $2, $3, $1 }' "$ROOT/packaging/ubuntu/scripts/packages.tsv")"
expect "no Omarchy file fails to load" "" "quickshell log -p /usr/share/omarchy/shell --newest 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'file:///usr/share/omarchy.*(Expected token|Unexpected token|not installed|unavailable|not a type)'"
expect "no migrations left, none from Arch" "" "omarchy-migrate --pending; ls ~/.local/state/omarchy/migrations | grep -vxF -f <(ls /usr/share/omarchy/migrations-ubuntu; cat ~/.migrations-before 2>/dev/null)"
expect "up to date" "Omarchy is up to date" omarchy-update-available
expect "pacman translator" "jq *" pacman -Q jq
expect "first login finished" "ok active" "for _ in {1..30}; do omarchy-done check first-run-user && break; sleep 1; done; omarchy-done check first-run-user && echo ok \$(systemctl --user is-active omarchy-sleep-lock)"
if [[ $mode == fresh ]]; then
  expect "home folder left alone" "$(grep -v '^Downloads/$' "$run/home-before")" "$home | grep -v '^Downloads/\$'"
else
  expect "Desktop, Templates and Public are back" "Desktop Public Templates 3" "cd; echo \$(ls -d Desktop Public Templates) \$(grep -cE '^XDG_(DESKTOP|TEMPLATES|PUBLICSHARE)_DIR=.\\\$HOME/[DTP]' .config/user-dirs.dirs)"
fi
expect "terminals accept the theme" "" "foot --check-config 2>&1; ghostty +validate-config 2>&1; grep -q theme ~/.config/btop/themes/current.theme || echo btop"
vm "echo omarchy:omarchy | sudo chpasswd"
locked="omarchy-hyprland-session-locked && echo locked || echo unlocked"
omarchy omarchy-system-lock || true; sleep 3
expect "the screen locks" locked "$locked"
type_password wrong
expect "a wrong password does not unlock it" locked "$locked"
type_password omarchy
expect "the right password does" unlocked "$locked"
expect "sshd untouched" "active" systemctl is-active ssh
[[ $mode != fresh ]] || expect "system bus untouched" "" "dpkg-query -W -f '\${db:Status-Abbrev}' dbus-broker 2>/dev/null | grep ^ii"
[[ $mode != upgrade ]] || expect "existing plugin adapted" "" "cd ~/.config/omarchy/plugins/nosignal.motion-wallpaper; grep -q 'u0066inal' Panel.qml || echo not adapted; git status --porcelain"

theme="cat ~/.local/state/omarchy/current/theme.name"
omarchy "omarchy-theme-set gruvbox" >/dev/null 2>&1 || true
expect "the theme changes" gruvbox "$theme"

if [[ $mode == upgrade ]]; then
  next="${version%.*}.$(( ${version##*.} + 1 ))"
  say "publishing a mock $next and running omarchy update"
  mock="$run/mock"; rm -rf "$mock"
  git clone -q --branch ubuntu "$run/repo.git" "$mock"
  asset="omarchy-ubuntu-debs-v$version-amd64.tar.gz" next_asset="omarchy-ubuntu-debs-v$next-amd64.tar.gz"
  echo "$next" >"$mock/VERSION"
  sed -i "s/$asset/$next_asset/" "$mock/packaging/ubuntu/release.sha256"
  ln -s "$ROOT/packaging/ubuntu/dist/$asset" "$run/assets/$next_asset"
  git -C "$mock" -c user.name=t -c user.email=t@example.com commit -qam "Mock $next"
  git -C "$mock" tag "v$next"
  git -C "$mock" push -q origin ubuntu "v$next"
  expect "update offered" "omarchy-ubuntu $version -> $next" omarchy-update-available
  omarchy 'omarchy update -y' >"$run/update.log" 2>&1 ||
    { say "FAIL: omarchy update"; tail -15 "$run/update.log"; failed=1; }
  expect "updated" "$upstream (Ubuntu port $next)" omarchy version
  expect "up to date after updating" "Omarchy is up to date" omarchy-update-available
  expect "the theme survives an update" gruvbox "$theme"
  expect "old releases cleaned up" "v$next" "ls ~/.cache/omarchy-ubuntu"
  if grep -q "Downloading prebuilt" "$run/update.log"; then say "FAIL: downloaded packages that were already installed"; failed=1; else say "ok: unchanged packages not downloaded again"; fi

  # Someone who builds Arch packages by hand has the real one. It must not turn this into Arch.
  say "with Arch's own pacman installed"
  vm 'sudo rm -f /usr/local/bin/pacman; sudo apt-get install -y -qq pacman-package-manager >/dev/null 2>&1'
  expect "pacman is the real one" /usr/bin/pacman command -v pacman
  expect "version" "$upstream (Ubuntu port $next)" omarchy version
  expect "up to date" "Omarchy is up to date" omarchy-update-available
  omarchy 'omarchy update -y' >"$run/update-pacman.log" 2>&1 || { say "FAIL: omarchy update with pacman"; tail -15 "$run/update-pacman.log"; failed=1; }
  if grep -qiE "keyring|dua|paccache" "$run/update-pacman.log"; then say "FAIL: took Arch's update path"; failed=1; else say "ok: updates as Ubuntu"; fi
fi

if [[ -n ${PLUGIN_URLS:-} ]]; then
  say "plugins"
  vm 'sudo apt-get install -y -qq qt6-declarative-dev-tools >/dev/null 2>&1'
  vm 'rm -rf ~/.config/omarchy/plugins/nosignal.motion-wallpaper; cat >plugins.sh' <"$ROOT/packaging/ubuntu/test/plugins.sh"
  vm 'bash plugins.sh' <"$PLUGIN_URLS" 2>&1 | sed "s/^/[$mode] /" || failed=1
fi
# This VM logs in again by itself, so look for the session that ended.
# Ubuntu restarts seatd after library updates.
vm 'sudo systemctl restart seatd'; sleep 2
expect "the screen survives a seatd restart" ok "timeout 10 grim /tmp/screen.png && echo ok"
session=$(vm 'pgrep -o -x Hyprland')
omarchy omarchy-system logout || true
if [[ -n $session ]] && wait_for 20 vm "! kill -0 $session"; then say "ok: Log Out ends the session"; else say "FAIL: Log Out does nothing"; failed=1; fi
# The console logs in again by itself.
wait_for 90 omarchy "omarchy-plugin-list --json | jq -e length"
expect "the theme survives a new login" gruvbox "$theme"
(( failed )) && say "FAILED" || say "PASSED"
exit $failed

#!/usr/bin/env bash
# Install community plugins into a running Omarchy session and report which load.
# Run inside a disposable VM: plugins are third-party code.
#   plugins.sh < urls.txt        (one git URL per line)
# Prints one line per plugin: PASS|FAIL <id> <detail>. Exits 1 if any failed.
set -uo pipefail

export OMARCHY_PATH=${OMARCHY_PATH:-/usr/share/omarchy}
export PATH="$OMARCHY_PATH/bin:/usr/local/bin:$PATH" XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$UID}
export HYPRLAND_INSTANCE_SIGNATURE=${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -t "$XDG_RUNTIME_DIR/hypr" | head -1)}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-1}
PLUGINS="$HOME/.config/omarchy/plugins"
OUT=${OUT:-/tmp/plugin-test}
QT=/usr/lib/qt6 QML=/usr/lib/x86_64-linux-gnu/qt6/qml
[[ -x $QT/libexec/qmlcachegen ]] || { echo "Install qt6-declarative-dev-tools first" >&2; exit 2; }
rm -rf "$OUT"; mkdir -p "$OUT"

mapfile -t urls
add() {
  local name; name=$(basename "$1" .git)
  timeout 180 omarchy-plugin-add "$1" --yes >"$OUT/$name.add" 2>&1
  echo "$?" >"$OUT/$name.code"
}
export -f add; export OUT
printf '%s\0' "${urls[@]}" | xargs -0 -P 6 -I{} bash -c 'add "$1"' _ {}

# One shell restart with every plugin on, so load errors are all in one log.
omarchy-shell shell rescanPlugins >/dev/null 2>&1
declare -A id_of
for url in "${urls[@]}"; do
  name=$(basename "$url" .git)
  for dir in "$PLUGINS"/*/; do
    remote=$(git -C "$dir" remote get-url origin 2>/dev/null)
    [[ ${remote%.git} == "${url%.git}" ]] && id_of[$name]=$(basename "$dir")
  done
  [[ -z ${id_of[$name]:-} ]] || omarchy-plugin-enable "${id_of[$name]}" >"$OUT/$name.enable" 2>&1
done
omarchy-toggle-idle >/dev/null 2>&1   # no screensaver over the screenshots
omarchy-restart-shell >/dev/null 2>&1
sleep 6
# Open each panel once: QML behind a panel only loads when it is shown.
for id in "${id_of[@]}"; do
  if jq -e '.entryPoints.panel // .entryPoints.overlay // empty' "$PLUGINS/$id/manifest.json" >/dev/null; then
    timeout 5 omarchy-shell shell toggle "$id" >/dev/null 2>&1; sleep 0.7
    timeout 5 grim -s 0.5 "$OUT/$id.png" 2>/dev/null
    timeout 5 omarchy-shell shell toggle "$id" >/dev/null 2>&1; sleep 0.2
  fi
done
quickshell log -p "$OMARCHY_PATH/shell" --newest 2>&1 | sed 's/\x1b\[[0-9;]*m//g' >"$OUT/shell.log" || true
listed=$(omarchy-plugin-list --json 2>/dev/null)

failed=0
for url in "${urls[@]}"; do
  name=$(basename "$url" .git) id=${id_of[$name]:-}
  if [[ $(<"$OUT/$name.code") != 0 || -z $id ]]; then
    echo "FAIL $name not installed: $(tail -1 "$OUT/$name.add")"; failed=1; continue
  fi
  dir="$PLUGINS/$id"
  # What the shell reported while running it.
  errors=$(grep -F "file://$dir/" "$OUT/shell.log" | grep -E "^ *(WARN|ERROR)" | sort -u)
  # Files that only load later, or in another process, still have to parse and
  # find their modules. Tests are the author's own business.
  while IFS= read -r -d '' qml; do
    parse=$("$QT/libexec/qmlcachegen" --only-bytecode -o "$OUT/parse.c" "$qml" 2>&1) || errors+=$'\n'"parse: ${parse//$dir\//}"
    while read -r module; do
      [[ $module == Quickshell* || -d $QML/${module//./\/} ]] || errors+=$'\n'"missing module $module"
    done < <(sed -nE 's/^\s*import\s+(Q[A-Za-z0-9.]+).*/\1/p' "$qml")
  done < <(find "$dir" -name '*.qml' -not -path '*/test*' -not -path '*/.git/*' -print0)
  errors=$(sed '/^$/d' <<<"$errors" | sort -u)
  if [[ $(jq -r --arg id "$id" '.[] | select(.id == $id) | .enabled' <<<"$listed") != true ]]; then
    echo "FAIL $id not enabled: $(tail -1 "$OUT/$name.enable")"; failed=1
  elif [[ -n $errors ]]; then
    echo "FAIL $id $(head -2 <<<"$errors" | tr '\n' ' ' | cut -c1-260)"; failed=1
  else
    echo "PASS $id"
  fi
done
exit $failed

#!/bin/bash

# The Ubuntu port's own commands: the pacman translator, the QML filter, the
# updater's version check, and that upstream's Arch-only paths stay unreachable.

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
stub="$test_tmp/bin"
mkdir -p "$stub"
export OMARCHY_PATH="$ROOT"
PACMAN="$ROOT/install/ubuntu/compat/pacman"

cat >"$stub/dpkg-query" <<'SH'
#!/bin/bash
pkg=${!#}
declare -A installed=([jq]=1.8.1-4ubuntu2 [libqt6multimedia6]=6.10.2-3 [qml6-module-qtmultimedia]=6.10.2-3 [git]=1:2.53.0-1ubuntu1)
[[ -n ${installed[$pkg]:-} ]] || exit 1
case "$*" in
  *Version*) printf 'installed\t%s\n' "${installed[$pkg]}" ;;
  *) printf 'installed' ;;
esac
SH
cat >"$stub/apt-cache" <<'SH'
#!/bin/bash
[[ ${!#} == zenity || ${!#} == golang-go ]] && printf '%s:\n  Candidate: 1.0\n' "${!#}"
exit 0
SH
cat >"$stub/apt-get" <<'SH'
#!/bin/bash
echo "$*" >>"$TEST_APT_LOG"
[[ $* != *"remove -s"* ]] || printf 'Remv jq [1]\nRemv omarchy-thing [1]\n'
SH
printf '#!/bin/bash\nwhile [[ $1 == *=* || $1 == env ]]; do shift; done\nexec "$@"\n' >"$stub/sudo"
printf '#!/bin/bash\necho amd64\n' >"$stub/dpkg"
chmod +x "$stub"/*
export TEST_APT_LOG="$test_tmp/apt.log" PATH="$stub:$PATH"
: >"$TEST_APT_LOG"

[[ $("$PACMAN" -Q jq) == "jq 1.8.1-4" ]] || fail "pacman -Q prints an Arch-style version"
[[ $("$PACMAN" -Q git) == "git 2.53.0-1" ]] || fail "pacman -Q drops the epoch"
"$PACMAN" -Qq qt6-multimedia >/dev/null || fail "pacman -Q follows the package map"
! "$PACMAN" -Q zenity &>/dev/null || fail "pacman -Q fails for a missing package"
pass "pacman queries answer from dpkg through the package map"

"$PACMAN" -S --needed --noconfirm go extra/zenity jq >/dev/null
[[ $(<"$TEST_APT_LOG") == "install -y --no-install-recommends golang-go zenity" ]] || fail "pacman -S installs what is missing" "$(<"$TEST_APT_LOG")"
: >"$TEST_APT_LOG"
! "$PACMAN" -S zenity no-such-package 2>"$test_tmp/err" || fail "pacman -S fails for an unknown package"
grep -q "no-such-package" "$test_tmp/err" || fail "pacman -S names the unknown package"
[[ ! -s $TEST_APT_LOG ]] || fail "pacman -S installs nothing when a package is unknown"
pass "pacman -S installs mapped packages, all or nothing"

! "$PACMAN" -Rns --noconfirm jq 2>"$test_tmp/err" || fail "pacman -R refuses to remove what others need"
grep -q "omarchy-thing" "$test_tmp/err" || fail "pacman -R names what would break"
! grep -q "remove -y" "$TEST_APT_LOG" || fail "pacman -R removed packages anyway"
for refused in "-U x.pkg.tar.zst" "-Scc" "-Dk" "-Fy"; do
  # shellcheck disable=SC2086
  ! "$PACMAN" $refused &>/dev/null || fail "pacman $refused is refused"
done
pass "pacman refuses what it cannot do safely"

compat="$ROOT/bin/omarchy-ubuntu-qml-compat"
cat >"$test_tmp/a.qml" <<'QML'
import "native.js" as Native
Item { property int short: 1; function f(final) { return x.public + "a \final" + finality + /native/ } }
QML
"$compat" smudge <"$test_tmp/a.qml" >"$test_tmp/b.qml"
"$compat" clean <"$test_tmp/b.qml" | cmp -s - "$test_tmp/a.qml" || fail "clean undoes smudge exactly"
[[ $(head -1 "$test_tmp/b.qml") == 'import "native.js" as Native' ]] || fail "import lines are left alone"
grep -qF 'property int \u0073hort: 1; function f(\u0066inal) { return x.\u0070ublic + "a \final" + finality' "$test_tmp/b.qml" ||
  fail "reserved names are escaped" "$(<"$test_tmp/b.qml")"
pass "the QML filter escapes reserved names and is reversible"

export HOME="$test_tmp/home"
mkdir -p "$HOME" "$test_tmp/omarchy"
git init -q "$test_tmp/up"
git -C "$test_tmp/up" config user.email t@example.com
git -C "$test_tmp/up" config user.name t
cp "$test_tmp/a.qml" "$test_tmp/up/"
git -C "$test_tmp/up" add . && git -C "$test_tmp/up" commit -qm one
git clone -q "$test_tmp/up" "$test_tmp/plugin"
"$compat" plugin "$test_tmp/plugin"
"$compat" plugin "$test_tmp/plugin"
[[ -z $(git -C "$test_tmp/plugin" status --porcelain) ]] || fail "an adapted plugin stays clean"
cmp -s "$test_tmp/plugin/a.qml" "$test_tmp/b.qml" || fail "an adapted plugin is converted once"
echo 'Item { property var final: 1 }' >"$test_tmp/up/a.qml"
git -C "$test_tmp/up" commit -qam two
git -C "$test_tmp/plugin" pull -q --ff-only
grep -qF 'var \u0066inal' "$test_tmp/plugin/a.qml" || fail "updates are converted too"
pass "adapted plugins stay clean and update normally"

printf '#!/bin/bash\nprintf "%%s" "$TEST_LATEST_URL"\n' >"$stub/curl"
printf '#!/bin/bash\n[[ $1 == --compare-versions ]] || { echo amd64; exit; }\n[[ $2 != "$4" && $(printf "%%s\\n" "$2" "$4" | sort -V | tail -1) == "$2" ]]\n' >"$stub/dpkg"
chmod +x "$stub/curl"
echo 0.1.1 >"$test_tmp/omarchy/VERSION"
check() { OMARCHY_PATH="$test_tmp/omarchy" TEST_LATEST_URL="$1" "$ROOT/bin/omarchy-update-ubuntu" --check 2>&1; }
[[ $(check https://x/releases/tag/v0.1.10) == "omarchy-ubuntu 0.1.1 -> 0.1.10" ]] || fail "a newer release is offered"
! check https://x/releases/tag/v0.1.1 >/dev/null || fail "the same release is not an update"
! check https://x/releases/tag/v4.6.1-ubuntu >/dev/null || fail "the old numbering is never offered"
status=0; check https://x/login >/dev/null || status=$?
(( status == 2 )) || fail "a failed check is not taken for being up to date" "$status"
pass "the updater offers only newer releases of the port"

mkdir -p "$test_tmp/omarchy/migrations" "$test_tmp/omarchy/migrations-ubuntu"
echo 'touch "$HOME/arch-ran"' >"$test_tmp/omarchy/migrations/1.sh"
echo 'touch "$HOME/ubuntu-ran"' >"$test_tmp/omarchy/migrations-ubuntu/2.sh"
OMARCHY_PATH="$test_tmp/omarchy" "$ROOT/bin/omarchy-migrate" >/dev/null
[[ -f $HOME/ubuntu-ran && ! -f $HOME/arch-ran ]] || fail "only Ubuntu migrations run"
pass "Arch migrations never run on Ubuntu"

# Checking only for a missing pacman would take the Arch path with the translator installed.
! grep -rnE '! command -v pacman' "$ROOT/bin" "$ROOT/shell" || fail "distro checks must recognise the pacman translator"
pass "distro checks recognise the pacman translator"

# With only the translator's path, a machine that has Arch's own pacman counted as Arch.
! grep -rnF '@(|/usr/local/bin/pacman)' "$ROOT/bin" "$ROOT/shell" || fail "distro checks must recognise a real pacman on Ubuntu"
pass "distro checks recognise a real pacman on Ubuntu"

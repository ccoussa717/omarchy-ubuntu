#!/usr/bin/env bash
# Bring a new Omarchy release into the Ubuntu port.
#
#   sync-upstream.sh check           Is there a newer stable release? 0 yes, 3 no
#   sync-upstream.sh prepare [TAG]   Put our changes on it, in a worktree, and report
#   sync-upstream.sh finish [TAG]    Commit the result once conflicts are resolved
#
# Omarchy cuts releases from side branches, so consecutive tags are not one
# another's ancestors and a plain merge conflicts on code we never touched.
# This replays only our own difference from the release we are on (UPSTREAM),
# then records a merge of both histories so nothing published is rewritten.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
URL="${OMARCHY_UPSTREAM_URL:-https://github.com/omacom/omarchy}"
cd "$ROOT"
base="$(<packaging/ubuntu/UPSTREAM)"

latest_release() {
  local url
  # GitHub redirects this to the newest full release, never a prerelease.
  url=$(curl -fsSLI --max-time 20 -o /dev/null -w '%{url_effective}' "$URL/releases/latest")
  [[ $url =~ /tag/(v[0-9]+\.[0-9]+\.[0-9]+)$ ]] || { echo "Unexpected release URL: $url" >&2; return 1; }
  echo "${BASH_REMATCH[1]}"
}

command="${1:-check}"
tag="${2:-$(latest_release)}"
tree="$(dirname "$ROOT")/omarchy-ubuntu-sync-$tag"
newest=$(printf '%s\n' "$base" "$tag" | sort -V | tail -1)

case "$command" in
  check)
    if [[ $tag == "$base" || $newest == "$base" ]]; then
      echo "UP TO DATE: on $base, the latest stable Omarchy release"
      exit 3
    fi
    echo "NEW RELEASE: $tag (we are on $base) $URL/releases/tag/$tag"
    ;;

  prepare)
    [[ $tag != "$base" ]] || { echo "Already on $base" >&2; exit 1; }
    [[ -z $(git status --porcelain --untracked-files=no) ]] || { echo "Commit or stash your changes first" >&2; exit 1; }
    git fetch --quiet --no-tags "$URL" "refs/tags/$tag:refs/tags/$tag" "refs/tags/$base:refs/tags/$base"
    ours=$(git rev-parse HEAD)
    git worktree add --quiet -b "sync/$tag" "$tree" "$tag"
    cd "$tree"
    git config "branch.sync/$tag.omarchyours" "$ours"
    # One commit holding exactly our difference from the release we are on.
    port=$(git commit-tree "$ours^{tree}" -p "$base" -m "Ubuntu port on $base")
    git -c merge.renameLimit=10000 cherry-pick --no-commit "$port" >/dev/null 2>&1 || true

    echo "$tag" >packaging/ubuntu/UPSTREAM
    # The port has its own version: a new Omarchy release is a minor bump.
    IFS=. read -r major minor _ <VERSION
    version="$major.$((minor + 1)).0"
    echo "$version" >VERSION
    awk -v entry="## $version (unreleased)\n\nBased on Omarchy ${tag#v}.\n" '/^## / && !done { print entry; done = 1 } { print }' CHANGELOG.md >CHANGELOG.md.new
    mv CHANGELOG.md.new CHANGELOG.md
    git add packaging/ubuntu/UPSTREAM VERSION CHANGELOG.md
    mkdir -p packaging/ubuntu/dist packaging/ubuntu/out
    report=packaging/ubuntu/dist/sync-report.md
    {
      echo "# Omarchy $base -> $tag"
      echo; echo "## Conflicts to resolve"; git diff --name-only --diff-filter=U | sed 's/^/- /'
      echo; echo "## Packages"; python3 packaging/ubuntu/scripts/compare-packages.py --write | sed 's/^/- /'
      echo; echo "## New upstream migrations (copy the ones that apply to migrations-ubuntu/)"
      git diff --name-only --diff-filter=A "$base" "$tag" -- 'migrations/*.sh' | sed 's/^/- /'
      echo; echo "## Packages upstream added to its base install"
      git diff "$base" "$tag" -- 'install/*.packages' | sed -n 's/^+\([a-z0-9]\)/- \1/p'
      echo; echo "## New pacman or package commands in code we do not adapt"
      git diff "$base" "$tag" -- bin shell | grep -E '^\+.*\b(pacman|yay|mkinitcpio|limine)\b' | cut -c1-160 | sed 's/^+/    /' | head -40 || true
    } >"$report"
    git add packaging/ubuntu/scripts/packages.tsv

    # Reuse packages whose version did not change; build-all.sh makes the rest.
    awk -F'\t' '!/^#/ { print $1 "_" $2 "-" $3 "_" }' packaging/ubuntu/scripts/packages.tsv | while read -r prefix; do
      cp -n "$ROOT/packaging/ubuntu/out/$prefix"*.deb packaging/ubuntu/out/ 2>/dev/null || true
    done
    cat "$report"
    echo; echo "Worktree: $tree"
    echo "Packages to build: $(( $(grep -vc '^#' packaging/ubuntu/scripts/packages.tsv) - $(find packaging/ubuntu/out -name '*.deb' | wc -l) ))"
    ;;

  finish)
    cd "$tree"
    [[ -z $(git diff --name-only --diff-filter=U) ]] || { echo "Unresolved conflicts:"; git diff --name-only --diff-filter=U; exit 1; } >&2
    if git grep -nE '^(<<<<<<<|>>>>>>>) ' -- bin shell install packaging config default; then
      echo "Conflict markers left in the files above" >&2
      exit 1
    fi
    git add -A
    ours=$(git config "branch.sync/$tag.omarchyours")
    commit=$(git commit-tree "$(git write-tree)" -p "$ours" -p "$tag^{commit}" -m "Update to Omarchy $tag")
    git reset --quiet --soft "$commit"
    echo "Committed ${commit:0:9} on sync/$tag. It fast-forwards the ubuntu branch; test it, then run release.sh."
    ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac

#!/usr/bin/env bash
# Publish the checked-out version.
#
#   release.sh bundle     Pack out/*.deb, pin the checksum in release.sha256
#   release.sh publish    Push the tag, the release with its assets, then the branch
#
# Users install from the ubuntu branch, so it moves last: by then everything it
# points at can be downloaded.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
REPO="${OMARCHY_RELEASE_SLUG:-ccoussa717/omarchy-ubuntu}"
cd "$ROOT"
tag="v$(<VERSION)"
asset="omarchy-ubuntu-debs-$tag-amd64.tar.gz"
dist=packaging/ubuntu/dist

case "${1:-}" in
  bundle)
    expected=$(awk -F'\t' '!/^#/ { print $1 "_" $2 "-" $3 }' packaging/ubuntu/scripts/packages.tsv | sort)
    present=$(cd packaging/ubuntu/out && printf '%s\n' *.deb | sed -E 's/_(amd64|all)\.deb$//' | sort)
    if [[ $expected != "$present" ]]; then
      echo "out/ does not match packages.tsv (< expected, > present):" >&2
      diff <(echo "$expected") <(echo "$present") >&2 || true
      exit 1
    fi
    mkdir -p "$dist"
    # The packages are already compressed, so spend no time on it.
    tar -C packaging/ubuntu/out --owner=0 --group=0 -cf - $(cd packaging/ubuntu/out && ls *.deb) | gzip -1 >"$dist/$asset"
    (cd "$dist" && sha256sum "$asset") | tee packaging/ubuntu/release.sha256
    ;;
  publish)
    [[ -z $(git status --porcelain --untracked-files=no) ]] || { echo "Uncommitted changes" >&2; exit 1; }
    (cd "$dist" && sha256sum --check --quiet "$ROOT/packaging/ubuntu/release.sha256")
    # Refuse before anything is public if users could not fast-forward.
    git fetch --quiet origin ubuntu
    git merge-base --is-ancestor origin/ubuntu HEAD || { echo "HEAD does not contain origin/ubuntu" >&2; exit 1; }
    cp packaging/ubuntu/release.sha256 "$dist/SHA256SUMS.txt"
    assets=("$dist/$asset" "$dist/SHA256SUMS.txt")
    # Extras we host ourselves are pinned to one release; attach those pinned to this one.
    while IFS=$'\t' read -r _ url sha; do
      [[ $url == *"/$REPO/releases/download/$tag/"* ]] || continue
      file="$dist/${url##*/}"
      echo "$sha  $file" | sha256sum --check --quiet
      assets+=("$file")
    done <packaging/ubuntu/extras.tsv
    notes="$dist/release-notes.md"
    # The release notes are this version's changelog entry.
    awk -v version="$(<VERSION)" '/^## / { on = ($2 == version); next } on' CHANGELOG.md >"$notes"
    [[ -n $(tr -d '[:space:]' <"$notes") ]] || { echo "CHANGELOG.md has no entry for $(<VERSION)" >&2; exit 1; }
    if grep -q "^## $(<VERSION) (unreleased)" CHANGELOG.md; then echo "Date the changelog entry first" >&2; exit 1; fi
    git tag "$tag"
    git push origin "refs/tags/$tag"
    gh release create "$tag" --repo "$REPO" --draft --verify-tag --title "$(<VERSION) (Omarchy $(sed s/^v// packaging/ubuntu/UPSTREAM))" --notes-file "$notes" "${assets[@]}"
    gh release edit "$tag" --repo "$REPO" --draft=false --latest
    git push origin HEAD:ubuntu
    echo "Published https://github.com/$REPO/releases/tag/$tag"
    ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac

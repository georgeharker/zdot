#!/usr/bin/env bash
#
# Cut a zdot release: tag HEAD vX.Y.Z — same ritual and CLI as the
# bump-version.sh in svg-mcp / llmkit / zsh-ai, trimmed to this repo, which
# has NO version-bearing manifest: the version IS the tag. A release is what
# `zstyle ':zdot:update' release-channel release` (the default) updates to, so
# tagging is the whole act; there is nothing to edit or commit.
#
# Tags are lightweight, matching every existing vX.Y.Z tag here.
#
# Usage:
#   scripts/bump-version.sh 0.13.0       # explicit version
#   scripts/bump-version.sh patch        # bump patch from the highest tag
#   scripts/bump-version.sh minor        # bump minor, zero patch
#   scripts/bump-version.sh major        # bump major, zero minor+patch
#
# Options:
#   -n, --dry-run  print what would happen; touch nothing
#
# Refuses a dirty tree (the tag must name exactly what's committed), an
# existing tag, a HEAD that's already released, and going backwards.
# Pushing is left to you.

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { echo "error: $*" >&2; exit 1; }

dry_run=0
spec=""
while [ $# -gt 0 ]; do
  case "$1" in
    -n|--dry-run) dry_run=1 ;;
    -h|--help) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) die "unknown option: $1" ;;
    *) [ -z "$spec" ] || die "one version spec only"; spec="$1" ;;
  esac
  shift
done
[ -n "$spec" ] || die "usage: $0 [--dry-run] <X.Y.Z|patch|minor|major>"

# Highest existing vX.Y.Z tag (plain releases only — no pre-release suffix).
base="$(git -C "$ROOT" tag --list 'v[0-9]*.[0-9]*.[0-9]*' \
        | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
        | sed 's/^v//' | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
[ -n "$base" ] || base="0.0.0"
IFS=. read -r M m p <<<"$base"

case "$spec" in
  patch) new="$M.$m.$((p + 1))" ;;
  minor) new="$M.$((m + 1)).0" ;;
  major) new="$((M + 1)).0.0" ;;
  *)
    printf '%s' "$spec" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' \
      || die "version must be X.Y.Z or patch|minor|major, got '$spec'"
    new="$spec" ;;
esac
TAG="v$new"

# Refuse to go backwards (or stand still).
highest="$(printf '%s\n%s\n' "$base" "$new" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
if [ "$new" = "$base" ] || [ "$highest" != "$new" ]; then
  die "new version $new is not above the latest release $base"
fi

head_tags="$(git -C "$ROOT" tag --points-at HEAD | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' || true)"
echo "latest release : v$base"
echo "new release    : $TAG   (at $(git -C "$ROOT" log --oneline -1 HEAD))"
echo "unreleased     : $(git -C "$ROOT" rev-list --count "v$base..HEAD" 2>/dev/null || echo '?') commit(s) since v$base"

[ -z "$head_tags" ] || die "HEAD is already released as $head_tags"
git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG" >/dev/null && die "tag $TAG already exists"
[ -z "$(git -C "$ROOT" status --porcelain)" ] \
  || die "working tree is dirty; commit or stash first (the tag must match what's committed)"

if [ "$dry_run" = 1 ]; then echo "(dry run) no tag created"; exit 0; fi

git -C "$ROOT" tag "$TAG"
echo "tagged $TAG"
echo; echo "push with:  git push && git push origin $TAG"

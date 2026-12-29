#!/usr/bin/env bash
# Build a release of the Contacts mod, and optionally publish it as a GitHub release.
#
#   tools/make_release.sh            check, test and build dist/mod_contacts.zip + dist/release_notes.md
#   tools/make_release.sh --publish  the same, then tag v<version> and create the GitHub release with the zip
#
# The version comes from mod/scripts/!mods_preload/mod_contacts.nut. The zip keeps the same name in every release,
# so upgrading replaces the old file in the game's data folder instead of leaving two copies side by side.
# Publishing needs a clean, pushed main branch; the tag is created on the current commit. Run --publish from the
# public checkout (joohk/bb-contacts), so the tag and the release land there.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION="$(sed -n 's/.*Version = "\([0-9.]*\)".*/\1/p' 'mod/scripts/!mods_preload/mod_contacts.nut' | head -1)"
[ -n "$VERSION" ] || { echo "could not read the version" >&2; exit 1; }
TAG="v$VERSION"
ZIP="$ROOT/dist/mod_contacts.zip"
NOTES="$ROOT/dist/release_notes.md"
mkdir -p dist

echo "== Contacts $VERSION"
tools/check_syntax.sh | tail -1
tools/test_headless.sh 2>&1 | grep -E 'ALL PASS|FAILED' | tail -1 | grep -q 'ALL PASS' || { echo "headless tests failed" >&2; exit 1; }
echo "headless tests pass"

rm -f "$ZIP"
(cd mod && zip -qrX "$ZIP" scripts mod_contacts ui -x '.*' -x '*/.*')
zip -qjX "$ZIP" LICENSE.md
echo "built $ZIP ($(unzip -Z1 "$ZIP" | grep -c '\.nut$') .nut files, $(du -k "$ZIP" | cut -f1) KB)"

# Release notes: this version's changelog line, then requirements and install steps.
CHANGES="$(grep -F "| **$VERSION** |" docs/wiki/Changelog.md | awk -F'|' '{gsub(/^ +| +$/, "", $3); print $3}')"
ABOUT="$(grep -m1 '^\*\*Contacts\*\* is' docs/wiki/Home.md || true)"
# Links between wiki pages ("Page.md#part") lead nowhere from a release: point them at the wiki.
CHANGES="$(echo "$CHANGES" | sed -E 's#\]\(([A-Za-z0-9_-]+)\.md(\#[^)]*)?\)#](https://github.com/joohk/bb-contacts/wiki/\1\2)#g')"
cat > "$NOTES" <<EOF
**Contacts $VERSION** for Battle Brothers (Reforged stack).

$ABOUT

**What's new in $VERSION:** $CHANGES

### Requirements
- Battle Brothers 1.5.2 with the Reforged stack: Modern Hooks, MSU, Reforged 0.9.3 or later, and Reforged's dependencies.

### Install
1. Download \`mod_contacts.zip\` below and put it in your Battle Brothers \`data\` folder, next to your other mods. When upgrading, replace the old file.
2. Start a new campaign or load an existing one. Contacts are generated the first time the world updates.

Safe to add to a campaign in progress. Don't remove it from a campaign you've saved with: saves hold its situations and items.

### More
- **Every feature:** https://github.com/joohk/bb-contacts/wiki/Features
- **The guide:** https://github.com/joohk/bb-contacts/wiki
- **Bugs and feedback:** https://github.com/joohk/bb-contacts/issues/new/choose

License: all rights reserved, with the same permissions Reforged uses (see LICENSE.md).
EOF
echo "wrote $NOTES"

if [ "${1:-}" != "--publish" ]; then
  echo "not published (run with --publish to tag $TAG and create the GitHub release)"
  exit 0
fi
[ -z "$(git status --porcelain)" ] || { echo "the working tree isn't clean: commit first" >&2; exit 1; }
git fetch -q origin main
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "HEAD isn't pushed to origin/main: push first" >&2; exit 1; }
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  echo "tag $TAG already exists" >&2; exit 1
fi
git tag -a "$TAG" -m "Contacts $VERSION"
git push -q origin "refs/tags/$TAG"
gh release create "$TAG" "$ZIP" --title "Contacts $VERSION" --notes-file "$NOTES"

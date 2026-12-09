#!/usr/bin/env bash
# Publish docs/wiki/ to the repo's GitHub wiki (the Wiki tab), which is a separate git repo: <repo>.wiki.git.
# GitHub only offers a wiki on public repos, or private ones on a paid plan, and creates the wiki repo when its
# first page is saved in the web UI. Do that once (Wiki tab > "Create the first page" > Save), then run this.
#
#   tools/publish_wiki.sh [owner/repo]
#
# Pages keep their names. Links between pages are written "Page.md" so they work in the repo; the wiki wants
# "Page", so the ".md" is dropped on the way.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="${1:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
# The wiki's commits are public: commit as this checkout's own identity, never the machine's global one, and only
# with a GitHub noreply address (run it from the public checkout).
NAME="$(git -C "$ROOT" config user.name || true)"
EMAIL="$(git -C "$ROOT" config user.email || true)"
case "$EMAIL" in
  *@users.noreply.github.com) ;;
  *) echo "refusing: set a GitHub noreply user.email in $ROOT (run this from the public checkout)" >&2; exit 1 ;;
esac
WORK="$(mktemp -d)"
git clone --quiet "https://github.com/$REPO.wiki.git" "$WORK/wiki"
rsync -a --delete --exclude .git "$ROOT/docs/wiki/" "$WORK/wiki/"
# (Page.md) and (Page.md#anchor) -> (Page) and (Page#anchor); images/ stays as it is.
find "$WORK/wiki" -name '*.md' -exec perl -pi -e 's/\]\((?!https?:|images\/)([A-Za-z0-9_-]+)\.md(#[^)]*)?\)/]($1$2)/g' {} +
find "$WORK/wiki" -name '*.md' -exec perl -pi -e 's/href="(?!https?:|images\/)([A-Za-z0-9_-]+)\.md(#[^"]*)?"/href="$1$2"/g' {} +
cd "$WORK/wiki"
git config user.name "$NAME"
git config user.email "$EMAIL"
git add -A
git commit --quiet -m "Wiki from docs/wiki ($(cd "$ROOT" && git rev-parse --short HEAD))" || { echo "wiki already up to date"; exit 0; }
git push --quiet
echo "published to https://github.com/$REPO/wiki"

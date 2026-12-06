#!/usr/bin/env bash
# Browser version. Exports the cart as a web player into dist/web/ using real
# PICO-8 (so it can't run in CI). `tools/web.sh --publish` also pushes it to the
# gh-pages branch, which GitHub Pages serves at https://peekaboo.jsonsims.com.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v pico8 >/dev/null || { echo "web.sh needs PICO-8 on PATH" >&2; exit 1; }
tools/.venv/bin/python tools/build.py >/dev/null
out=dist/web
rm -rf "$out" && mkdir -p "$out"
cp peekaboo_parade.p8 "$out/"
(cd "$out" && pico8 -home ../../tools/.pico8home peekaboo_parade.p8 -export index.html >/dev/null)
rm "$out/peekaboo_parade.p8"
# GitHub Pages files: CNAME (custom domain), .nojekyll (serve as-is, no Jekyll)
cp -r web/. "$out/"
echo "exported $out/index.html (open it in a browser to try it)"
[ "${1:-}" = --publish ] || exit 0

git diff --quiet HEAD -- src ||
  echo "warning: publishing uncommitted changes to src/" >&2
src=$(git rev-parse --short HEAD)
gitdir=$(git rev-parse --absolute-git-dir)
parent=$(git ls-remote origin refs/heads/gh-pages | cut -f1)
[ -z "$parent" ] || git fetch -q origin gh-pages
# commit dist/web as the whole tree of gh-pages, without touching this checkout
index=$(mktemp -u)
tree=$(cd "$out" && export GIT_INDEX_FILE="$index" &&
  git --git-dir="$gitdir" --work-tree=. add -A -f . &&
  git --git-dir="$gitdir" write-tree)
rm -f "$index"
if [ -n "$parent" ] && [ "$(git rev-parse "$parent^{tree}")" = "$tree" ]; then
  echo "gh-pages already has this build"
  exit 0
fi
commit=$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "web export of $src")
git push -q origin "$commit:refs/heads/gh-pages"
echo "published $src to gh-pages (GitHub Pages updates within a minute or two)"

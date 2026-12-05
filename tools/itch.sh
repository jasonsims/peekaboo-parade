#!/usr/bin/env bash
# itch.io builds. Exports everything an itch.io page needs into dist/itch/
# using real PICO-8 (so, like web.sh, it can't run in CI):
#   html5/    the browser player (upload as "played in the browser")
#   *_windows.zip, *_osx.zip, *_linux.zip, *_raspi.zip   standalone downloads
#   cart/     peekaboo_parade.p8 and .p8.png, for people who own PICO-8
# `tools/itch.sh --push user/game` also uploads each one to its own itch.io
# channel with butler (https://itch.io/docs/butler/), versioned by git describe.
# docs/itch.md has the page text and the settings to pick on itch.io.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v pico8 >/dev/null || { echo "itch.sh needs PICO-8 on PATH" >&2; exit 1; }
target=
if [ "${1:-}" = --push ]; then
  target=${2:?usage: tools/itch.sh [--push user/game]}
  command -v butler >/dev/null || { echo "--push needs butler on PATH (https://itch.io/docs/butler/)" >&2; exit 1; }
fi

tools/web.sh >/dev/null # builds the cart and exports dist/web
out=dist/itch
rm -rf "$out" && mkdir -p "$out/cart"
cp -r dist/web "$out/html5" && rm -f "$out/html5/.nojekyll"
home=$PWD/tools/.pico8home
(cd "$out/cart" && cp ../../../peekaboo_parade.p8 . &&
  pico8 -home "$home" peekaboo_parade.p8 -export peekaboo_parade.p8.png >/dev/null &&
  pico8 -home "$home" peekaboo_parade.p8 -export ../peekaboo_parade.bin >/dev/null)
for os in windows osx linux raspi; do
  mv "$out/peekaboo_parade.bin/peekaboo_parade_$os.zip" "$out/"
done
rm -rf "$out/peekaboo_parade.bin"
echo "exported $out:"
ls "$out"
[ -n "$target" ] || exit 0

git diff --quiet HEAD -- src peekaboo_parade.p8 ||
  echo "warning: pushing uncommitted changes to src/" >&2
version=$(git describe --tags --always)
push() { butler push "$1" "$target:$2" --userversion "$version"; }
push "$out/html5" html5
push "$out/peekaboo_parade_windows.zip" windows
push "$out/peekaboo_parade_osx.zip" mac
push "$out/peekaboo_parade_linux.zip" linux
push "$out/peekaboo_parade_raspi.zip" raspi
push "$out/cart" pico8-cart
echo "pushed $version to https://${target%%/*}.itch.io/${target#*/}"

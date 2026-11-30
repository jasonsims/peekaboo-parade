#!/usr/bin/env bash
# Build the cart, refresh its label, export shareable carts to dist/, lint, test.
set -euo pipefail
cd "$(dirname "$0")/.."
PY=tools/.venv/bin/python
[ -x "$PY" ] || tools/setup.sh
$PY tools/build.py
$PY tools/label.py 170 >/dev/null
$PY tools/build.py >/dev/null
# shareable carts in dist/ (official PICO-8 writer when installed)
mkdir -p dist && cp peekaboo_parade.p8 dist/ && rm -f dist/peekaboo_parade.p8.png
if command -v pico8 >/dev/null; then
  (cd dist && pico8 -home ../tools/.pico8home peekaboo_parade.p8 -export peekaboo_parade.p8.png >/dev/null)
else
  $PY tools/.shrinko8/shrinko8.py peekaboo_parade.p8 dist/peekaboo_parade.p8.png --title "peekaboo parade"
fi
tools/lint.sh
# tests (the real-PICO-8 test runs only when pico8 is installed)
$PY -m pytest -q

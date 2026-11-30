#!/usr/bin/env bash
# build the cart and open it in PICO-8 (windowed)
set -euo pipefail
cd "$(dirname "$0")/.."
tools/.venv/bin/python tools/build.py
exec pico8 -windowed 1 -run "$PWD/peekaboo_parade.p8" "$@"

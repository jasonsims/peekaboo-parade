#!/usr/bin/env bash
# Lints everything. `tools/lint.sh --fix` applies the safe auto-fixes first.
#   game (PICO-8 Lua): shrinko8 --lint (undefined / unused / shadowed locals)
#   harness Lua:       same, minus "global never used" (it defines the API)
#   python:            ruff check + ruff format
#   shell:             shellcheck
#   github actions:    actionlint
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=tools/.venv/bin
# pinned linters first (actionlint also runs shellcheck on workflow scripts)
PATH="$PWD/$BIN:$PATH"
if [ "${1:-}" = "--fix" ]; then
  "$BIN/ruff" check --fix .
  "$BIN/ruff" format .
fi
"$BIN/python" tools/build.py >/dev/null
"$BIN/python" tools/.shrinko8/shrinko8.py peekaboo_parade.p8 --lint
"$BIN/python" tools/.shrinko8/shrinko8.py tools/pico_api.lua --lint --no-lint-unused-global --lint-global table
"$BIN/ruff" check .
"$BIN/ruff" format --check .
"$BIN/shellcheck" tools/*.sh
"$BIN/actionlint"
echo "lint ok"

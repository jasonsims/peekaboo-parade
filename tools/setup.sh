#!/usr/bin/env bash
# Sets up the build/test tooling: a python venv with pinned packages, and
# shrinko8 (PICO-8 linter, token counter, cart converter) at a pinned commit.
set -euo pipefail
cd "$(dirname "$0")"
SHRINKO8_REPO=https://github.com/thisismypassport/shrinko8
SHRINKO8_COMMIT=c5e9977500f611742b933345b8224fb7be2ac382
PY=${PYTHON:-$(command -v /usr/bin/python3 || command -v python3)}
[ -d .venv ] || "$PY" -m venv .venv
./.venv/bin/pip install -q --disable-pip-version-check -r requirements.txt
if [ ! -d .shrinko8 ]; then
  git init -q .shrinko8
  git -C .shrinko8 remote add origin "$SHRINKO8_REPO"
fi
if [ "$(git -C .shrinko8 rev-parse HEAD 2>/dev/null)" != "$SHRINKO8_COMMIT" ]; then
  git -C .shrinko8 fetch -q --depth 1 origin "$SHRINKO8_COMMIT"
  git -C .shrinko8 checkout -q FETCH_HEAD
fi
echo "tooling ready"

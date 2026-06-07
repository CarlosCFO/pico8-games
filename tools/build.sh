#!/usr/bin/env bash
# LUMINARY build -- resolve #include + minify a game cart.
# usage: ./tools/build.sh <game>      e.g.  ./tools/build.sh toms
# requires: shrinko8 (tools/shrinko8) + pillow (pip install pillow, for .p8.png)
set -euo pipefail

GAME="${1:?usage: build.sh <game>}"
SRC="games/${GAME}/${GAME}.p8"
OUT="games/${GAME}/build"
SHRINKO="${SHRINKO8:-./tools/shrinko8/shrinko8.py}"

[ -f "$SRC" ] || { echo "no source: $SRC"; exit 1; }
mkdir -p "$OUT"

# minified text cart + token/char/compressed budget
python3 "$SHRINKO" "$SRC" "$OUT/${GAME}.p8" --minify --count
# distributable png cart
python3 "$SHRINKO" "$SRC" "$OUT/${GAME}.p8.png" --minify

echo "built -> $OUT/"

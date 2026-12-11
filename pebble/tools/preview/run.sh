#!/usr/bin/env bash
# Builds the desktop preview of the watch face, checks the math against the shared
# test vectors in core/, and renders screenshots for each Pebble screen into screenshots/preview/.
# Needs gcc, python3 and Pillow. Usage: tools/preview/run.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BIN="$(mktemp -d)"
OUT="$ROOT/screenshots/preview"
mkdir -p "$OUT"

# platform  width height shape color
PLATFORMS="gabbro:260:260:round:color emery:200:228:rect:color chalk:180:180:round:color basalt:144:168:rect:color flint:144:168:rect:bw"
# label HH MM SS show_seconds
TIMES="0959-00:09:59:00:1 0959-45:09:59:45:1 1000-00:10:00:00:1 1000-30:10:00:30:1 1415-minute:14:15:00:0 1415-flick:14:15:20:1 0000-00:00:00:00:1 1200-00:12:00:00:1"

for p in $PLATFORMS; do
  IFS=: read -r name w h shape col <<<"$p"
  flags="-DPBL_$( [ "$col" = color ] && echo COLOR || echo BW ) -DPBL_$( [ "$shape" = round ] && echo ROUND || echo RECT )"
  gcc -std=gnu11 -O1 -Wall -Wextra -Wno-unused-parameter $flags -I "$ROOT/tools/preview" \
    "$ROOT/tools/preview/preview_main.c" "$ROOT/src/c/face.c" -lm -o "$BIN/preview_$name"
  for extra in "" "-DELEGANT_ALWAYS_SECONDS=1 -DELEGANT_DEMO_START=35940" "-DELEGANT_DEMO_START=36000 -DELEGANT_DEMO_FREEZE=1"; do
    gcc -std=gnu11 -fsyntax-only -Wall -Wextra -Wno-unused-parameter $flags $extra -I "$ROOT/tools/preview" "$ROOT/src/c/main.c"
  done
  for t in $TIMES; do
    IFS=: read -r label hh mm ss show <<<"$t"
    "$BIN/preview_$name" draw "$w" "$h" "$hh" "$mm" "$ss" "$show" > "$BIN/cmds.jsonl"
    python3 "$ROOT/tools/preview/render.py" "$BIN/cmds.jsonl" "$OUT/${name}_${label}.png" "$w" "$h" \
      $( [ "$shape" = round ] && echo --round ) $( [ "$col" = color ] && echo --color ) --scale 2
  done
  echo "rendered $name"
done

python3 "$ROOT/tools/preview/check_math.py" "$BIN/preview_gabbro" "$ROOT/../core/test-vectors.json"
rm -rf "$BIN"

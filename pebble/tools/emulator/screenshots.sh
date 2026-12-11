#!/usr/bin/env bash
# Real emulator screenshots, for a machine that has the Pebble SDK (or GitHub Actions).
# Builds a demo version of the face frozen at each time below, installs it on each
# emulator, and saves screenshots/emulator/<platform>_<HHMMSS>.png.
# Usage: bash tools/emulator/screenshots.sh   (add --vnc on a machine with no display)
set -euo pipefail
cd "$(dirname "$0")/../.."
VNC="${1:-}"
OUT=screenshots/emulator
mkdir -p "$OUT"
PLATFORMS="gabbro emery chalk basalt flint"
TIMES="09:59:00 09:59:45 10:00:00 10:00:30 14:15:00 00:00:00 12:00:00"

for t in $TIMES; do
  ELEGANT_DEMO_TIME="$t" ELEGANT_DEMO_FREEZE=1 pebble build
  for p in $PLATFORMS; do
    pebble install --emulator "$p" $VNC
    sleep 3
    pebble screenshot --emulator "$p" $VNC --no-open "$OUT/${p}_${t//:/}.png"
  done
done
pebble kill || true
pebble build   # leave a normal build in build/

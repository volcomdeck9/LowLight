#!/bin/bash
# Pictures of homes from the spawn spot, first person, no tip card, for before/after comparisons.
# Usage: tools/home_shots.sh <out dir> [home ids...]   (run from the repo root; default set below)
# Every Godot run takes the shared lock /tmp/lowlight_godot.lock (the machine has 2 cores and 7 GB:
# one Godot at a time), its own timeout, and a throwaway XDG_DATA_HOME that is deleted afterwards.
# The texture cache (user://texcache) is carried between runs in /tmp/lowlight_texcache, so only the first
# run paints textures cold; caches are keyed by the painting script, so a changed painter repaints by itself.
# Extra env passes through (e.g. LOWLIGHT_LOOK, LOWLIGHT_FRAMES). Makes <out dir>/sheet.png if Python PIL is present.
set -u
OUT=${1:?out dir}; shift
IDS=${*:-"unit4c studio loft highrise skyhold mansion sumproom dock"}
mkdir -p "$OUT" /tmp/lowlight_texcache
for h in $IDS; do
  X=$(mktemp -d /tmp/xdg_shot.XXXX)
  U="$X/godot/app_userdata/LOWLIGHT"
  flock /tmp/lowlight_godot.lock bash -c '
    mkdir -p "$1" && cp -r /tmp/lowlight_texcache "$1/texcache"
    env XDG_DATA_HOME="$2" LOWLIGHT_HOME="$3" LOWLIGHT_VIEW=first LOWLIGHT_TIPS=off \
      LOWLIGHT_SHOT="$4/$3.png" LOWLIGHT_FRAMES=${LOWLIGHT_FRAMES:-90} \
      timeout 300 xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x960 > "$4/$3.log" 2>&1
    [ -d "$1/texcache" ] && cp -r "$1/texcache/." /tmp/lowlight_texcache/
  ' _ "$U" "$X" "$h" "$OUT"
  rm -rf "$X"
  grep -m3 -E "SCRIPT ERROR|Parse Error|Compile Error" "$OUT/$h.log" && echo "ERRORS in $h"
  [ -f "$OUT/$h.png" ] && echo "shot $h" || echo "MISSING $h"
done
python3 - "$OUT" $IDS <<'PY' 2>/dev/null
import sys, os
from PIL import Image, ImageDraw
out, ids = sys.argv[1], sys.argv[2:]
ims = [(i, Image.open(os.path.join(out, i + ".png")).convert("RGB").resize((640, 480))) for i in ids if os.path.exists(os.path.join(out, i + ".png"))]
cols = 2; rows = (len(ims) + 1) // 2
sheet = Image.new("RGB", (640 * cols, 480 * rows))
for n, (i, im) in enumerate(ims):
    ImageDraw.Draw(im).text((10, 10), i, fill=(255, 255, 0))
    sheet.paste(im, ((n % cols) * 640, (n // cols) * 480))
sheet.save(os.path.join(out, "sheet.png"))
PY

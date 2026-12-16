#!/bin/bash
# SolOS rebuild — one command. Packages the embodiment sandbox and ships it to Drive.
# Usage: ./rebuild.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="/tmp/solos-v9-$STAMP.zip"
(cd "$HERE" && zip -qr "$OUT" project.godot scenes scripts shaders addons assets README.md rebuild.sh -x "*.import")
echo "built: $OUT ($(du -h "$OUT" | cut -f1))"
hatch_gws_cli drive files create --json '{"name":"solos-v9-'"$STAMP"'.zip","parents":["1y4y5f5E52phUnlYhDY4yJcwPf4253Eet"],"mimeType":"application/zip"}' --upload "$OUT" 2>/dev/null | python3 -c "import json,sys; d=json.load(sys.stdin); print('drive id:', d.get('id'))"
echo "done. pull it on the PC and open in Godot 4.8."

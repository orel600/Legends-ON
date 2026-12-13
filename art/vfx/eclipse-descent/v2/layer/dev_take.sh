#!/bin/bash
# dev_take.sh STUDIO OUT_DIR [on|off] [ONLY] [VIEW] : (re)install the layer driver/module in Edit, Play, camera, one take of V.
# Ours. Uses the scratch skill copy's own tools (build is NOT redone; run build.py + install_layer.py first).
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"; L="/c/Orel claude/outbox/eclipse-descent/v2/layer"
cd "$SK"; export STUDIO_NAME=$1; OUT=$2; MODE=${3:-on}; ONLY=${4:-}; VIEW=${5:-eclipse}
node scripts/studio.mjs stop >/dev/null
python "$L/install_layer.py" "$SK" --driver-only
node scripts/studio.mjs play >/dev/null; sleep 12
python scripts/tools/film.py camera "$VIEW"
python "$L/set_layer.py" "$SK" "$MODE" "$ONLY"
mkdir -p "$OUT"
python scripts/tools/shoot.py V 6.5 "$OUT" --times 1.5,1.9,2.1,2.2,2.3,2.4,2.6,3.0 2>&1 | grep -E "frames|clip"
sleep 6.5
python "$L/set_layer.py" "$SK" read

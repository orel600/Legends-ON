#!/bin/bash
# film_phase.sh STUDIO PHASE SCREEN NA NB NL [BUILDFLAGS...]   (ours; every command + exit code -> logs/PHASE.txt)
#   build the UNMODIFIED Eclipse kit, install the eclipse-adapt adapter (cue B) and our layer, Play, calibrate, then:
#   NA takes of A (cue V, layer off), NB takes of the eclipse-adapt adapter (cue B), NL takes of B = V + layer,
#   then B (and A) at the extra angles: gameplay, rear, elevated (and the skill's own side view "eclipse").
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"; L="/c/Orel claude/outbox/eclipse-descent/layer"
AD="/c/Orel claude/outbox/eclipse-adapt/adapter"; W="/c/Orel claude/scratch/eclipse-descent-2026-12-13"
cd "$SK"; export STUDIO_NAME=$1; PH=$2; SC=$3; NA=$4; NB=$5; NL=$6; shift 6
LOG="/c/Orel claude/outbox/eclipse-descent/logs/$PH.txt"; : > "$LOG"
r(){ echo "\$ $*" | tee -a "$LOG"; "$@" 2>&1 | tail -4 | tee -a "$LOG"; echo "exit=${PIPESTATUS[0]}" | tee -a "$LOG"; }
T="0.5,1.0,1.5,1.9,2.1,2.2,2.3,2.4,2.6,3.0,4.0,5.5"
shoot(){ mkdir -p "$W/takes/$PH/$1"; r python scripts/tools/shoot.py "$2" 6.5 "$W/takes/$PH/$1" --times $T; sleep 7; r python "$L/set_layer.py" "$SK" read; }
r node scripts/studio.mjs stop
r python scripts/build.py --kit eclipse --film "$@"
r python "$AD/install_adapter.py" "$SK" --screen "$SC"
r python "$L/install_layer.py" "$SK"
r python scripts/tools/window.py show
r node scripts/studio.mjs play; sleep 14
r node scripts/studio.mjs state
r python scripts/tools/window.py size 2200 1340
r python scripts/tools/film.py marker
r python scripts/tools/rec.py calibrate
r python scripts/tools/film.py camera eclipse
r python "$L/set_layer.py" "$SK" off
for i in $(seq 1 $NA); do shoot "A$i" V; done
for i in $(seq 1 $NB); do shoot "adapterB$i" B; done
r python "$L/set_layer.py" "$SK" on
for i in $(seq 1 $NL); do shoot "B$i" V; done
for view in gameplay rear elevated; do
  sed "s/__VIEW__/$view/" "$L/cam.luau" > "$W/work/cam_$view.luau"
  r node scripts/studio.mjs luau "$W/work/cam_$view.luau" Client
  r python "$L/set_layer.py" "$SK" on;  shoot "B_$view" V
  r python "$L/set_layer.py" "$SK" off; shoot "A_$view" V
done
r python scripts/tools/film.py camera eclipse
r node scripts/studio.mjs stop
r python scripts/tools/window.py max

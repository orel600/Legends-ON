#!/bin/bash
# run_phase.sh STUDIO PHASE SCREEN [BUILDFLAGS...]
#   one lighting phase: build the UNMODIFIED Eclipse kit, install the adapter, Play, calibrate, film A (cue V) then
#   B (cue B) from the same camera with the skill's own tools. Every command and its exit code -> logs/PHASE.txt
#   STUDIO: STUDIO_NAME; PHASE: bench | daylight; SCREEN: on | off (the kit's ScreenFxNearby)
W="/c/Orel claude/scratch/eclipse-adapt-2026-12-13"
AD="/c/Orel claude/outbox/eclipse-adapt/adapter"
cd "$W/vfx-designer"; export STUDIO_NAME=$1
PH=$2; SC=$3; shift 3
L="$W/logs/$PH.txt"; : > "$L"
r(){ echo "\$ $*" | tee -a "$L"; "$@" 2>&1 | tail -6 | tee -a "$L"; echo "exit=${PIPESTATUS[0]}" | tee -a "$L"; }
r node scripts/studio.mjs stop
r python scripts/build.py --kit eclipse --film "$@"
r python "$AD/install_adapter.py" "$W/vfx-designer" --screen "$SC"
r python scripts/tools/window.py show
r node scripts/studio.mjs play; sleep 14
r node scripts/studio.mjs state
r python scripts/tools/window.py size 2200 1340
r python scripts/tools/film.py marker
r python scripts/tools/rec.py calibrate
r python scripts/tools/film.py camera eclipse
mkdir -p "$W/takes/$PH/A" "$W/takes/$PH/B"
r python scripts/tools/shoot.py V 6.5 "$W/takes/$PH/A" --times 0.2,0.4,0.8,1.2,1.6,1.9,2.2,2.4,2.6,3.0,4.0,5.5
sleep 4
r python scripts/tools/shoot.py B 6.5 "$W/takes/$PH/B" --times 0.2,0.4,0.8,1.2,1.6,1.9,2.2,2.4,2.6,3.0,4.0,5.5
printf '%s\n' 'local w = workspace return ("EA_Ground=%s A_hit=%s B_hit=%s B_screen=%s ScreenFxNearby=%s clock=%.2f bright=%.2f"):format(tostring(w:GetAttribute("EA_Ground")), tostring(w:GetAttribute("EA_A_HitDelay")), tostring(w:GetAttribute("EA_B_HitDelay")), tostring(w:GetAttribute("EA_B_Screen")), tostring(game.ReplicatedStorage.CrimsonKit:GetAttribute("ScreenFxNearby")), game.Lighting.ClockTime, game.Lighting.Brightness)' > "$W/work/attrs.luau"
r node scripts/studio.mjs luau "$W/work/attrs.luau" Client
r node scripts/studio.mjs stop
r python scripts/tools/window.py max

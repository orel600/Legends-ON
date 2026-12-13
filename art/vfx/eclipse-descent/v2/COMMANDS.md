# Eclipse Descent v2: commands

The same as v1 `../COMMANDS.md`, with these paths:
```bash
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"   # scratch skill copy (never the original)
L="/c/Orel claude/outbox/eclipse-descent/v2/layer"
W="/c/Orel claude/scratch/eclipse-descent-v2"
```

## Integrity
```bash
cd ~/.claude/skills/vfx-designer && find . -type f | LC_ALL=C sort | xargs -d '\n' sha256sum > logs/original_skill_sha256_after.txt
diff logs/original_skill_sha256_before.txt logs/original_skill_sha256_after.txt      # empty
diff -rq ~/.claude/skills/vfx-designer "$SK" > logs/scratch_vs_original_diff.txt
```

## Film (Studio window focused first: agent-desktop --headed focus-window --window-id <id>)
```bash
"$L/film_phase.sh" Place2 bench on 4 0 4                     # A1-A4, B1-B4 + A/B gameplay, rear, elevated
"$L/film_phase.sh" Place1 daylight off 3 0 3 --no-lighting   # template daylight, its own Lighting
for v in hero gameplay side rear elevated; do "$L/hero_take.sh" $v "$W/takes/hero/$v"; done
for ly in launch eclipse sky pillar bolts collapse; do "$L/hero_take.sh" hero "$W/takes/hero/$ly" $ly; done
# A_gameplay / A_hero: the same takes with RS.EclipseDescent.Enabled=false (set back to true afterwards)
```

## Side-by-sides with contact proof
```bash
cd "$L"; T="$W/takes"
python sbs.py "$T/bench/A3" "$T/bench/B1" ../media bench --labels "A: Eclipse V (unmodified kit)" "B: + Descent layer v2"
python sbs.py "$T/daylight/A1" "$T/daylight/B2" ../media daylight --labels "A: Eclipse V (unmodified kit)" "B: + Descent layer v2"
for s in bench daylight; do for v in gameplay rear elevated; do
  python sbs.py "$T/$s/A_$v" "$T/$s/B_$v" ../media ${s}_$v --labels "A $v (kit)" "B $v + Descent v2"; done; done
python sbs.py "$T/hero/A_gameplay" "$T/hero/gameplay" ../media hero_gameplay --clip E.mp4 --from 1.5 --labels "A game: Eclipse only" "B game: + Descent v2"
python sbs.py "$T/hero/A_hero" "$T/hero/hero" ../media hero_closeup --clip E.mp4 --from 1.5 --labels "A hero: Eclipse only" "B hero: + Descent v2"
# each prints SOURCE / OUTPUT contact frames and writes media/sync_<tag>.txt
```
Pairs were picked by matching source contact and B/W frame count (`discrepancy.py` per take, `logs/*.txt`).

## Hero film, QA, perf
```bash
python assemble_hero.py "$W/takes/hero" ../media/hero_left_layers_right.mp4
# hero_4angles.mp4 = ffmpeg xstack of side/gameplay/rear/elevated E.mp4; hero_gameplay_camera.mp4 = gameplay/E.mp4 re-encoded yuv420p
PA=A3 PB=B1 bash qa_phase.sh bench
PA=A1 PB=B2 bash qa_phase.sh daylight "0,75"
# qa/qa_hero.txt: qa.py motion/picture on hero gameplay + compare A_gameplay vs gameplay --align peak
# perf/perf.md: built from the Perf attribute line in logs/bench.txt and logs/daylight.txt
```

# Eclipse Descent — commands (reproduce everything)

All paths are on Orel's PC. `SK` = the scratch skill copy, never the original package.

```bash
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"
L="/c/Orel claude/outbox/eclipse-descent/layer"
W="/c/Orel claude/scratch/eclipse-descent-2026-12-13"
```

## 0. Integrity of the original skill (before and after)
```bash
# hash every file of the original vfx-designer package; compare with the 2026-12-13 baseline
find "<original vfx-designer>" -type f -print0 | sort -z | xargs -0 sha256sum > logs/original_skill_sha256_before.txt   # (after: ..._after.txt)
diff logs/original_skill_sha256_before.txt logs/original_skill_sha256_after.txt
diff -rq "<original vfx-designer>" "$SK"
```

## 1. Bundled art -> sprite data (scratch copy only, NOT committed)
```bash
cd "$SK"
python scripts/sprites.py descent "$W/sprites" \
  --library beam_lightning,bolts,bolt_forks,strike_sheet,crackle,fire_whip_torn,tendrils,smoke_trail --luau
# -> scripts/luau/SpriteDataLibDescent{,1..4}.luau (4 parts, 482,383 chars). Sprites.luau merges SpriteData* modules at first use.
```

## 2. Install the layer (benchmark / daylight places, Edit mode)
```bash
STUDIO_NAME=Place2 python "$L/install_layer.py" "$SK"            # kit modules + EclipseDescent folder (Enabled=false) + driver
STUDIO_NAME=Place2 python "$L/install_layer.py" "$SK" --remove   # take it all out again (reversible)
STUDIO_NAME=Place2 python "$L/set_layer.py" "$SK" on|off [sky|pillar|bolts|collapse]   # toggle at runtime (Client)
```

## 3. Filming A/B (same lighting, camera, scale, timing)
```bash
# focus the Studio window first or Studio drops to 15 fps:
agent-desktop --headed focus-window --window-id <studio window id>
"$L/film_phase.sh" Place2 bench on 4 3 3                 # benchmark place: 4 A, 3 eclipse-adapt adapter, 3 B + gameplay/rear/elevated A and B
"$L/film_phase.sh" Place1 daylight off 3 0 3 --no-lighting   # template daylight, the place's own Lighting, no screen dim
```
Takes: `$W/takes/<phase>/<take>/V.mp4` (adapter: `B.mp4`). Logs with every command and exit code: `logs/<phase>.txt`.

## 4. Discrepancy, QA, side-by-sides
```bash
cd "$W/takes/bench"
python "$L/discrepancy.py" A1/V.mp4 A2/V.mp4 A3/V.mp4 A4/V.mp4 --from 2.2
python "$L/discrepancy.py" adapterB1/B.mp4 adapterB2/B.mp4 adapterB3/B.mp4 --from 0.1
python "$L/discrepancy.py" B1/V.mp4 B2/V.mp4 B3/V.mp4 --from 2.2
"$L/qa_phase.sh" bench            # qa.py motion/picture on every take + qa.py compare A1 vs B1 --align peak (thresholds unchanged)
"$L/qa_phase.sh" daylight "0,75"
python "$L/sbs.py" "$W/takes/bench/A1" "$W/takes/bench/B1" media bench --labels "A baseline" "B baseline+descent"
python "$L/sbs.py" "$W/takes/bench/A_gameplay" "$W/takes/bench/B_gameplay" media bench_gameplay --labels "A gameplay" "B gameplay" --from 2.2
```

## 5. Hero film (MeteorV4Game TEST COPY, never saved)
```bash
STUDIO_NAME=MeteorV4Game python "$L/install_hero.py" "$SK"
# Play; click Title -> Mage -> Play (Studio MCP user_mouse_input); run prep.luau (HUD moved to RS.QA_HiddenHud, ClockTime 14)
cd "$SK"; STUDIO_NAME=MeteorV4Game python scripts/tools/window.py size 2200 1340; python scripts/tools/rec.py calibrate
"$L/hero_take.sh" hero      "$W/takes/hero/hero"            # all layers
"$L/hero_take.sh" gameplay  "$W/takes/hero/gameplay"
"$L/hero_take.sh" side      "$W/takes/hero/side"
"$L/hero_take.sh" rear      "$W/takes/hero/rear"
"$L/hero_take.sh" elevated  "$W/takes/hero/elevated"
for ly in launch eclipse sky pillar bolts collapse; do "$L/hero_take.sh" hero "$W/takes/hero/$ly" $ly; done
python "$L/assemble_hero.py" "$W/takes/hero" media/hero_left_layers_right.mp4
```

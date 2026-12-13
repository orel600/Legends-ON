# Meteor V4 — skills and native commands actually run

PC work folder: `C:/Orel claude/creative-work/fire-mage/{3d-fx/meteor-v4, meteor-v4}`; copies of sources under this folder.

## blender-3d-modeler (Skill invoked 2026-12-13, model mode)
Interview skipped: the work order answered it (model mode, realistic, game asset for Roblox ≤4k, no showcase renders). Single region (one rock mass), so the lead built it without parallel workers.
- `bridge.py where`, `ping` (Blender 5.3.0), `log start blender/build_log.jsonl`
- `reference ref060_meteor_cut.png --view front --size 2.5` (alpha-cut silhouette of ref 060; the raw crop's dark rock matched the background)
- Wave 1 blockout `calls/w1_nodules.py`: candidate A (12 nodules, seed 7) vs B (10, seed 21). `qa --ref --cheap`: A IoU 0.896, B 0.903; `compare` → A (more, prouder nodules like ref 060; B read as thin plates). checkpoint `w1_A`, `w2_forms`
- Wave 2 forms `calls/w2_fuse_cracks.py` + look material `calls/m_look.py`: join + voxel remesh 0.0135 (145k verts), fissures recessed 8 cm in the valleys between nodules (distance to the 2nd-nearest boulder), craggy sub-chunks, secondary crack web in the shader (warped distance-to-edge, kept near the seams), glow bleed attribute. 4 rounds, `compare` r1/r3 (r3 won: crags, branching cracks instead of turtle-shell cells) and r3/r4 (r4 won: continuous seam network). checkpoints `w2_r3`, `w2_r4`
- Gates: `qa --ref --cheap --craft hard` (hard FAIL kept), `qa --contact --cheap --craft organic` PASS, `style.setup('realistic')`
- Game-ready (game-ready.md): `calls/g1_low.py` (collapse decimate: 560 UV slivers, rejected), `calls/g1c_quad.py` Quadriflow → wrapped on a smoothed proxy (folds 146 → 18 inverted faces), 3,460 tris; core 698 tris inset 5.5 cm
- Bake `calls/g2_bake.py` (Cycles GPU, selected-to-active, 1024): color, normal (OpenGL), rough, emit, crack; `calls/g4_alpha.py` cuts the colour alpha from the crack mask (11 % cut). `calls/g3_wire.py`. Bug found: stale cached images made the low look broken; fixed with reload.
- Final `qa --ref --contact --cheap final --craft organic --engine roblox` PASS; `--craft hard` FAIL (kept, see GATES.md)
- Export `calls/g5_export.py` → `model/FM_MeteorV4.fbx`; `checkpoint save final_model`; `log report`
- tools/visual (branch tools/visual-pipeline): texcheck PASS 4/4, blender_check shell PASS / core WARN, inventory listed
- Upload: `tools/upload_group.py` (Open Cloud, LegendsOn group key) → `model/ids.json`

## vfx-designer (Skill invoked 2026-12-13)
- Mantaflow (Blender 5.3, headless, below-normal priority): `sim/build_sims.py comet|boom 96`, `sim/bake_sim.py` (comet 60 s, boom 98 s after 3 tuning rounds: r1 fire burnt out at the ground / comet no stream; r2 comet streams; r3 boom rising emitter lays the column)
- `sim/render_pass.py fire|smoke` (Cycles GPU), `sim/pack.py` → atlases
- Sprites from the bundled library (`sim/prep_sprites.py`: library → RGBA; glow card drawn in code); group upload `tools/upload_group.py` → `sim/ids_fx.json`
- Studio build (test place copy of the game): `studio/build_assets.luau` (Edit, SurfaceAppearance models), `studio/install.py` (module + StarterPlayerScripts driver; `--hot` in Play), `studio/MeteorV4.luau`
- Film (skill tools, STUDIO_NAME=MeteorV4Game / MeteorV4Baseplate): `window.py show`, `film.py marker`, `rec.py calibrate`, `shoot.py` via `studio/take.sh VIEW OUT [N|n] [LAYER]`; camera pinned by the QA_V5Cam harness (`studio/qa_cam.client.luau`); cast sync = a magenta camera-attached part for 0.1 s, found by `studio/views_sheet.py`
- Takes: t3–t9 iterations, `final/` 6 views, `layers/` 14 isolated layers + hero, `daylight/` V4 + V3, `atlasAB/`, `mobile/`, `capfix/` (all under creative-work/fire-mage/meteor-v4/film)
- Measure: `qa.py motion` + `qa.py picture --hue 0,75` (results in GATES.md 3), `studio/sharp.py` (4×4 vs 8×8 in game), stats sampler in the module (peak particles / lights / frame ms)
- Compare: `studio/compare_sheet.py` (V3 vs V4 vs refs), `qa.py`-style A/B by eye on synced sheets
- Deliver: `studio/assemble_v4.py` → outbox gameplay mp4, 4-angle mp4, hero + layers mp4

## rig-animator
- `anim.py push magerig.json FM5_Meteors.clip.json --set MageRig --no-animsaves` (FM5_Meteors v2 unchanged) into both test places

## Independent art review
- Fresh general-purpose subagent, given only refs 060/067/068 and footage paths: `evidence/art_review_independent.md` (PASS WITH NOTES); one fix applied (smoke cap), see GATES.md 4

## Not used
- cutscene-designer (optional), sfx-designer (no sound at this checkpoint), no paid tools, no Creative Claw, no Meshy/Tripo

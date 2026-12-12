# Meteor V4 — gates (live, updated as work lands)

Branch art/fire-meteor-v4. One line per item: path or number + PASS / FAIL / WARN / NOT TESTED / PENDING.

## 1. Skill execution
- blender-3d-modeler (model mode, lead-only single region): build log `blender/build_log.jsonl`, report `blender/build_log_report.md` (46 steps, 0 failed) — PASS
- vfx-designer: Mantaflow sims `sim/build_sims.py`, `sim/bake_sim.py`, `sim/render_pass.py`, `sim/pack.py` — IN PROGRESS
- rig-animator: FM5_Meteors v2 kept unchanged (no new bake) — PENDING art review of the cast beat
- cutscene-designer: — PENDING

## 2. Technical QA
- Meteor shell tris 3,460 (≤4k) — PASS; Neon core 698 tris; high 290k (bake source only, not shipped)
- Textures 4 × 1024² (colorA RGBA, normal, rough, emit) `model/checks/texcheck.json` — PASS 4/4
- blender_check `model/checks/blender_check.txt`: shell PASS; core WARN (no UVs: solid Neon, intended)
- qa --ref (vs ref 060 cut silhouette) final IoU 0.886 — PASS (`blender/checks/final_ref_front.png`)
- qa --contact — PASS
- qa --cheap final — PASS (note: blob silhouette, intended for a meteor)
- qa --craft organic — PASS
- qa --craft hard — FAIL kept: 63 % soft surface, 1 part per slice. Rationale: the hard gate's fix (flat shards) is the rejected V1–V3 Voronoi look (PLAN D1); a natural rock aggregate is judged on the organic gate. Flagged for the art review.
- A/B gates: blockout A vs B `blender/checks/w1_pair_front.png` (A won); forms r1 vs r3 vs r4 (`w2_pair_*`, r4 won); high vs low vs ref `final_hi_low_ref060.png`
- vfx qa.py motion / picture — NOT TESTED yet
- Atlas sharpness 8x8 vs 4x4 in game — NOT TESTED yet

## 3. Independent art review — NOT TESTED yet

## 4. Studio footage (gameplay, front, rear, side, elevated, trajectory-aligned; hero left + labelled layers right) — NOT TESTED yet

## 5. Lighting: game lighting + daylight, no darkening — NOT TESTED yet

## 6. Mobile: peak particles ≤60, lights ≤2, frame time (PC, emulation labelled) — NOT TESTED yet

## 7. Staff-to-sky launch preserved — PENDING

## 8. Sources committed and pushed
- V1–V3 archive: branch art/fire-meteor-v3-archive d965439d — PASS
- V4 model sources, bake, sims, upload tool: this branch — PASS (see git log)

## Asset ids (LegendsOn group, `model/ids.json`)
Model 116698742200775 (Shell mesh 74794014820128, Core mesh 125134554487226); colorA 119296388473050, normal 132180523539239, rough 117862260272235, emit 138759693606326.

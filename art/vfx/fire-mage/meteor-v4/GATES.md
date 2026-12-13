# Meteor V4 — gates

Branch art/fire-meteor-v4. One line per item: evidence path or number, then PASS / FAIL / WARN / NOT TESTED / NOT USED.
Scope: one representative meteor (no barrage, no sound). Test places only (`creative-work/fire-mage/meteor-v4/MeteorV4Game.rbxl`,
a local copy of the game place, and `MeteorV4Baseplate.rbxl`). Nothing published, real saves untouched (Studio Play memory mode).
Policy 09 ("no V4 until Orel approves a revised approach"): Orel approved the hybrid method for ONE representative meteor on 2026-12-12 23:24 UTC (project thread). The build ran on MAX's work order before that message reached this PC; nothing was redone after it.

## 1. Skill execution (details and commands: SKILLS_RUN.md)
- blender-3d-modeler: `blender/build_log.jsonl`, `blender/build_log_report.md` (46 steps, 0 failed) — PASS
- vfx-designer: Mantaflow sims → atlases (`sim/`), Studio build `studio/MeteorV4.luau`, film/measure tools (window/film/rec/shoot, qa.py) — PASS
- rig-animator: FM5_Meteors v2 pushed unchanged onto MageRig (`anim.py push … --no-animsaves`), no new animation — PASS (kept)
- cutscene-designer: optional per the order; not used (no camera push, no kick) — NOT USED
- sfx-designer: out of scope (no sound at this checkpoint) — NOT USED

## 2. Model / textures
- Shell 3,460 tris (≤4k) + Neon core 698 — PASS
- Textures 4 × 1024² `model/checks/texcheck.json` — PASS 4/4
- blender_check: shell PASS; core WARN (no UVs: solid Neon, intended)
- qa --ref vs ref 060 IoU 0.886; --contact PASS; --cheap final PASS; --craft organic PASS
- qa --craft hard — FAIL kept (63 % soft, 1 part per slice); rock aggregate judged on the organic gate (PLAN D1)
- Shell+core vs Overlay A/B, game lighting, real Mage, gameplay distance: shell+core wins `evidence/ab_gameplay_A-left_B-right.jpg`, `evidence/ab_town_close_A-left_B-right.jpg` — PASS
- Size: meteor 8.4 studs across vs Mage ~5.5 studs = 1.5× — PASS (1.3–1.6× asked)
- FX textures: 7 atlases (4×4/8×8 @1024) + 9 sprites ≤1024², LegendsOn group uploads `sim/ids_fx.json` — PASS

## 3. vfx-designer qa.py (`evidence/qa/qa_py.txt`, motion curves `evidence/qa/*_motion.png`)
- motion, final game take: FAIL kept — "still > 0.25 s" at 1.93, 4.45, 5.37, 5.98, 8.33 s of the full clip; 36 % repeated frames (the recorder dropped frames). Stills after +3 s are the crater/flames holding while the cap fades.
- picture, final game take: FAIL kept — near-black 21 % (limit 30 %; the arena is daylit grass, the limit is calibrated for dark stages; not darkened on purpose), effect saturation 0.71 (limit 0.48; hue 0–75 may also count the yellow-green grass: unverified), white of effect 1 %, coverage 24 %, no white-out
- picture, daylight baseplate: FAIL kept — near-black 1 %, effect saturation 0.15 (drained, limit 0.2)

## 4. Independent art review — PASS WITH NOTES (`evidence/art_review_independent.md`)
Fresh subagent, given only refs 060/067/068 and the footage. Worst problem: smoke cap read as a beige box with a flat bottom.
- One fix applied (smallest component, once): cap emitter → soft library smoke puffs, 4 particles, raised 6 studs, upward cone,
  grey-brown cooling to mid grey; sparks 12 → 9 to stay in budget. Verified `evidence/qa/capfix_daylight_side_gameplay.jpg` — PASS
- Not fixed (one fix only): launch reads as a small pale pill; descent flame is one smooth ellipse (no tongues, no dark smoke);
  white trail puffs; flash is a white dome; column cream-white and, in the gameplay camera at about +2.2 s, shows straight
  vertical/bottom edges (Mantaflow domain walls clip the sim; `evidence/qa/column_box_edge_hero_frame.jpg`); crater decal reads
  as an asterisk from above; weak anticipation; 1 s empty sky between launch and entry — open deficiencies

## 5. Footage (outbox `C:\Orel claude\outbox\meteor-v4\`)
- Views gameplay, front, rear, side, elevated, trajectory-aligned, frame-synced (magenta sync part): `evidence/views_final_game_lighting.jpg` — PASS
- Hero left + 14 native layers labelled right `meteor_v4_hero_layers.mp4`; per-layer sheet `evidence/layers_sheet_game_lighting.jpg` — PASS
  (12 layer passes were filmed before the cap fix; cap and sparks were re-filmed after it)
- Flipbook depth: gameplay/rear read; side reads as a flat-ended pill; trajectory-aligned shows the head-on radial layer, no sense of a trail going away — WARN
- V3 vs V4 vs refs `evidence/meteor_V3_vs_V4_vs_refs.jpg` (same daylight cameras; V3 from the archive branch) — PASS (made)

## 6. Lighting
- Game lighting: Stage1Arena at runtime (Brightness 2.80, Exposure 0.10, game Atmosphere/Bloom/Grade), ClockTime pinned to 14 for repeatable takes — PASS
- Daylight baseplate: ClockTime 14, Brightness 2, Exposure 0, Mage = workspace.MageRig — PASS
- No darkening, no grading added — PASS

## 7. Mobile / performance (Studio on PC; numbers are not phone hardware)
- Peak particles 60 (estimate from emitter config at run time; Roblox has no live counter) at +2.63 s — PASS (≤60, at the limit)
- Peak lights 2 — PASS (≤2)
- Max frame 18.6 ms on the PC; phone emulation (iphone_17_pro, 750×381) framing `evidence/qa/mobile_*.jpg`: 60 particles, 2 lights, 18.5 ms — emulation only, real phone NOT TESTED

## 8. Rig / launch
- Real game Mage (class select → Mage: SwappedVisual body, armour, Crystal Staff, R15) plays FM5_Meteors; staff crystal gather + fireball from the crystal skyward — PASS
- Atlas sharpness in game 4×4 (256 px) vs 8×8 (128 px), side view, same cast: sharpness 7.16 vs 7.21, flicker 12.88 vs 12.52 — no measurable difference; 4×4 kept (fewer frames to pop) `evidence/qa/atlas_*` — PASS

## 9. Sources committed and pushed
- V1–V3 archive: branch art/fire-meteor-v3-archive d965439d — PASS
- V4 model, bake, sims, atlases, sprites, Studio module/driver/tools, evidence: this branch — PASS (see git log)

## Asset ids (LegendsOn group)
Model 116698742200775 (shell mesh 74794014820128, core 125134554487226); colorA 119296388473050, normal 132180523539239, rough
117862260272235, emit 138759693606326. FX: `sim/ids_fx.json` (used: comet_fire_4x4 79264087072385, comet_fire_8x8 103419366475630,
boom_fire v2 107116766192247, glow 118017412808299, crater 70645337302237, scorch 108342422445529, shockwave 86819384644750,
dust 85845312348579, embers 116391176531731, flash 71512258659190, sparks 98059581375332, smoke puffs 140470566964091;
boom_smoke v2 108436633041196 no longer used after the cap fix).

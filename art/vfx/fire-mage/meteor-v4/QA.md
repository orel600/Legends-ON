# Meteor V4 — technical QA (policy 07 format: PASS / FAIL / WARN, failed metric kept)

Test place: `creative-work/fire-mage/meteor-v4/MeteorV4Game.rbxl` (a local copy of the game place, Studio Play, memory-mode save:
nothing is written to any real save). Hero: the game's own Mage (class select → Mage: SwappedVisual MageBody, armour, Crystal
Staff, R15). Scene: the game's Stage1Arena room at runtime lighting (Lighting.Brightness 2.80, ExposureCompensation 0.10,
the game's own Atmosphere / Bloom / Grade / SunRays), ClockTime pinned to 14 for repeatable takes (the game cycles day/night).
No darkening, no grading added.

Filled in as the checks run; numbers are from the files named.

## Model (blender-3d-modeler)
| Check | Result | Evidence |
|---|---|---|
| Shell tris ≤ 4k | PASS 3,460 | `blender/build_log_report.md` |
| Textures (4 × 1024²) | PASS 4/4 | `model/checks/texcheck.json` |
| qa --ref vs ref 060 | PASS IoU 0.886 | `blender/checks/final_ref_front.png` |
| qa --craft organic | PASS | build log |
| qa --craft hard | FAIL kept (63 % soft, 1 part per slice) | see GATES.md rationale |
| Shell+core vs Overlay A/B (game lighting, gameplay distance) | shell+core kept | `evidence/ab_gameplay_A-left_B-right.jpg`, `evidence/ab_town_close_A-left_B-right.jpg` |

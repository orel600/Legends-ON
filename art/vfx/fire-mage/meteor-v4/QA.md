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

## Studio prototype (vfx-designer; full list in GATES.md)
| Check | Result | Evidence |
|---|---|---|
| Peak particles ≤ 60 | PASS 60 (run-time estimate) | stats sampler, GATES 7 |
| Peak lights ≤ 2 | PASS 2 | GATES 7 |
| Max frame (Studio PC) | 18.6 ms (not phone hardware) | GATES 7 |
| Phone emulation iphone_17_pro | framing OK, same numbers; real phone NOT TESTED | `evidence/qa/mobile_*` |
| qa.py motion (final game take) | FAIL kept: stills > 0.25 s, 36 % dropped frames | `evidence/qa/qa_py.txt` |
| qa.py picture (final game take) | FAIL kept: near-black 21 % (<30), saturation 0.71 (>0.48) | `evidence/qa/qa_py.txt` |
| qa.py picture (daylight) | FAIL kept: near-black 1 %, saturation 0.15 (<0.2) | `evidence/qa/qa_py.txt` |
| Atlas 4×4 vs 8×8 in game | no difference (7.16 vs 7.21 sharpness) | `evidence/qa/atlas_sharpness.json` |
| StyLua + Selene on studio/*.luau | PASS 0 errors / 0 warnings | run before each commit |
| Independent art review | PASS WITH NOTES, one fix applied | `evidence/art_review_independent.md` |

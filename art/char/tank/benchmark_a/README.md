# Tank Benchmark A (ARI, 2026-12-05)

Spec: `docs/concept/tank-visual-v2.md` (DANA, option A: "a black wall with purple cracks"). Fix list from QUINN's BEFORE take
(`/mnt/project-files/side-by-side/tank-visual/QA_Tank_BEFORE.md`): forearms dominate, shells true black, chest not a flat
violet panel, no skin V at the neck/chest, dark chain (BOB), rod checker KEPT (Orel's pick 16.11, not touched here).
Production files are untouched; everything is new, next to them.

## Body (assets/char/tank/benchmark_a/)

| File | What |
| --- | --- |
| `char_tank_rig_benchA.fbx` | The production `char_tank_rig.fbx` with only its UVs and texture swapped: same 17 bones (head/tail drift 0.0), same weights, same 5,717 verts. Upload as the group model **TankRigBenchA** (bone names unchanged). |
| `char_tank_static_benchA.fbx` | The original static (same verts and order) with the clean UVs. Source for a future rig rebuild. |
| `tank_color.png` | ColorMap 1024: void-black shells, undersuit #1E1530 over every bare patch except the face and the hands, purple bands as mid #3A2266 with a thin #C06BFF core line (chest, legs, forearms; none on the shoulders/upper arms or the head), painted eyes. |
| `tank_roughness.png`, `tank_metalness.png` | Shell 0.4 / 0.7, undersuit 0.85 / 0, bands 0.8 / 0, skin 0.62 / 0, glow lines 0.5 / 0. |
| `tank_emissive_mask.png` | EmissiveMaskContent: the #C06BFF lines only (1.2 % of the used texture). |

Value bands on the map: dark 75 %, mid 23 %, glow 1.2 % (DANA wants dark 60-70: QUINN's T1.3 decides in game; the fallback is a lighter undersuit #2A1D45).

Pipeline (Blender 5.3 headless + tools-lab venv):
1. `reuv2.py <static> <rig> <out>`: the Tripo static is a UV-split soup (~2,500 islands); it is welded for the analysis, faces grouped by body part x 6 axes, planar-projected, packed (58 regions), old colours baked across.
2. `export_uvregions.py`, then `tank_paint.py <clean.png> <regions.json> <out>`: material classes and the four maps.
3. `face_island.py` + `paint_eyes.py ... 1.475 0.043 1.42 1.56`: hand-placed eyes (white, iris, pupil, lid).
4. `export_static.py` (UVs back per face corner onto the unchanged mesh), `rig_copy.py` (the same onto the production rig, bones verified), `render_tank.py` (artist previews in `renders/`; acceptance is in game).

## Armour set ClaudeV2 (assets/char/tank/armor_claude_v2/, script art/char/tank/armor_claude_v2/claude_v2.py)

A retint of the 4k Claude set (same 18 pieces, pivots and mounts, 3,982 tris): new palette (glow at cell 0, red and cyan away from it, every face snapped to one cell), shells #141018, bands #3A2266, the old violet chest panel #221838, glow lines #C06BFF only on Chest / Forearms / Thigh / Knee / Shin, shoulder domes (ShoulderCap) and sleeves plain dark (no bands, no glow), one cyan #4DE8FF chest rune, three solid red #B0122A runes (chest, each forearm) with a shell gap to any glow, Forearms x1.15 in X and Z about the elbow. `renders/check_front.png`, `check_back.png`: Workbench with backface culling. Known: the forearm and back pieces show the 4k rebake's single-layer inner faces through their gaps (same geometry as the live set).

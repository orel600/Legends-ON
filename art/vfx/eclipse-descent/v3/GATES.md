# Eclipse Descent layer v3 (native assets): gates (2026-12-13)

Status: **STOPPED FOR VISUAL APPROVAL.** I rebuilt the layer from vfx-designer native assets and implementations, as
ordered. The technical work is done. The independent art review is **NOT DONE**: I built this, so I can't approve it.
Mobile is **NOT TESTED**. v1 (`../`) and v2 (`../v2/`) are untouched history.

## Integrity
| Gate | Verdict | Evidence |
|---|---|---|
| Original vfx-designer package unchanged (SHA-256, 332 files) | PASS | `logs/original_skill_sha256_before.txt` = `..._after.txt` (empty diff; also equal to v2's) |
| Scratch copy differs only by generated sprite data + calibration | PASS | `logs/scratch_vs_original_diff.txt`: only `SpriteDataLibInkdescent{,1-5}.luau` and `viewport*.json`, all "Only in scratch" |
| Kit's own ink sprite data untouched | PASS | the ordered `ink` import deleted it (preflight F1); restored byte for byte from the shipped files; `diff -rq` shows no changed file |
| Eclipse impact code, assets, params, timing untouched | PASS | kit luau byte-identical; the layer never calls impact/aftershock/cool; the hero harness passes the kit's own numbers (radius 5.2, +0.27/+0.57, cool 3.4) |
| No gameplay / Legends ON code changes | PASS | the hero harness lives only in the unsaved MeteorV4Game test copy (Play stopped, not saved) |
| No credits, uploads, audio, custom textures, LIVE, place saves | PASS | none. Place1, Place2 and MeteorV4Game are left unsaved |
| No redrawn lightning / no procedural zigzag | PASS | `Fx.crackle`, Bezier strands and every code-drawn bolt are removed; grep of `EclipseDescentLayer.luau` finds no `crackle` call; all lightning is library art |
| Layer reversible | PASS | `EclipseDescent.Enabled`; `install_layer.py --remove` |
| Nothing alive after contact | PASS | `AliveAtHit035=0`, `AliveAtHit060=0` on all 12 bench/daylight B takes (`logs/bench.txt`, `logs/daylight.txt`) |

## Native assets actually used (all 8 priority pieces)
| Piece | Where in v3 | Implementation |
|---|---|---|
| Fx3 pillar mesh (`MeshData` "pillar") | ink tube + crimson glow tube, sky end to ground on the track | `Mesh.bake` / `Flip:spawn` / `Play:frame`, Fx3 streak + scroll terms (adapted: palette, envelope, placement; SOURCE.md "Fx3.pillar evaluation") |
| fire_column | the pillar's core (stretched Beam) | Fire.pillar Beam pattern |
| beam_flame | flame inside the pillar, scrolling to the ground | Beam, Wrap |
| beam_helix | two ribbons twisting round the pillar | Beam, Wrap |
| beam_lightning | 3 ribbons re-struck round the pillar | Beam, torn transparency (Fire.wipe pattern) |
| bolts | bolts in the pillar's volume; ground bolts after contact | ParticleEmitter, 2x2 random |
| bolt_forks | small forks in the volume; on the ground | ParticleEmitter, 4x4 random |
| arcs | round the falling sun; in the sky cloud | ParticleEmitter, 2x2 random |
| strike_sheet | one strike down the lower pillar before contact | ParticleEmitter, 4x4 one-shot, turned to the track |
| (kit) ink_dark_smoke_sheet | sky-end cloud | `Eclipse.emitter`, unmodified |

Temperature progression (Dark Fire): every library piece is neutral grey (the ink ramp). Colour comes from the emitter
or beam colour over life: white-hot for the first 5-12 % of a bolt's life (ribbons only on their first strike), then
ember, crimson, deep crimson, ink.

## Contact-frame proof (60 fps, re-detected in each finished side-by-side; `media/sync_*.txt`)
| SBS | source contact A / B | white-peak offset A / B | output contact left / right |
|---|---|---|---|
| bench (side), A2 vs B1 | 155 / 155 | +1 / +3 | 155 / 155 ALIGNED |
| bench gameplay | 134 / 133 | +3 / +2 | 133 / 133 ALIGNED |
| bench rear | 134 / 135 | +3 / +3 | 134 / 134 ALIGNED |
| bench elevated | 135 / 135 | +2 / +2 | 135 / 135 ALIGNED |
| daylight (side), A1 vs B2 | 134 / 134 | +3 / +3 | 134 / 134 ALIGNED |
| daylight gameplay | 135 / 134 | +2 / +4 | 134 / 134 ALIGNED |
| daylight rear | 135 / 135 | +3 / +2 | 135 / 135 ALIGNED |
| daylight elevated | 134 / 136 | +3 / +2 | 134 / 134 ALIGNED |
| hero gameplay (in game, layer off / on) | 114 / 115 | +2 / +2 | 114 / 114 ALIGNED |
| hero close-up (in game, layer off / on) | 117 / 116 | +1 / +2 | 116 / 116 ALIGNED |

Contact frames, three takes each (`discrepancy.py`): bench A 153/155/155, B 155/155/154; daylight A 134/134/133,
B 135/134/134. B falls inside A's spread, so the layer does not move the impact. The sbs.py used is the fixed one (v2).

## Technical QA (skill `qa.py`, thresholds unchanged; `qa/qa_*.txt`, `sheets/*_qa_compare_*.jpg`)
| Check | A (kit) | B (kit + v3) | Read |
|---|---|---|---|
| Bench picture | FAIL: near-black 21-22 %, white 61-69 %, sat 0.47-0.50 | FAIL on B1/B3 (near-black 19-20 %, white 57-58 %); **B2 PASS** (near-black 65 %, white 0 %) | Same failure classes as A, from the kit's B/W contact frame. B's whites are lower |
| Bench motion | A1/A2 WARN | B1/B2 PASS; B3 FAIL (still at 0.23 s, before the move); B/A gameplay both FAIL (end-of-take still 5.7 s) | stills are outside the effect |
| Daylight picture (hue 0,75) | FAIL: near-black 2 %, white 8-12 % | FAIL: near-black 1-2 %, **white 33-51 %** | **Finding, against B:** in daylight B has more white at the peak frame than A. The peak frames differ (A 2.32 s, B 2.28-2.32 s, just after contact). Likely causes: the strike and the ground bolts (white-hot start, LightEmission 0.25-0.4) right at contact, and library bolt cores reading near-white on a bright sky. Not fixed in this cycle |
| Daylight motion | PASS | PASS (B1-B3, gameplay); B_rear FAIL (still at 3.50 s, quiet cooling) | |
| Game picture, gameplay cam (hue 0,75) | FAIL: near-black 21 %, white 20 %, sat 0.68 | FAIL: near-black 20 %, white 34 %, sat 0.68 | The same white finding as daylight: +14 points. The 0.68 saturation is the scene (sky and grass) |
| Game motion | FAIL (static camera) | FAIL (static camera) | as v1/v2 |

## Perf (PC only): `perf/perf.md`
Mean frame time 16.67 ms (60 fps cap) for A and B. B's worst frames, 18.41-19.15 ms, fall inside A's range,
18.05-19.10 ms. v2's first-take hitch is gone (bakes at load). Per cast: 8 emitters, 6 beams, 2 lights, 2 mesh-flip
copies, about 36 peak particles.

## My own art read for the independent reviewer (not approval)
1. **Pillar:** it reads as one dark column from the sky to the ground on the track, and the sun falls inside it in
   every view (bench side, daylight, in game). In game daylight it is a dark translucent column with crimson fire
   inside. Weakness: it is the Fx3 mesh, a smooth cylinder, so its edges are straight and even. Through the ink it can
   look like smoked glass more than torn ink. In the in-game hero view the sky end is out of frame, so "from the sky"
   reads as a column above the sun.
2. **Lightning:** all library art. At gameplay scale it reads crimson in the dark bench. In daylight the bolt cores go
   near-white on the bright sky (see the QA finding), and the isolated in-game "lightning" pass is thin and faint.
3. **Collapse:** the sky end chases the sun into the landing point. The strike and the ground bolts land under the kit's
   impact, which stays the dominant event.
4. **Gameplay camera (behind the caster):** the track runs away from the camera, so the pillar is seen end-on, overlaps
   the sun and reads small.

## Footage (`media/`)
- `sbs_bench_fullspeed.mp4`, `sbs_daylight_fullspeed.mp4`: A | B at the normal camera, contact counters on both halves (+ `_slow40`, `pairs_*.jpg`, `sync_*.txt`)
- `sbs_{bench,daylight}_{gameplay,rear,elevated}_*`: the extra angles
- `hero_left_layers_right.mp4` (+ `_sheet.jpg`): the real Fire Mage in the MeteorV4Game test copy (staff-to-sky launch kept) on the left; labelled isolated layers on the right (launch, Eclipse, sky, pillar, lightning, collapse)
- `hero_4angles.mp4`, `hero_gameplay_camera.mp4`, `sbs_hero_gameplay_*`, `sbs_hero_closeup_*` (in game, layer off | on)

## Not done / limits
- Independent visual review (required before any expansion), and mobile qualification.
- The daylight/in-game white increase (above) is open.
- eclipse-adapt adapter takes were not re-filmed (NB=0); the adapter is unchanged.
- In the hero film the layer labels are long and get cut off at the panel edge.
- Pre-final takes (before I darkened the pillar for daylight) are kept locally under `scratch/eclipse-descent-v3/takes/old_prefinal` and `takes/herodev`. They are not evidence.

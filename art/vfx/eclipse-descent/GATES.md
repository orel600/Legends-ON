# Eclipse Descent: gates (2026-12-13)

Status: **STOPPED AT VISUAL APPROVAL.** Technical work is done. Independent art review: **NOT DONE** (I built the
layer, so I can't approve it). Mobile: **NOT TESTED.**

## Integrity
| Gate | Verdict | Evidence |
|---|---|---|
| Original vfx-designer package unchanged (SHA-256, 332 files) | PASS | `logs/original_skill_sha256_before.txt` = `..._after.txt` |
| Scratch copy differs only by our generated data + runtime files | PASS | `logs/scratch_vs_original_diff.txt`: SpriteDataLibDescent{,1-4}.luau, viewport*.json |
| Eclipse impact code / assets / parameters / timing untouched | PASS | the layer is a separate module + driver; kit luau files are byte-identical to the original (diff above) |
| No Legends ON code changes | PASS | hero harness lives only in the unsaved MeteorV4Game test copy (RS.EclipseDescentKit, RS.EclipseDescent, SPS.EclipseDescentHero); nothing committed under the game source |
| No uploads, credits, audio, LIVE, barrage, place saves | PASS | none made; Place1/Place2/MeteorV4Game left unsaved; no reward commands run on the real save |
| Layer reversible | PASS | `EclipseDescent.Enabled` toggle; `install_layer.py --remove` |

## A/B discrepancy from eclipse-adapt (Step 2)
**Resolved: it's take-to-take variance of the unmodified kit, not an adapter defect.**
- B/W ink frames, unmodified kit A1–A4: [4, 3, 4, 4]. Adapter: [3, 4, 4]. Kit + layer: [4, 4, 4].
  Cause: `Eclipse.inkFrames` schedules its end with `task.delay(frames/60)` (Eclipse.luau line 539). That isn't
  frame-locked, so 3/60 s falls on either side of a render-frame boundary and gives 3 or 4 frames.
- Tower brightness at contact +12..16 f: unmodified kit 0.399–0.428 (mean 0.418). Adapter 0.404–0.446. Layer
  0.388–0.426. The ranges overlap; random particle lifetimes and flipbook start frames explain the spread.
- Daylight: the B/W frames don't register at all in the template (bw_total 0 for both A and B). The ink frames show
  in the dark benchmark only.

## Technical QA (qa.py, thresholds unchanged)
| Check | A (kit) | B (kit + layer) | Read |
|---|---|---|---|
| Bench picture A1 vs B1-3 | FAIL: near-black 23%, white 72%, sat 0.49 | FAIL: near-black 20–25%, white 61–71%, sat 0.47–0.48 | The same failures on A: they come from the kit's designed B/W contact frame, not the layer. B is no worse on any metric. |
| Bench motion | A1 FAIL (end-of-take still, 6.13 s) | B1/B2 PASS, B3 FAIL (still before the cast, 0.23 s) | stills are outside the effect |
| Daylight picture | FAIL: near-black 0%, white 61% | FAIL: near-black 2–4%, white 0–30% | a bright template can't reach the 30% near-black rule; B whites are lower |
| Daylight motion | PASS | PASS (3/3); B_rear FAIL at 3.47 s | |
| Game (MeteorV4Game) picture, gameplay cam | FAIL: white 32%, sat 0.68 | FAIL: white 35%, sat 0.68 | same profile; the 0.68 saturation is the game scene (sky/grass inside hue 0-75 band), equal in A |
| Game motion | FAIL (static daylight frames) | FAIL (same) | the static-camera daylight shot has long still stretches in both |
| qa.py compare A1 vs B1 --align peak | sheets written | | `sheets/*_qa_compare_*.jpg`; the A-or-B verdict is for the independent reviewer |

Verdict: **B doesn't weaken A by any measured metric.** Every picture FAIL also appears on the unmodified kit.

## Perf (PC only)
See `perf/perf.md`. The layer adds 18 emitters, 10 beams, 5 lights, ~50 crackles and 15 parts per cast, with a live
particle estimate peak of ~23. Frame time stays at the 16.67 ms vsync cap. There's one 28.9 ms first-use hitch per
place. No mobile claim.

## Art notes for the independent reviewer (my own read; this is not approval)
1. **Gameplay camera (game, daylight):** the layer reads as crimson/ink veins wrapped around the falling meteor,
   plus forked bolts down to the landing point. The meteor stays clearly visible and the Eclipse impact stays dominant.
2. **The column doesn't read as a column from most angles.** The pillar is anchored above the landing point
   (`K = G + up*24..30`), but the meteor comes in on a diagonal. From the side and benchmark views the dark strands
   sit beside the meteor's path instead of being torn by it. Fix if wanted: anchor the column on the meteor's own
   path (sun position → G line) instead of G + up.
3. **Daylight colour:** the ink element's black smoke turns navy blue against a bright sky. The unmodified kit's own
   ink rays do the same in A, so the layer inherits it. Dark Fire primary holds only in darker light.
4. **Lightning brightness:** in the dark benchmark the bolts stay crimson/ember. In daylight the thin forks read
   pale (white/peach) for longer than "brief white-hot", so they risk looking like uniform lines.
5. **B/W ink frames whiten our crimson lightning** in the benchmark place. That's the kit's designed frame.
6. **Hero view:** the sun is born 62 studs above the staff, so a camera that keeps the hero large can't hold the
   whole sky arc. The full arc is in the side/rear/elevated angles.

## Footage
- `media/sbs_bench_fullspeed.mp4`, `media/sbs_daylight_fullspeed.mp4`: A | B full speed, yuv420p (+ slow40, pairs)
- `media/sbs_bench_{gameplay,rear,elevated}_*`, `media/sbs_daylight_{gameplay,rear,elevated}_*`: extra angles
  (the skill's own side view "eclipse" is the main A1/B1 pair)
- `media/hero_left_layers_right.mp4`: real Fire Mage (armour, Crystal Staff, FM5_Meteors clip, staff-to-sky
  launch from MeteorV4 unchanged) left; labelled isolated layers right (launch, Eclipse, sky, pillar, bolts, collapse);
  game lighting (Brightness 2.8, Exposure 0.1, ClockTime 14)
- `media/hero_4angles.mp4`: gameplay, side, rear, elevated. `media/hero_gameplay_camera.mp4`: ordinary gameplay take
- `media/sbs_hero_gameplay_*`: in-game A (layer off) | B (layer on), gameplay camera

## Not done / limits
- Independent visual review (required before any expansion).
- Mobile qualification.
- The first side camera (x+62) sat inside Stage1Arena Room1.Wall and filmed black. I moved it to x+46 and re-shot it.

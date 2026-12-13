# Eclipse Descent layer v2: gates (2026-12-13)

Status: **STOPPED FOR REVIEW.** This is one bounded revision of the v1 layer. It answers the four findings of the v1
independent review. Technical work is done. Independent art review: **NOT DONE**; I built it, so I can't approve it.
Mobile: **NOT TESTED.** v1 outputs (`art/vfx/eclipse-descent/*` outside `v2/`) are untouched history.

## Integrity
| Gate | Verdict | Evidence |
|---|---|---|
| Original vfx-designer package unchanged (SHA-256, 332 files) | PASS | `logs/original_skill_sha256_before.txt` = `logs/original_skill_sha256_after.txt` (empty diff) |
| Scratch copy differs only by generated data + calibration | PASS | `logs/scratch_vs_original_diff.txt`: only SpriteDataLibDescent{,1-4}.luau and viewport*.json, all "Only in scratch"; no file changed |
| Eclipse impact code, assets, params, timing untouched | PASS | The layer is a separate module and driver; the kit luau is byte-identical (diff above); kit beats unchanged (fall 2.05, hit 2.35) |
| No gameplay / Legends ON code changes | PASS | The hero harness lives only in the unsaved MeteorV4Game test copy; Play stopped, nothing saved |
| No uploads, credits, audio, LIVE, barrage, place saves | PASS | None made. Place1, Place2 and MeteorV4Game left unsaved |
| Layer reversible | PASS | `EclipseDescent.Enabled`; `install_layer.py --remove` |

## The four review findings: what changed, and the proof
| # | Finding (v1 review) | v2 change | Proof |
|---|---|---|---|
| 1 | No column, only wisps beside the meteor | The column is built on the meteor's real track, from the sky root S (14 studs above the sun's start, leaning 15% toward G) through the measured sun position to G. It has 7 torn seam/twin strand pairs as curved Bezier beams that follow the arc, with radius 0.45-1.25 x sun radius, plus holes (3-4 opaque pieces per strand), a wake smoke box along the track, and a sky cloud with 5 branching bolts above the path. No cylinders or parts. | `media/sbs_*` from -36 f to 0 f; `media/pairs_*.jpg`; hero panel "4 descent - dark column on the track" |
| 2 | Lightning thin, white/peach, white ticks around the hero | Native `Fx.crackle` is graded per bolt: one gradient (ember to crimson, or crimson to dark crimson), taper w0 0.38-0.55 to w1, LightEmission 0.2, and a dark crimson-to-soot twin per segment for body. Branching is 2-4 forks re-hung on the main bolt, plus sub-forks. Bundled `bolts` / `bolt_forks` art is emitted once per bolt (normal blend). White-hot is one leader only, life 0.05 s. The scattered rate emitters behind the white ticks are removed. | pairs -9..0 f; hero panel 5 |
| 3 | Collapse too small | At hit-0.12 s, all strands are pulled into G (sky ends outExpo, sun ends outCubic). Three collapse bolts run from the sky root into G at 0 / 35 / 75 ms. Seven ground discharge bolts (13-21 studs) and a crackle-decal flash (6 to 30 studs, 0.24 s) follow. The Eclipse impact is untouched and stays the dominant white/orange event. | pairs 0 / +3 / +8 f (red ground cracks under the kit impact); hero panel 6 |
| 4 | B peaked about 1 frame after A; stray crescent | **Sync:** the cause was in v1's sbs.py, not the layer. With `pre` 2.6 s > contact (~2.58 s), both cuts clamped to 0, so the halves were aligned by take start. Fixed: `pre = min(pre, ca, cb)`, and each half is cut at its own contact. Each half gets a burnt-in "contact N f" counter, and each output is checked by re-detecting the contact in both halves (table below). **Crescent:** probed in Place2 on v1. The only layer instance alive after contact+0.5 s was `DescentSky`, whose crimson-born smoke lived to contact+1.0 s and drifted off the fireball. In v2 all sky/wake emitters go to Rate 0 + fade at collapse and are destroyed; the driver counts live layer instances. | `AliveAtHit035=0`, `AliveAtHit060=0` on every B take (`logs/bench.txt`, `logs/daylight.txt`); `media/sync_*.txt` |

### Contact-frame proof (60 fps, re-detected in the finished side-by-side; `media/sync_*.txt`)
| SBS | source contact A / B | white-peak offset A / B | output contact left / right |
|---|---|---|---|
| bench (side), A3 vs B1 | 155 / 154 | +3 / +3 | 154 / 154 ALIGNED |
| bench gameplay | 134 / 135 | +3 / +3 | 134 / 134 ALIGNED |
| bench rear | 135 / 135 | +3 / +2 | 135 / 135 ALIGNED |
| bench elevated | 136 / 136 | +2 / +2 | 136 / 136 ALIGNED |
| daylight (side), A1 vs B2 | 134 / 134 | +4 / +3 | 134 / 134 ALIGNED |
| daylight gameplay | 134 / 134 | +2 / +3 | 134 / 134 ALIGNED |
| daylight rear | 135 / 134 | +4 / +3 | 134 / 134 ALIGNED |
| daylight elevated | 134 / 135 | +2 / +2 | 134 / 134 ALIGNED |
| hero gameplay (in game, layer off / on) | 114 / 116 | +2 / +1 | 114 / 114 ALIGNED |
| hero close-up (in game, layer off / on) | 116 / 116 | +2 / +2 | 116 / 116 ALIGNED |

Contact = the first frame whose mean luminance jumps by more than 0.02 after `--from`. Source contacts differ by 0-2
frames take to take, and the white peak lands +1 to +4 frames after contact in both A and B. That is the kit's own
variance (`Eclipse.inkFrames` uses `task.delay`; v1 GATES.md step 2). The layer does not move the impact: kit beats are
unchanged, and B's contact frames fall inside A's spread (bench A 153-155, B 154-155; daylight A 133-134, B 133-134).
The "contact +0 f" pair in `pairs_daylight.jpg` shows A one frame before visible onset and B at onset. That is
sub-frame onset jitter; the +3 f peak frames match.
The output check first reported two mismatches (27 and 41 frames). They came from the checker itself: it started searching at 1.5 s and
caught A's pre-contact launch flash. It now searches from the same source moment as the source measurement. All 10 outputs were re-rendered and are ALIGNED.

## Technical QA (skill's qa.py, thresholds unchanged; `qa/qa_*.txt`, `sheets/*_qa_compare_*.jpg`)
| Check | A (kit) | B (kit + layer v2) | Read |
|---|---|---|---|
| Bench picture | FAIL: near-black 20-22%, white 55-64%, sat 0.49-0.50 | FAIL: near-black 24-26%, white 67-69% | Same failure classes on A. They come from the kit's designed B/W contact frame. B is darker overall (near-black up) and has no saturation FAIL |
| Bench motion | A3 WARN, A1 FAIL (stills at 0.22 s / 6.23 s, outside the effect) | B1-B3 PASS; B_gameplay FAIL (end-of-take still 5.88 s, A_gameplay the same) | Stills are outside the effect |
| Daylight picture (hue 0,75) | FAIL: near-black 1%, white 58% | FAIL: near-black 0-2%; white 41% (B2) or not failing (B1, B3) | A bright template can't reach the 30% near-black rule; B's whites are lower |
| Daylight motion | PASS | PASS (B1-B3, gameplay); B_rear FAIL (still at 3.37 s) | |
| Game picture, gameplay cam (hue 0,75) | FAIL: near-black 20%, sat 0.68 | FAIL: near-black 23%, sat 0.68 | Same profile; the 0.68 is the game scene (sky/grass in band) |
| Game motion | n/a | FAIL: stills after 3 s (static camera, quiet cooling) | Same as v1 (A failed the same way there) |
| qa.py compare --align peak | `sheets/bench_qa_compare_A3_vs_B1_peak.jpg`, `daylight_..._A1_vs_B2_...`, `hero_..._Agameplay_vs_gameplay_...` | | qa.py aligns on peak brightness, not contact. Use the `sync_*.txt` table above for timing |

Verdict: **B weakens A on no measured metric.** Every picture FAIL also appears on the unmodified kit.

## Perf (PC only): `perf/perf.md`
Mean frame time stays at the 60 fps cap (16.67 ms) for both A and B. Median worst frame: bench 18.59 to 19.04 ms,
daylight 18.59 to 19.24 ms. One ~32-33 ms single hitch on the first B take of each set (likely first use; not proven).
Per cast: 26-30 emitters, 5 lights, 86-105 crackles, about 45 peak live layer particles. No mobile claim.

## My own art read for the independent reviewer (not approval)
1. **Column:** in the bench and daylight side views, a dark ink/crimson body now trails along the meteor's track from
   the sky down to it (-36..-5 f). Red crimson seams and branching bolts sit on the same line. It reads as a torn
   column behind the falling sun, not as wisps beside it. It is still more smoke-column than a hard-edged pillar. In
   the hero gameplay camera (sun born 62 studs up) it reads smaller: dark smoke above the meteor and a red streak.
2. **Lightning:** the bolts are thick, crimson and branching at gameplay scale; the white ticks around the hero are gone. A few
   bolt cores still go orange/peach (EMBER/HOT gradient end) at -5..-2 f in daylight. If that's too pale, the next
   step is to cap the gradient at EMBER.
3. **Collapse:** the bolts pull into the landing point just before contact. Red discharge cracks on the ground are visible at
   +3..+12 f under the kit's white/orange impact, which stays dominant.
4. **Daylight colour:** the ink smoke reads navy against a bright sky. The unmodified kit's own ink does the same (A),
   so the layer inherits it. Nothing was darkened artificially: the daylight takes use the template's own lighting.
5. **Crescent:** no layer instance survives past contact +0.35 s. The crescents and arcs still seen in cooling come from the kit's
   own ground rings and aftershocks; they appear in A too.

## Footage (`media/`)
- `sbs_bench_fullspeed.mp4`, `sbs_daylight_fullspeed.mp4`: A | B at full speed, yuv420p, contact counter on both halves (plus `_slow40`, `pairs_*.jpg`, `sync_*.txt`)
- `sbs_{bench,daylight}_{gameplay,rear,elevated}_*`: the extra angles
- `hero_left_layers_right.mp4` (+ `_sheet.jpg`): the real Fire Mage in the MeteorV4Game test copy on the left (staff-to-sky launch unchanged); labelled isolated layers on the right (launch, Eclipse, sky, column, lightning, collapse)
- `hero_4angles.mp4` (side, gameplay, rear, elevated); `hero_gameplay_camera.mp4`; `sbs_hero_gameplay_*`, `sbs_hero_closeup_*`: in game, layer off | on

## Not done / limits
- Independent visual review (required before any expansion).
- Mobile qualification.
- eclipse-adapt adapter takes were not re-filmed in v2 (NB=0). The adapter is unchanged, and the v1 adapter evidence stands.
- The first-B-take frame hitch is not root-caused.

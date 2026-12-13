# GATES: Eclipse adaptation test (2026-12-13)

Scope, as ordered: source diff; a minimal adapter that calls the UNMODIFIED Eclipse.impact + native aftershocks + cooling at a landing point;
A/B films under the benchmark look and under unchanged daylight; qa.py. No new textures, no Blender/sim, no credits, no audio, no new meteor,
no Legends ON game code touched, no Dark Fire correction. Thresholds in qa.py unmoved. Status: PASS / FAIL / WARN / NOT DONE.
Creator's own read only: an independent art review is NOT DONE (policy: the creator does not approve their own work).

## Step 1: source diff
| gate | result |
|---|---|
| sources read (SKILL rules 1-8, modern-look §9, art-direction §6-8, reference-to-moveset 1b + A/B, eclipse move sheet, Eclipse, KitEclipse, Sprites, Fx, Screen, Elements, Body, build) | PASS |
| original package unchanged (SHA-256, 332 files, before = after = 12-13 baseline) | PASS |
| SOURCE_DIFF.md: code-level table with file:line on both sides, plus Preflight | PASS |
| finding | decode, ramp, alpha, emitter factory, growth curves and flat-ground orientation are the same code in both. Dark Fire differs in the numbers and in what it left out: radius 4.2 vs 5.2, contact 45 % smaller and dimmer, violent core -54 %, tower about half width and squashed, redder ramps, no shock ring, no impact embers, no pillar column, no aftershock lights, smoke ending grey, plus none of Eclipse's screen layer (dim, B/W frames, FOV, hidden sky sun) |

## Step 2: parity
| gate | result |
|---|---|
| adapter calls only unmodified Eclipse functions, same pos / radius 5.2 / aftershock radii / cool life / impact-relative times; no damage, hit-stop, targeting | PASS (`adapter/EclipseImpactAdapter.luau`) |
| same ground position | PASS: measured from A's own impact (lowest Eclipse anchor) = (0, 0, -34), B used it |
| same contact time from the cue | PASS: A 2.334 s, B 2.350 s (one 60 fps frame; Body.play's clock) |
| same camera / lighting | PASS: one build per phase, `film.py camera eclipse`, A then B in the same Play session |
| benchmark parity take 1 | FAIL -> fixed: B held 4 B/W frames to A's 3. I took the clock (RenderStepped vs Body.play's PreSimulation) as the cause, reverted it, re-filmed once |
| benchmark parity take 2 (the one re-film) | PASS with one note: B still 4 B/W frames, A 3. An in-engine probe (no filming) shows the UNMODIFIED kit itself gives 3 or 4 (cue V: 64.6 / 50.2 / 66.7 ms = 4/3/4 renders; adapter: 4/4/4): `inkFrames` uses `task.delay(3/60)`. So the clock was not the cause; this is the kit's own variance. Both designed B/W frames measure alike: A near-black 19 %, white 62 %, coverage 25 %; B 22 %, 60 %, 24 % |
| daylight run, real Baseplate template lighting, no global dimming | PASS: template lighting recorded before and after (ClockTime 14.5, Brightness 3, no ColorCorrection), `--no-lighting` build, kit ScreenFxNearby off for A and B |

## Step 3: measured gates (thresholds unmoved). Contact = frame 0
| gate | A (Eclipse V, kit) | B (adapter) | verdict |
|---|---|---|---|
| bench `qa.py motion --until 6.5` | WARN (exit 0): birth-flash pop 0.57 s | FAIL (exit 1): still 0.25-0.5 s and 2.05 s, the empty frames before contact (B has no gather/sun by design); 9 % repeated frames | structural, not the impact |
| bench `qa.py picture` (peak) | FAIL: peak = last B/W frame 2.60 s; near-black 19 %, white 62 %, sat 0.50, cov 25 % | FAIL: peak = last B/W frame 2.63 s; 22 %, 60 %, 0.40, 24 % | as §9 predicts for a designed B/W frame |
| bench `picture --at` designed B/W frame (documented) | `--at 2.6083`: FAIL (dark 19 %, white 62 %, sat 0.50) | `--at 2.6417`: FAIL (dark 22 %, white 60 %); B/W #3 `--at 2.625`: FAIL (33 %, 81 %, cov 14 %) | both FAIL by design (§9); A and B match |
| bench `picture --at` first colour frame | `--at 2.625`: FAIL, only on saturation 0.50 (a mean over the whole take, sun included); near-black 69 %, white 0 %, cov 12 % | `--at 2.6583`: PASS: 66 %, 0 %, 0.40, 16 % | B's saturation lower because B has no sun phase in its mean |
| bench `qa.py compare --align peak` | `sheets/bench_qa_compare_A_vs_B_peak.jpg` | | same beats, same shapes 0 to 3.5 s |
| daylight `qa.py motion` | PASS | FAIL: still from 5.30 s (the cooling tail) | tail only |
| daylight `picture` (peak, no hue) | FAIL: near-black 0 %, white 23 %, cov 75 % (the bright sky counts as effect) | FAIL: 1 %, 26 %, 78 % | the dark-stage gate cannot pass in daylight (known; memory note 12-09) |
| daylight `picture --hue 0,75 --at` contact +3 f | FAIL: near-black 3 %, white of effect 33 %, cov 32 % | FAIL: 2 %, 48 %, 37 % | B 15 points whiter on this frame |
| daylight `picture --hue 0,75 --at` contact +8 f | FAIL: 0 %, white 1 %, cov 21 % | FAIL: 0 %, white 2 %, cov 20 % | same |
| matched crops (12 offsets, both lights) | `media/crops_bench_grid.jpg`, `media/crops_daylight_grid.jpg` | | |
| synchronized side by side, full speed + 0.4x, H.264 yuv420p | `media/sbs_bench_*.mp4`, `media/sbs_daylight_*.mp4` | | PASS (encoded, 60 fps, 1920x540) |

### A or B, and what decides it (own read, not an independent review)
- Bench: a tie. Contact, spray, tower, rings, cracks, crater, aftershocks, pillar and cooling land on the same frames with the same shapes.
  Differences: (1) A has the sun before contact and the dummy's hit flash; B has neither (no sun by design, no victim reaction by order).
  (2) At contact +12 to +16 f, A's tower reads a little brighter orange than B's, in both lights. One take each; the tower's lifetimes
  and flipbook frames are random. Cause NOT isolated.
- Daylight: the same tie, with the same two notes. In daylight B's contact frame +3 measured whiter (48 % vs 33 %); +8 f is equal. One take each.
- Did B lose quality? I see no systematic loss. The one systematic difference I found (the clock) is reverted. The ink-frame count is the
  kit's own variance (probe). The tower brightness and the +3 f white share are single-take differences; I did not re-film again
  (the order allows one).

### What daylight shows about the Eclipse look itself (A and B alike; Orel's risk 3)
- The INK layers (colour 6,4,4, LightEmission 0, partly transparent) read blue over the blue sky: black crescents and smoke turn steel blue
  where thin (`media/crops_daylight_grid.jpg`, +4 to +22 f and the smoke column).
- The contact stays a large near-white mass for about 3 frames with no dark stage to frame it: `--hue` white of effect 33-48 % at +3 f
  (the 75-78 % coverage without `--hue` is mostly the sky).
- Without the dim and the B/W frames, the contact has no designed frame; the tower and cooling read well.

## Not done / limits
- Independent art review: NOT DONE.
- Mobile: NOT TESTED (no phone emulation; the order did not ask for it).
- One take per condition after the re-film; per-take randomness is not averaged.
- The Studio stats overlay (top-left) is in every take, as the tools record it.
- Place2 and the new Place1 are unsaved disposable template places, still open in Studio; nothing of Legends ON is in them.

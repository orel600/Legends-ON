# Native run vs the skill's own docs (run 2, real Baseplate template)

Sources compared against: `references/kits/eclipse-move-sheets.md`, `references/modern-look.md` §9, `references/kits/blaze-move-sheets.md` (V detail inventory and "As built"), and `scripts/tools/qa.py` (its TONES limits, measured on the fire reference). The skill bundles no reference frames or take sheets for these two moves.

## Eclipse V (`eclipse/eclipse_V_shoot_sheet.jpg`)

Matches:
- **Gather (0-0.35 s):** embers and streaks round the white caster (0.2 s frame).
- **Birth:** a white star with radial glints opens into a fireball over the caster (0.4 s).
- **The sun:** a fireball whose flame licks cool to black, with black ink crescents round it (0.8 and 1.2 s).
- **Eclipse:** ink crescents sweep across (1.6 s), then a black moon with a burning corona (1.9 s). The world dims: frames 1.6-2.4 are darker.
- **Fall:** the eclipsed sun drops with a smeared double image (2.2 s).
- **Impact:** a designed black-and-white impact frame (the qa peak, 2.58 s), then an eruption of spikes, ground rings and the dummy hit (2.4 s frame).
- **Cooling:** a flame tower and a black smoke column, ground cracks and scorch (2.6-5.5 s). The light comes back slowly.
- The caster is plain white (Kit.Look plain), on the dark grid stage under dusk lighting. The camera is "eclipse": far and from the side.
- §9 says light_rays and ring flipbooks were cut. Neither appears.

Differs or fails:
- **qa.py picture: FAIL at the peak.** Near-black is 22% against a 30% limit, and white is 73% of the effect against a 20% limit. The peak is the designed B/W ink frame. §9 says this frame "fails it by design" and tells you to measure the first colour frame after it.
- **First colour frames after the peak (2.66 s and 2.75 s): still FAIL**, but only on saturation. Mean effect saturation is 0.48, which reaches the 0.48 "garish" limit; the reference band is 0.24-0.40. Near-black is 66-74%, white 0%, coverage 3-5%. §9 claims the pale stops measured 0.47, and our run measured 0.48. Note: saturation is averaged over all of the effect's frames, so `--at` does not change it.
- **qa.py motion: WARN.** One pop at 0.55 s, the birth flash. That is allowed as a flash or snap.
- Beats land about 0.2 s later on the sheet's labels than in the beat table, because of where shoot.py trims.

## Blaze V Sunfall (`blaze/blaze_sunfall_shoot_sheet.jpg`)

Matches the detail inventory rows:
- 1 hold (0.5 s)
- 3 fist glow (1.3 s)
- 5-7 the forward fire burst, and the whip leaving the fist (1.85 s)
- 8 the whip arching over with a hooked, star-tipped head (2.1 s)
- 10-11 thin dashes and sparks (2.6 s, sparse)
- 12-13 comet strips orbiting the caster (3.1 s)
- 16-18 the half-ring sigil arch with rays and side flares (3.98 s)
- 19-20 the shrink to a small crosshair and twinkles (4.3 s)
- 22-23 the darkening and impact frames (motion pops at 4.92 and 4.98 s)
- 24-26 the core, the dome of strokes and the shock-shell arcs (4.78 and 5.1 s)
- 28 the tall flame column (7.0 s)
- 30-31 a lower mound still burning (12.0 s)

The camera follows the sheet's "ultshots" cut list. The caster is bare-handed in dark clothes with an orange sash.

Measures:
- **qa.py picture: PASS.** Near-black 74%, white 2% of the effect, saturation 0.44, coverage 10%.
- Against the reference band printed by qa.py (near-black 38-69, saturation 0.24-0.40, coverage 13-42), our take is darker, more saturated and smaller than the reference, though inside the pass limits.
- **qa.py motion: WARN.** Pops at 4.92 and 4.98 s (the impact frames) and at 13.18 s (the camera cut to the close high shot). The sheet designs all three.

Not checked: the fire reference video itself (wauPbM7qSWE), which is not bundled. I did not open it, so there is no frame-by-frame A/B against it.

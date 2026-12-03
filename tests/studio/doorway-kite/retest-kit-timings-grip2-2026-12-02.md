# Test: fix/final-kit-timings @8f93ccc (incl. 4b3449f), fix/mage-staff-grip @794177c, art/assassin-attacks @35f4291 (2.12.2026, late evening)

QUINN. One multiplayer Studio session on a LOCAL QA merge (438c6b4: main 00fc759 + test-clock, mage-assassin-clips
(+archer), the four branches above; detached, never pushed). Gate on the merge: rojo build OK, StyLua OK, Selene 0/0.
Test key player_-1, restored afterwards (Coins 25, step 1, lock nil). Console: no errors from our scripts; only the 36
known unauthorized-asset warnings and [Suspicious] lines from my own teleports.

Method: a RenderStepped sampler on the rigged visual's AnimationController (every frame: ActionState, every
non-locomotion track's TimePosition/Length/WeightCurrent/Speed, RightHand bone position in root space).
"Join" = the frame a new track appears; "no fade" = it enters at WeightCurrent 1.00. "Hitch" = a hand jump at
the join well above the attack-frame p90, or a TimePosition going backward.

## fix/mage-staff-grip @794177c (pitch 135.41): PASS

| Check | Result |
|---|---|
| BOB's prediction: handle → crystal in body space ≈ (0.03, +0.76, −0.64) | **Measured (−0.04, +0.79, −0.61)**: crystal up and forward, 1.51 studs ABOVE the hand (was 1.74 below) |
| Staff direction in RightHand bone space | (0.35, −0.69, 0.63) |
| Rest-pose capture | Crystal head up and in front, above the shoulder line; the pommel is by the feet |

## fix/final-kit-timings @8f93ccc

| Check | Result | Evidence |
|---|---|---|
| Backflip backward snap (monotonic clamp) | **PASS** | 3 backflips: Windup reaches 0.26-0.28, Recovery holds there (speed 0 one frame), then 0.35-0.37 → end. **0 backward TimePosition jumps** (was 0.27 → 0.25) |
| Arrow Rain windup 0.25 | **PASS** | Windup → Active 0.266 s (0.25 + one frame). Rain has no clip yet (config says it falls back), so no pose to judge |
| Warrior combo joins | **PASS** | Steps 2 and 3 enter at w1.00 on their first frame (no fade); a new chain (3 → 1) fades in (w0.28). Hand move at the joins 0.32-0.61 vs attack-frame median 0.26 / p90 0.63; 0 backward jumps. 2 full chains |
| Tank combo joins | **PASS** | Steps 2 and 3 enter at w1.00; a new chain at w0.28. Hand move at the joins 0.02-0.25 (median 0.17); 0 backward jumps |
| Assassin combo joins | **PASS** | Stabs 2, 3 and 4 enter at w1.00; Stab1 of a new chain at w0.21-0.28. Hand move in the join frame 0.21-0.57 (p90 0.62), then 0.07-0.18; 0 backward jumps. 2.5 chains |

## art/assassin-attacks @35f4291: the clips join exactly

- In the place: last keyframe of Stab N vs first of Stab N+1 = **0.0000 studs, ≤ 0.07°** on all 12 poses for 1→2, 2→3 and 3→4.
  Stab4's end equals Stab1's start (settles to idle): 0.00°.
- **Reads as one motion? Mostly yes, with one measured catch.** Server steps are **0.30 s apart** (Windup at 57.520,
  57.804, 58.104, 58.404), while each clip is **0.25 s** (0.10/0.10/0.05). So at every join the previous clip sits on its
  last frame for about 0.05 s (2-3 frames) before the next stab starts. The joins themselves are seamless; the rhythm
  has a tiny hold between stabs. If DANA wants one unbroken motion, either the clip or the step cadence has to cover the
  extra ~0.05 s (the Recovery → Idle → next Windup hop is 0.033 s plus the 0.05 s recovery).

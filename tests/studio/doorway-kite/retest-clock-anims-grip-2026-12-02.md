# Test: test-clock @536bd08, archer-clips @fd54a64, mage-assassin-clips @40bd6dd, mage-staff-grip @55c77ea (2.12.2026, evening)

QUINN. One Studio session on a LOCAL QA merge (d7cbf11: main @00fc759, which contains moat-softlock bb61670, plus
the four branches; detached, never pushed). Test key player_-1 (restored). Gate checks on the merge: rojo build OK,
StyLua OK, Selene 0/0. Clips were sampled every 0.03-0.05 s from the rigged visual's AnimationController.

Pre-checks MAX asked for: the publish took (`GetProductInfo(108001518232213).Updated` = 2026-12-02T18:23:45Z); boot of main:
`[Models] all 48 of 48 expected models`, Gnarlhorn has its model. **New: 36 unauthorized asset IDs** (Nir-owned meshes
for gear / keepers / the Gnarlhorn trophy): see tests/studio/asset-permissions/unauthorized-2026-12-02.md.

## feat/test-clock @536bd08: READY

| Check | Result |
|---|---|
| `Test_Clock = 21` → night at once | **PASS**: server Lighting 15.36 → 21.00, `TownGateRaised` false → true; hook print "clock pinned to 21.00 (night)" |
| A CLIENT sees night too | **PASS**: client Lighting.ClockTime 21.00, TownClock 21.00, lamp lights lit 8/8, 128 neon windows; the capture shows a night town |
| Clear → back to the real cycle | **PASS**: Lighting 15.73 = the real cycle's 15.73 |
| Bad value | **PASS**: "noon" → cleared (nil) |
| `Test_Clock = 12` | **PASS**: day, bridge down |

**Moat daytime box (bb61670 #5) with Test_Clock = 12: PASS**: town → z -298 → z -166 through the gate, 8.3 s each way, lowest root y 3.2, 0 rescues.

## feat/archer-clips @fd54a64

| # | Check | Result | Evidence (clip time at each state change; splits from the commit) |
|---|---|---|---|
| 1 | Three chained shots, the arrow leaving on the contact pose | **PASS** | Combo1/2 (0.45 s, 0.15/0.10/0.20): at Active start 0.18 and 0.15; at Recovery 0.23 and 0.25. Combo3 (0.30 s, 0.10/0.10/0.10): Active 0.10, Recovery 0.22. Within 0.03 s |
| 2 | Hold the charge: the draw loops while held, then the release plays through its recovery | **PASS** | ChargeStart (0.25) → ChargeHold (0.80, Looped) → Release (0.70): Active at 0.12 (split 0.10), Recovery at 0.25 (0.20), plays to 0.70 into Idle. Note: the charge auto-fired about 1.2 s after start, so the hold never ran past one loop |
| 3 | Backflip, no hitch at the end (zero-length segment) | **MINOR HITCH (for BOB)** | Escape_Back (0.40, 0.25/0.00/0.15): during Windup the clip ran to 0.27 (past 0.25); at Recovery start it **jumped back to 0.25 with speed 0.00 for one sample**, then 0.32 → 0.40. A tiny backward snap plus a one-frame hold, right at the new path. Moved 5.2 studs |
| 4 | Net once | **PASS** | Net (0.60, 0.20/0.10/0.30): Active 0.25, Recovery 0.30, to Idle 0.58 |
| 5 | Bow string at full draw (for ARI) | **CAPTURE (look)** | A mid-draw capture shows the bow held out with the glowing string. The camera angle is from behind / far, and a close side capture came too late (rest pose). ARI should do a dedicated look |

## feat/mage-assassin-clips @40bd6dd

| Check | Result | Evidence |
|---|---|---|
| Mage two-hit sweep on its contact pose | **PASS** | Mage_Combo (0.50, 0.20/0.10/0.20): Active at 0.20 and 0.22, Recovery at 0.32 and 0.28 |
| Mage walks normally while casting (legs not frozen) | **PASS** | Holding W + 2 casts: WalkAnim weight about 1.0 (mean 0.94) during the attacks, left foot swing 2.80 studs |
| Assassin four-stab chain on the contact pose | **PASS** | 8 stabs (two chains, Stab1-4 each, from the hold-repeat), each 0.25 s: Active at 0.10-0.12 (split 0.10), Recovery at 0.18-0.22 (split 0.20) |
| Assassin walks while stabbing | **PASS** | Speed 18.4 (full) with WalkAnim weight 1.0 through the later stabs; mean walk weight 0.95, foot swing 2.90 studs |
| Stab 4 reads as an ending | NOT JUDGED | Each stab is its own 0.25 s clip; ARI is re-cutting the assassin as four clips from one take |
| Observation | — | For both kits, the FIRST attacks after starting to walk came with speed about 1-3 studs/s, then full speed (9-18). Probably the attack turning the body to the aim while W pushes another way, but worth a look by BOB |

## fix/mage-staff-grip @55c77ea: FAIL (crystal points DOWN)

| Check | Result | Evidence |
|---|---|---|
| Rigged mage at rest: crystal up and away from the body | **FAIL** | Handle → CrystalPivot (2.10 studs) in **body space: right 0.03, up −0.76, back 0.64**: the crystal points **down and back**, 1.74 studs BELOW the hand (hand y 3.72, crystal y 1.98). The capture shows the crystal head by the ground and the purple pommel above the hand |
| ARI's measurement: staff +Y in RightHand bone space | — | **(−0.35, 0.69, −0.63)** (RightHand = SwappedVisual…RightLowerArm.RightHand Bone, TransformedWorldCFrame). World (0.03, −0.76, 0.64) |
| Plain R15 path unchanged | NOT TESTED (code read) | The commit does not touch R15GripRotationDegrees. A no-swap run needs a flag change I can't make |
| Crystal spin + shard orbit still play | **PASS (weak)** | The crystal turned 2.5° and a shard moved 0.08 studs in 0.6 s (alive but slow; not judged visually) |
| Two-hit sweep with the new grip (ARI's look) | **CAPTURE** | Frozen at 0.23 s of Mage_Combo: the arm has barely moved, and the crystal is still down by the ground |

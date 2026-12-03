# Tank v2: clips and the rods in the hands (ARI, 3.12.2026)

Orel (3.12): "make the Tank's animations now, with its unique weapon built in." Later the same day he added a spinning jump that keeps striking one-handed, alternating hands, as one of the Tank's skills. It is Titan Slam (MAX).

- **Weapon:** the approved design (Orel 16.11, `art/char/tank/renders/tank_static_proof.png`, `TankKitConfig.Visuals`): two rods 5.3 studs long, a 1.7-stud black-purple checkered ball on each, grip rings, and a 3.8-stud chain between the rings. It is **not** the Storm Maces.
- **Proof:** `art/char/tank/anims/renders_v2/tank_v2_vs_approved.png` sets the approved image next to 8 clip frames. The per-clip strips are `renders_v2/strip_*.jpg`: top row front three-quarter, bottom row side, one frame per key pose.
- **Build:** `art/char/tank/anims/run_tank_v2.py` (headless Blender 5.3) with `tank_clips_v2.py`. The round trip is exact (0 position and 0 angle error) on all 17 clips.

## 1. When the rods are where (for BOB)

| State | Rods | Clip set |
|---|---|---|
| Out of combat | crossed on the back, as today (`TankKitConfig.Visuals.Mount`) | the plain locomotion, as today |
| In combat (any attack, guard, skill, or N s after one) | one rod in each fist, at the grip below | `Tank_Idle`, `Tank_Walk`, `Tank_Run` plus the action clips |

The swap is the same idea as the Warrior's sword: move each rod from its back mount to its hand.

On the rigged visual, the weapons must ride the hand **Bone**, as `ModelSwapConfig` already describes for hand weapons. Otherwise they do not follow the animation.

The chain is a visual between the two grip rings: a Beam or RopeConstraint of length **3.8**. In the clips it hangs slack, or pulls taut when the fists are 3.8+ studs apart. On Hook, the code's chain line (`HookChainSeconds`) takes over as today.

## 2. The grip (both hands)

- The rod's pivot is the grip centre, with +Y toward the ball, the same convention as `StormMacesConfig`.
- In the **hand Bone's own space** (Roblox axes, from the Studio rest frames in `rest_frames_TankRig.json`):

| | Offset from the hand Bone | Rod +Y (ball end) | Rod +X |
|---|---|---|---|
| Right (`RightHand`) | (0, 0.394, 0) | (0.115, 0.674, 0.730) | (0.993, −0.102, −0.062) |
| Left (`LeftHand`) | (0, 0.394, 0) | (−0.115, 0.674, 0.730) | (0.993, 0.102, 0.062) |

- As a CFrame on the hand Bone (rows R00..R22), Right: `CFrame.new(0, 0.394, 0, 0.9929, 0.1145, -0.0328, -0.1019, 0.6741, -0.7315, -0.0617, 0.7297, 0.681)`.
- Left: `CFrame.new(0, 0.394, 0, 0.9929, -0.1145, 0.0328, 0.1019, 0.6741, -0.7315, 0.0617, 0.7297, 0.681)`.
- In words: at the rest pose the ball end leaves the fist forward and down, 45° between "along the forearm" and "straight ahead". This is the same grip idea as the Warrior's sword. Every rod direction in the clips assumes this grip. A different grip makes the rods point wrong in every clip.

## 3. Clips (`art/char/tank/anims/kfs_v2`, 47 files)

Every attack has `_Windup`, `_Strike` and `_Recover` phase clips plus a `_Full` clip.
- **Markers:** "Hit" sits at frame 0 of each `_Strike`. The `_Full` clip carries `StrikeStart`, `RecoverStart` and "Hit".
- **Format:** 60 fps, no root motion.
- **Priority:** Idle/Walk/Run are Idle/Movement/Movement. Everything else is Action.
- **Timings:** `splits.json` lists every length and split, plus `HitTimes`.

| Clip | Config | Windup / Active / Recover | What it shows |
|---|---|---|---|
| Idle (loop 2.0) | in-combat stance | n/a | rods resting on the shoulders, fists at the chest (the approved image's carry), breathing |
| Walk (loop 1.0) | | n/a | heavy steps, rods on the shoulders |
| Run (loop 0.6) | | n/a | leaning in, rods trailing back flat |
| Combo1 | ThreeAlternating hit 1 | 0.2 / 0.1 / 0.2 | right rod roundhouse, right to left across the front |
| Combo2 | hit 2 | 0.2 / 0.1 / 0.2 | mirror, left rod |
| Combo3 | hit 3 (knockdown) | 0.35 / 0.1 / 0.35 | both rods overhead, held beat, smashed down, balls on the ground |
| EarthBreaker_ChargeStart / ChargeHold (loop) | charge 1.2 s | n/a | crouch, both rods raised high, balls back |
| EarthBreaker_Release | InPlace | 0.15 / 0.1 / 0.6 | both balls slammed into the ground |
| Guard_Raise (0.15) / Guard_Loop | Guard X (upper body) | n/a | rods crossed in an X in front, chain taut |
| Parry | ParryWindowSeconds 0.3 (upper body) | 0.05 / 0.05 / 0.3 | the X shoves forward, rods flare, back to guard |
| Hook | Long, PullEnemy | 0.3 / 0.1 / 0.3 | right rod slung out (sling throw), hard yank |
| Throw | | 0.1 / 0.4 / 0.4 | both rods up (lifted enemy), heaved forward and down |
| Skill_QuakeStomp | ClassTankQuake | 0.35 / 0.1 / 0.35 | right knee high, stomp, rods driven down to the sides |
| Skill_IronBulwark | ClassTankBulwark | 0.15 / 0.05 / 0.2 | wide brace, both rods snapped upright in front like a wall |
| Skill_TitanSlam | ClassTankTitan | 0.55 / 0.1 / 0.45 | see below |

**Titan Slam, multi-hit (MAX's decision 3.12):**
- During the 0.55 windup the Tank does two full turns, legs tucked: the leap itself is the code's root motion. The rods lash out one-handed in turn: right, left, right, left.
- Each lash carries a **"Hit" marker**, at 0.167, 0.267, 0.367 and 0.467 s. Then comes the landing blow, the right rod, with its "Hit" at 0.55, frame 0 of `_Strike`.
- That makes 5 hits in all. The pulses split the same total damage. Markers inside `_Windup` sit on its own frames: 10, 16, 22, 28.
- The clip spins 720° in place and ends facing the start direction. The character's facing is unchanged.

## 4. Done-check after wiring

QUINN films a 30 s phone-view demo with sound:
- HeroVisuals.Tank on, rigged Tank, rods in the hands;
- combo 1–3, Earth Breaker, guard and parry, Hook, then the 3 skills, Titan Slam last;
- 3 frames from the video set side by side with `tank_v2_vs_approved.png`.

It goes to Orel only if the rods and body match the approved image.

# R15 rig dry run: joint measurements for archer, mage, assassin, tank

Status: notes only, no rigs or exports. Measured on the static FBX in main (`assets/char/<role>/char_<role>_static.fbx`) by horizontal cross-sections of the body mesh, the same method used for the warrior (`art/char/warrior/rig_r15.py`, `JOINTS['warrior']`).

Conventions:
- **Heights:** fractions of the body height H. The x and y positions are in metres, in the static file's space: feet at 0, facing -Y, the character's left = +X.
- **H:** 1.54 m (5.5 studs) for archer, mage and assassin, and 1.61 m (5.75 studs) for the tank.
- **Warrior reference:** `sh 0.20/0.80`, `el 0.33/0.64`, `wr 0.39/0.50`, `hand 0.42/0.43`, `hip_x 0.10 @0.52`, `knee 0.15 @0.28`, `ankle 0.16 @0.06`, `toe_y -0.17`.

The raw slices are noisy (flat-shaded Tripo meshes, capes and robes in the way). The numbers below are proposals to start from, to be confirmed by a 5-minute bone overlay check per character before weighting.

## Proposed JOINTS

| role | sh (x, z) | el (x, z) | wr (x, z) | hand (x, z) | hip_x @ hip_z | knee (x @ z) | ankle (x @ z) | toe_y |
|---|---|---|---|---|---|---|---|---|
| archer | 0.17, 0.80 | 0.26, 0.63 | 0.34, 0.50 | 0.36, 0.44 | 0.09 @ 0.52 | 0.14 @ 0.28 | 0.17 @ 0.06 | -0.12 |
| mage | 0.19, 0.80 | 0.29, 0.63 | 0.39, 0.50 | 0.41, 0.45 | 0.10 @ 0.52 | 0.14 @ 0.28 (inside the robe) | 0.17 @ 0.06 | -0.12 |
| assassin | 0.18, 0.80 | 0.27, 0.63 | 0.39, 0.50 | 0.415, 0.44 | 0.09 @ 0.52 | 0.136 @ 0.28 | 0.18 @ 0.06 | -0.125 |
| tank | 0.29, 0.80 | 0.45, 0.61 | 0.49, 0.46 | 0.50, 0.36 | 0.17 @ 0.48 | 0.24 @ 0.28 | 0.26 @ 0.075 | -0.17 |

All four have their head bottom at 0.86 H, the same as the warrior, so the neck is at 0.85 and the chest at 0.64. The tank's values match the joints already used in the jump trial (`art/char/tank/rig_jump_trial.py`).

## Per-character risks (expected effort beyond the warrior pipeline)

- **Archer:**
  - The green cape hangs to about 0.22 H and the hood sits on the shoulders. The cape needs the same skirt fix as the warrior's tabard (arm weight moved off), and the hood should be rigid to UpperTorso.
  - The quiver is a separate prop, so it doesn't affect the rig.
  - Medium.
- **Mage:**
  - A long robe to about 0.21 H covers the legs. A stride splits a long robe badly, because the robe would follow the legs.
  - Recommended: weight the robe below the hips to LowerTorso with a gradient toward the knees (a "skirt" blend), and accept a stiff robe.
  - At the 0.28 H slice the cross-section is the robe's (0.28 m), so the knee x is assumed from the boots.
  - Hardest of the four.
- **Assassin:**
  - A short tabard and scarf; slim, close-fitting arms.
  - Closest to the warrior; expect the same panel and armpit fixes.
  - Easy to medium.
- **Tank:**
  - A very wide build with large shoulder pads, already rigged once in the jump trial with acceptable auto weights.
  - Needs the rigid-pad and armpit treatment and the R15 spec changes (Root and HumanoidRootNode, +Z facing, hips at origin, _Att).
  - The weapons stay separate rigid parts on UpperTorso.
  - Easy to medium.

## Estimate

About 30-60 minutes each once the Studio test import of the warrior confirms the rig format: mage at the high end, assassin at the low end. Each needs its JOINTS entry, a REBIND zone check, test poses, export and a re-import check.

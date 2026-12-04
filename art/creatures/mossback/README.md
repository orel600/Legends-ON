# MossbackBrute boss clips: Nir's pilot (ARI, 4.12.2026)

Nir asked on 4.12 for two clips on the shared MossbackBrute rig. That rig is used by 8 enemies and 3 world bosses. His rules: bones only, no root motion, heavy, and readable on a phone.

## Rig

`rig_dump.json` is an offline dump of `ServerStorage.Models.Creatures.MossbackBrute`. It was made from main's `models/Creatures.rbxm` (rojo build to XML, then `dump_rig.py`), with no Studio.

- **Parts:** one skinned MeshPart `char1` (3.14 × 2.6 × 1.74) and an AnimationController.
- **Bones:** 24, the same Meshy chain as the Gnarlhorn.
- **Orientation:** faces -Z, and its left is -X.
- **Rest pose:** arms about 60° below level, long clavicles, and ape legs with the knees forward.

## Method (`brute_boss_clips.py`, plain Python with numpy; cv2 for the strips)

This is the Gnarlhorn method, plus three additions:

- `('abs', rot)` sets a bone's total turn, which keeps the feet flat and the head steady.
- `('aim', dir)` points the arms along a world direction.
- Additive layers carry the tremble and the impact shake.

**Root motion:** the root part never moves. The Hips bone only moves straight up or down, solved every frame so that the lowest foot stays on the rest ground. That's what keeps crouches and steps planted.

**Root pose name:** `char1`, which is what BossAnimator expects of uploaded clips.

## Clips (`kfs/`)

| Clip | Length | Loop | Priority | Keys |
|---|---|---|---|---|
| `BossCataclysmTell` | 2.3 s | no | Action | 85: 30/s, 60/s around the slam; **Hit** marker at 1.9 |
| `BossHeavyWalk` | 1.6 s, 2 steps | yes | Movement | 49 (30/s); the loop seam is 0.00° |

**BossCataclysmTell:**

- **0 to 0.4:** feet wide, into a deep crouch with the arms hanging.
- **0.4 to 1.5:** it rises. The arms swing up in front and end high overhead, fists inward, with the chest back and the head up. A tremble grows from 0.9.
- **1.5 to 1.78:** a tense hold that leans a little further back, still trembling.
- **1.78 to 1.9 (0.12 s, ease-in):** both fists slam the ground in front of the feet. The body drops low into a wide crouch.
- **1.9 to 2.3:** an impact shake that decays, then it starts to rise.

**BossHeavyWalk:** a walking hill.

- Wide steps, bent knees, the upper body hunched forward, and the head low and steady.
- **Each half-step:**
  - a hard landing (ease-in);
  - a compress with a short pause (0.12 to 0.22);
  - the other leg passes with a high knee (0.48);
  - it reaches forward (0.66).
- The shoulders roll with each step, and the hips yaw.
- The arms are loose and low, and they move *with* their own shoulder, not against the legs, so it doesn't read as human.

## Checks

- **Rest pose:** FK rebuilds the dump to 1.8e-5.
- **Biggest steps:** the walk peaks at 12.9° per 1/30 s. The cataclysm peaks at 38° per 1/60 s on the forearms during the 0.12 s slam, which is intended.
- **Fists at the Hit frame:** the hand joints sit 0.10 to 0.11 above the ground in rig units. The mesh fists cover that gap, but this still needs a check on the mesh.
- **Stick strips:** `renders/strip_<clip>.jpg`, front and side, left limbs blue and toes green.
- **Not yet seen on the mesh.**

To regenerate: `python art/creatures/mossback/brute_boss_clips.py` (tools-lab venv).

## Batch 2 (4.12 evening, Nir)

| Clip | Length | Loop | Markers | Look |
|---|---|---|---|---|
| `BossRoar` | 2.4 s | no | Roar at 0.78 | **0 to 0.5:** rears back, head and chest back, arms wide and low, knees bend. **0.78 to 1.9:** the roar. It leans into it with the head thrust out and up, chest out, fists at its sides, and the whole body shaking. **1.9 to 2.4:** settles into the hunched fighting stance. |
| `MonsterIdle` | 3.0 s | yes | none | Hunched with the knees bent, arms hanging heavy in front. Two slow breaths lift the chest and shoulders. The head turns to its left from 1.55 to 1.85, holds, and is back by 2.65. Loop seam 0.00°. |
| `BossDeath` | 2.6 s | no | Hit at 0.95 (knees land) and 2.05 (chest lands) | **0 to 0.25:** staggers back from the hit, arms thrown out. **0.5 to 0.95:** the knees buckle to the ground. **0.95 to 1.3:** kneels, head down. **1.3 to 2.05:** tips forward over the knees onto its chest, right arm reaching forward. **2.22 to 2.45:** a last twitch, then still. |
| `BossHeavyWalkLong` | 1.6 s | yes | none | BossHeavyWalk with every leg swing 1.3× longer, for Hoarfang and Cindervault. Loop seam 0.00°. |

- **BossDeath is the exception to the bob-only rule.** The Hips turn and move. A ground lock over every joint, with a rough body radius per bone, keeps the body on the floor. Horizontally, the Hips are pinned first by the feet, then by the knees once they land, so it pivots over its knees.
- **Holding the last pose:** a non-looped track snaps back when it ends. So holding the death pose needs the player code to freeze the track near the end, for example AdjustSpeed(0) at 2.55 s.
- **Fighting stance:** BossRoar and BossDeath both start from it. BossRoar also ends in it.

# Archer attack clips: first pass (ARI, 2.12.2026, local only, not uploaded)

Archer part of the MAX 2.12 assignment (attack clips for Archer, Mage and Assassin). The clips are authored on the in-game archer rig (`assets/char/archer/char_archer_rig.fbx`) with the warrior pipeline: `art/char/warrior/anims/anim_tools.py`, `warrior_clips.py` and `export_kfs.py`, plus `archer_clips.py`.

They are built headless in the tools-lab toolchain:
- `archer_anims_run.py` (copy of `tools-lab/scripts/archer_anims_run.py`), run via `mcp_call.py blender_python_exec`
- args: `repo`, `out`, `blend`
- a rebuild takes about 10 s

## Format

Same as the Tank (`art/char/tank/anims/README.md`):
- One **Full** clip per action, with `WindupEnd` / `ActiveEnd` in clip-local seconds in `kfs/splits.json`.
- `.rbxmx` KeyframeSequence, Priority Action, 60 keyframes per second.
- No root motion: Root and HumanoidRootNode are never keyed.
- The instance names are BOB's keys.

## Clips

Times are BOB's resolved list (`src/shared/Kits/Archer.luau` over `ArcherKitConfig`), default picks Three / Net / Back.

| Clip | Action | Length | WindupEnd | ActiveEnd | Notes |
|---|---|---|---|---|---|
| `Archer_Combo1` | ArcherShot1 (0.15 / 0.10 / 0.20) | 0.45 | 0.15 | 0.25 | nock, draw to the chin, loose |
| `Archer_Combo2` | ArcherShot2 (0.15 / 0.10 / 0.20) | 0.45 | 0.15 | 0.25 | lower, bow canted 25° |
| `Archer_Combo3` | ArcherShot3 (0.10 / 0.10 / 0.10) | 0.30 | 0.10 | 0.20 | snap shot, wide stance, big follow-through |
| `Archer_Pierce_ChargeStart` | Piercing Arrow, charge entry | 0.25 | — | — | deep draw |
| `Archer_Pierce_ChargeHold` | Piercing Arrow, 1 s hold | 0.80 | — | — | **loop**, trembling full draw |
| `Archer_Pierce_Release` | ArcherPierce (0.10 / 0.10 / 0.50) | 0.70 | 0.10 | 0.20 | recoil back, long recovery |
| `Archer_Net` | ArcherSpecial, Net (0.20 / 0.10 / 0.30) | 0.60 | 0.20 | 0.30 | crouched, bow tipped almost flat |
| `Archer_Escape_Back` | ArcherEscape, Back (0.25 / 0.00 / 0.15) | 0.40 | 0.25 | 0.25 | full backflip in the windup; no Active phase |

All of these stand still, as the kit does (MoveSpeedMultiplier 0).

**Placeholder timings:** every windup and recovery above, the Piercing windup and the Escape seconds are still BOB's placeholders. DANA is setting the final numbers.
- If only the durations change, the runtime absorbs it.
- If the proportions change, edit the key times in `archer_clips.py` and rebuild.

**Not made:**
- The TwoMoving shots (upper body only) and Rain. They are not the default picks.
- A guard. The archer has none.

## The bow

The bow rides the LeftHand bone. ModelSwapConfig sets Hand to LeftHand, and the rigged grip is `LeftGrip * (90, 0, 0)`, which stands the bow upright along the hanging arm at rest.

`archer_clips.py` adds two controls to the warrior pose model:
- `bow`: the left wrist turns so the bow's long axis points that way, upright while drawn.
- `rik`: an IK target for the right wrist, offset from the Head bone, used for the draw anchor.

Both fade to the plain arm directions at rest. A third control, `flip`, rotates the whole body about the hips (the backflip).

The bow in the strips is a preview proxy (`BowProxy`). It is not exported.

## Checks

- **Rest frames:** `rest_frames_ArcherRig.json` comes from the route B dump (`art/models/dump/Characters/ArcherRig.json`) via `art/char/tank/anims/rest_from_dump.py`.
- **Round trip** (exported Transforms re-applied through the Roblox bone chain, compared with Blender's pose): 0 position error and 0° rotation error on all 8 clips.
- **Renders:** `renders/strip_<clip>.jpg` shows every authored key pose. The top row is the front three-quarter view; the bottom row is the side view.

## Known limits of this pass

- The rig's arms are long for its torso. At full draw the right elbow therefore sits out to her right, level with the arrow, not straight behind the shoulder.
- The string side of the real Stormstring bow is not verified. In Studio, check that the string faces her at full draw (a Studio check like the Tank's, with the lock). If it faces away, flip the `bow` directions; that's a one-line change.
- The backflip's legs only half-tuck.

All of these are first-pass poses, to be tuned after an in-game look. The working `.blend` is `C:\Orel claude\tools-lab\work\archer_attack_anims.blend`, outside git.

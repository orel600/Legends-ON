# Mage attack clips: first pass (ARI, 2.12.2026, local only, not uploaded)

Mage part of the MAX 2.12 assignment. The clips are authored on the in-game mage rig (`assets/char/mage/char_mage_rig.fbx`) with the warrior pipeline (`art/char/warrior/anims/`) plus `mage_clips.py`.

They are built headless:
- `mage_anims_run.py` (copy of `tools-lab/scripts/mage_anims_run.py`), run via `mcp_call.py blender_python_exec`
- args: `repo`, `out`, `blend`
- a rebuild takes about 5 s

The format is the same as the Tank and the Archer: one Full clip per action, plus `kfs/splits.json` (WindupEnd / ActiveEnd, clip-local seconds), a `.rbxmx` KeyframeSequence, Priority Action, 60 keyframes per second, and no root motion.

| Clip | Action | Length | WindupEnd | ActiveEnd | Notes |
|---|---|---|---|---|---|
| `Mage_Combo1` | MageCombo1, Staff Shock (0.20 / 0.10 / 0.20) | 0.50 | 0.20 | 0.30 | **upper body only**; forehand arc, right → up → left |
| `Mage_Combo2` | MageCombo2, Staff Shock (0.20 / 0.10 / 0.20) | 0.50 | 0.20 | 0.30 | **upper body only**; backhand arc, left → up → right |

- **Upper body only:** she isn't slowed while casting (the combo has no MoveSpeedMultiplier), so the legs and hips are left to the walk or idle.
- **Timings:** these are BOB's resolved list for the default pick, StaffShock. The windups and recoveries are still placeholders until DANA confirms them.
- **Not made:** the Bolts pick (a thrust and cast) and the other mage actions.

## The staff

The Crystal Staff rides the RightHand bone. The rigged grip is `RightGrip * (90, 0, 0)`: upright along the hanging arm, with the crystal toward the elbow.

That means a flat sideways sweep isn't possible with an unbent wrist. So the clips:
- keep the forearm pointing ahead,
- cock the wrist about 80° (`wmax` 100),
- make the arc a fast wiper in front of her: out to one side, up through the vertical at contact, over to the other side.

If a flatter, wider swing is wanted later, a rigged rest-grip turn for the staff (`RigGripRotationDegrees`, as the Stormrend got on 19.11) would allow it. That is a config change for BOB, and Orel would need to say yes.

The staff in the strips is a preview proxy (`StaffProxy`, 4.5 studs, crystal at +2.1). It is not exported.

## Checks

- **Rest frames:** `rest_frames_MageRig.json` comes from the route B dump via `art/char/tank/anims/rest_from_dump.py`.
- **Round trip:** 0 position error and 0° rotation error on both clips.
- **Renders:** `renders/strip_<clip>.jpg` shows the key poses. The top row is the front three-quarter view; the bottom row is the side view.

The working `.blend` is `C:\Orel claude\tools-lab\work\mage_attack_anims.blend`, outside git.

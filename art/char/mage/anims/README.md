# Mage attack clips: first pass (ARI, 2.12.2026, local only, not uploaded)

Mage part of the MAX 2.12 assignment. The clips are authored on the in-game mage rig (`assets/char/mage/char_mage_rig.fbx`) with the warrior pipeline (`art/char/warrior/anims/`) plus `mage_clips.py`.

They are built headless:
- `mage_anims_run.py` (copy of `tools-lab/scripts/mage_anims_run.py`), run via `mcp_call.py blender_python_exec`
- args: `repo`, `out`, `blend`
- a rebuild takes about 5 s

The format is the same as the Tank and the Archer: one Full clip per action, plus `kfs/splits.json` (WindupEnd / ActiveEnd, clip-local seconds), a `.rbxmx` KeyframeSequence, Priority Action, 60 keyframes per second, and no root motion.

| Clip | Action | Length | WindupEnd | ActiveEnd | Notes |
|---|---|---|---|---|---|
| `Mage_Combo1` | MageCombo1, Staff Shock (0.20 / 0.10 / 0.20) | 0.50 | 0.20 | 0.30 | **upper body only**; flat forehand sweep, right → front → left |
| `Mage_Combo2` | MageCombo2, Staff Shock (0.20 / 0.10 / 0.20) | 0.50 | 0.20 | 0.30 | **upper body only**; flat backhand sweep, left → front → right |

- **Upper body only:** she isn't slowed while casting (the combo has no MoveSpeedMultiplier), so the legs and hips are left to the walk or idle.
- **Timings:** final (DANA, `docs/concept/kit-timings-final.md`): 0.20 / 0.10 / 0.20.
- **Not made:** the Bolts pick (a thrust and cast) and the other mage actions.

## The staff (second pass, 2.12: the new grip)

BOB's fix/mage-staff-grip @55c77ea gives the staff a rigged rest turn: `RigGripRotationDegrees` (-44.59, -90, 0). QUINN measured the crystal axis at rest (test/doorway-kite @cc1cf96): body space (-0.04, +0.79, -0.61), so **up and forward**, 1.51 studs above the hand. The preview proxy (`StaffProxy`, 4.5 studs, not exported) is set to exactly that direction.

With the crystal up and out of the fist, the sweeps are now **flat side arcs** at chest-to-head height. The first pass was an overhead wiper, forced by the old along-the-forearm grip.
- **Combo1:** crystal out to her right → up through the front at contact → over to her left.
- **Combo2:** the mirror.

The forearm leads, and the wrist turns the staff (`wmax` 70).

## Checks

- **Rest frames:** `rest_frames_MageRig.json` comes from the route B dump via `art/char/tank/anims/rest_from_dump.py`.
- **Round trip:** 0 position error and 0° rotation error on both clips.
- **Renders:** `renders/strip_<clip>.jpg` shows the key poses. The top row is the front three-quarter view; the bottom row is the side view.

The working `.blend` is `C:\Orel claude\tools-lab\work\mage_attack_anims.blend`, outside git.

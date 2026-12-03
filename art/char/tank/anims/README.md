# Tank attack and state clips: first pass (ARI, 2.12.2026, local only, not uploaded)

This is plan C of `docs/art/character-animation-gap.md`. The clips are authored on the in-game tank rig (`assets/char/tank/char_tank_rig.fbx`) with the warrior pipeline: `art/char/warrior/anims/anim_tools.py`, `warrior_clips.py` and `export_kfs.py`.

They are built headless in the tools-lab toolchain:
- `tank_anims_run.py`, run via `mcp_call.py blender_python_exec`
- args: `repo`, `out`, `blend`

**No weapon in hand.** The Storm Maces stay crossed on the back, by Orel's standing order, so the tank fights with fists and forearms.

## Format (MAX 2.12)

There is one **Full** clip per attack. The two split numbers per clip are in `kfs/splits.json`: `WindupEnd` and `ActiveEnd`, in clip-local seconds.
- The KeyframeMarkers `StrikeStart` and `RecoverStart` are for authoring only. Nothing depends on them at runtime.
- State clips (charge, guard) have no split numbers.
- Clip format: `.rbxmx` KeyframeSequence, Priority Action, 60 keyframes per second.
- No root motion: Root and HumanoidRootNode are never keyed.

| Clip | Action (TankKitConfig) | Length | WindupEnd | ActiveEnd | Notes |
|---|---|---|---|---|---|
| `Tank_Combo1` | Rod Strike 1: right hook | 0.50 | 0.20 | 0.30 | |
| `Tank_Combo2` | Rod Strike 2: left hook (exact mirror) | 0.50 | 0.20 | 0.30 | |
| `Tank_Combo3` | Rod Strike 3: two-fist hammer (knockdown) | 0.95 | 0.35 | 0.45 | |
| `Tank_EarthBreaker_ChargeStart` | Charging, entry | 0.20 | — | — | fists raised high, crouched |
| `Tank_EarthBreaker_ChargeHold` | Charging, hold | 0.80 | — | — | **loop** |
| `Tank_EarthBreaker_Release` | Earth Breaker (InPlace): rise, both fists slam the ground | 0.85 | 0.15 | 0.25 | |
| `Tank_Hook` | Chain Hook (Long, PullEnemy): sling throw, then yank | 0.70 | 0.30 | 0.40 | |
| `Tank_Throw` | Throw: heave from overhead (Active = the 0.4 s flight) | 0.90 | 0.10 | 0.50 | |
| `Tank_Guard_Raise` | Guarding (X), raise | 0.15 | — | — | **upper body only** |
| `Tank_Guard_Loop` | Guarding (X), hold | 1.20 | — | — | **loop, upper body only** |

The phase times are copied from `TankKitConfig` as it stands on `integrate/unify-1202` @964ad37. If BOB's numbers differ, only the key times in `tank_clips.py` change, and a rebuild takes about 10 s.

## Checks

- **Rest frames:** `rest_frames_TankRig.json` comes from the route B Studio dump (`art/models/dump/Characters/TankRig.json`) via `rest_from_dump.py`.
  - The same method applied to SwordFighterRig reproduces the Studio-measured warrior file to 6e-7.
- **Round trip** (exported Transforms re-applied through the Roblox bone chain versus Blender's pose): 0 position error and 0° rotation error on every clip.
- **Renders:** `renders/strip_<clip>.jpg` shows every authored key pose. The top row is the front three-quarter view; the bottom row is the side view.
- **Studio check (2.12.2026, no upload, nothing saved):** a temporary clone of `TankRig` (ARI_TankPreview, removed afterwards) played
  locally registered KeyframeSequences (`kfs_to_luau.py` data). Combo1 at the strike (0.30 s) and the Earth Breaker slam (0.25 s)
  match the Blender poses: `renders/STUDIO_Combo1_strike.jpg`, `renders/STUDIO_EarthBreaker_slam.jpg`. Combo1 RightHand bone
  lands 2.8 studs in front and 1.7 up from the root, as authored. Edit mode needs `Animator:StepAnimations` to show a pose.

## Known limits of this pass

- The big shoulders stretch when both arms go fully overhead (Combo3 windup, Earth Breaker charge). This is a skin-weight limit of the rig, not of the clip.
- The Earth Breaker fists stop short of the floor because the tank's arms are short for its height. It still reads as a slam.
- These are first-pass poses for review. Timing and feel are to be tuned after an in-game look.

The working `.blend` (all actions) is `C:\Orel claude\tools-lab\work\tank_attack_anims.blend`, outside git.

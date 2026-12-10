# Warrior AAA overhaul: evidence package and Execution Interview (2026-12-10)

Branch `art/warrior-aaa`. Nothing is merged into main and nothing is published.

## Film

`creative-work/warrior-aaa/film8/warrior-aaa-ingame.mp4` (23 s, 1920x1080, with sound).
- **Left:** each move on the armoured Stormforged hero in the real game, with its own sound and the music muted.
- **Right:** the same move's effect layers, in the vfx-designer contact grid from the Baseplate takes. Each pane is labelled with its layer and the skill that built it.

Per move: `film8/out/{Z,X,C,V,B,G,F}.mp4`.

## DONE checklist

| Item | State | Proof |
|---|---|---|
| Model and armour (blender-3d-modeler) | done | Stormforged set, mounts in `assets/char/warrior/armor_stormforged` |
| Body motion, 25 clips with markers (rig-animator) | done | `phase2-animation.md` |
| Moon Animator 2 check | done, with one finding (below) | phase8 test notes, `film8/evidence/moon2_*.png` |
| VFX on the markers, 7 moves plus guard/block (vfx-designer) | done | `grid2/*_grid.mp4`, phase8 tests |
| Sound, 16 sounds from 36 real recordings (sfx-designer) | done | `creative-work/warrior-aaa/sfx/`, 48 group uploads |
| Bold hit text (ui-designer) | done | checked in game on all 7 moves |
| Camera kicks and Skyfall look-up beat (cutscene-designer) | done | measured in game |
| Marker sync map | done | `phase7-sync-map.md` |
| Group uploads (74 assets) and preload | done | `art/vfx/warrior-aaa/` upload log |
| In-game tests | PASS | `tests/studio/2026-12-10-warrior-aaa-phase8.md` |
| stylua / selene / rojo build | clean | gates run before each commit |
| No old VFX left in anything touched | checked | red rest glow, the library overlay and the WN5 guard were removed |

## Execution Interview

**Which skill built which layer?**
- **blender-3d-modeler:** the armour, the crescent mesh, the field blades, the sword of light and the stone chips.
- **rig-animator:** every body clip and its Windup / Swing / Hit / Pulse markers.
- **vfx-designer:** the ground sigil and gathering forks (L1), the blade sweeps (L3), the runes and blade lightning (L4), the ray star, rings and sparks (L5), and the light, dark beat and cooling (L7).
- **sfx-designer:** metal greatsword plus sharp electric sounds on every beat.
- **ui-designer:** the hit text.
- **cutscene-designer:** the camera kicks and hit-stop, plus the Skyfall beat.

**What changed in shared code?** Three files, each gated on the Warrior class and `WarriorFXConfig.Storm`:
- `VFX/Library/Bindings.luau`: skips Warrior bindings while Storm is on.
- `WarriorFX.luau`: guard and block.
- `WarriorRestFX.luau`: rest tints.

No other class, monster or boss file was touched.

**What did not change?** Damage, range, hitboxes, cooldowns, attack speed, timing, movement and jump. The W10 benchmark data is also unchanged.

**Rollback:** set `WarriorFXConfig.Storm = false`, or `git revert` the Phase 8 commits.

**Not tested:**
- two players at once;
- a real phone (Device Simulator);
- a published place with "Allow Mesh / Image APIs" off;
- Warrior-only footsteps (the shared footstep system was left alone on purpose).

**Weak points, said plainly:**
- On the wide camera, V, B and G are quieter in the raw take (loudness was evened out in the film).
- In the parry take the dummy jumps away, because the test harness moves it.
- Moon Animator 2 can open the clips only through a copy with the classic root pose. The game clips use the new avatar-joint pose tree.

**Next, on Orel's approval:** QA on the branch, then merge to main and save to the test place. Production stays with Orel and Nir.

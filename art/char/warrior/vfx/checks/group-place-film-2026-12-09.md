# Warrior rune VFX: group test place film, 2026-12-09

Place: group test place (LegendsOn), branch art/warrior-overhaul synced over Rojo, real armoured Warrior (KitArmor + KitWeapon), Studio Play, 60 fps.
Moves driven with `/dbg wfx special|charge|whirl|cry|skyfall|guard|blocked|parry` through the Test_Dbg hook.
Place restored to main 53b58570 afterwards (checked: no WarriorRune, no Rune config, no Test_Dbg hook).

Side by side (approved pick left, game right, hit frames aligned, each move once with pick sound and once with game sound):
creative-work/warrior-vfx/film/warrior_vs_pick.mp4 (outside the repo).

## Errors
None in the console during the takes.

## qa.py (vfx-designer gates), game half only
| Move | motion | picture |
|---|---|---|
| WN4 Lunge | pass (pop at the invert flash) | FAIL blown 42% white |
| WN3 Charge+spin | pass (pop at the invert flash) | FAIL blown 55% white |
| Whirlwind | pass | FAIL near-black 9% |
| Battle Cry | pass | FAIL near-black 12% |
| Skyfall | pass | FAIL blown 41% white |
| Guard/blocked | pass | FAIL near-black 12% |
| Parry | pass | FAIL near-black 5% |

The picture gate measures the reference tone of a dark stage. The approved pick itself fails the same gate at its peak (99% coverage at the full-frame invert flash, WN3/WN4/WSKY), so "blown" is the ported invert flash.
"Near-black" fails because the game is a daylight town stage, not the pick's black stage.
Neither is a defect in the port. Kept 1:1 with the pick.

## Open
- Battle Cry rings read pinker/whiter than the pick on a bright ground.
- Guard hold reads weaker than the pick in daylight.
- rig-animator / Moon Animator 2 pass on the attack clips not done yet.

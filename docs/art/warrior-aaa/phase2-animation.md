# Warrior AAA, Phase 2: body motion (rig-animator)

Status: COMPLETED for the Warrior (2026-12-10). Branch `art/warrior-aaa`.

## Skill and workflow

- Skill: `rig-animator` (invoked with the Skill tool), full workflow: scan of the Stormforged rig
  (LegendsOn model 104873130011074, skinned single mesh, R15-named bones) -> motion sheets -> `anim.py bake`
  (contact sheet, motion picture, qa.json; all 25 clips 0 FAIL) -> push into an empty Baseplate
  (`WarriorAAAAnimBaseplate.rbxl`) -> `spar` + `film` of the combo against a dummy -> export to `.rbxmx`.
- Work files (outside the repo): `creative-work/warrior-aaa/anim/` (sheets, out/, film/, export/).
- Moon Animator 2 can open every clip: each is key poses on shared keyframe columns with Roblox easing.

## Clips (art/char/warrior/anims/kfs/WAAA_*.rbxmx, uploaded to group 1009357979)

| Clip | Asset id |
|---|---|
| WAAA_BattleCry | 113817949918559 |
| WAAA_Block_Impact | 71060977303419 |
| WAAA_Combo | 75791852857083 |
| WAAA_Death | 130810669306981 |
| WAAA_Dodge | 116736776667580 |
| WAAA_Fall | 118233320203098 |
| WAAA_Guard_Loop | 134606764999789 |
| WAAA_Guard_Raise | 108111935894853 |
| WAAA_HitReact | 120988125625102 |
| WAAA_Idle | 124911223932626 |
| WAAA_Jump | 108783865228532 |
| WAAA_Knockback | 74141375245460 |
| WAAA_Land | 75225474263228 |
| WAAA_Lunge | 81688861946653 |
| WAAA_Parry | 104302267226674 |
| WAAA_Run | 101653230530883 |
| WAAA_Skyfall | 113739448722730 |
| WAAA_Spin_Charge | 119380549397855 |
| WAAA_Spin_Release | 115614989040598 |
| WAAA_Sprint | 126997238407018 |
| WAAA_Stagger | 102148377338137 |
| WAAA_Turn_L | 136697960814459 |
| WAAA_Turn_R | 89691669387589 |
| WAAA_Walk | 74910691210855 |
| WAAA_Whirlwind | 98066812837302 |

The old `Warrior_*` clips and their ids are untouched (rollback: restore the previous `Kits.Warrior` block
from git history; nothing else changes).

## Timing (no gameplay timing moved)

Every Hit marker sits on the server's own windup time (phase0-audit.md), so each segment plays at 1x:

| Move | Hit (s) | Server windup | Other markers |
|---|---|---|---|
| Combo hit 1 / 2 / 3 (one clip) | .15 / .55 / 1.05 | .15 / .15 / .25 from each segment start (.0 / .4 / .8) | Windup, Swing, Footstep |
| WN4 Piercing Lunge | .25 | .25 | Windup .025, Swing .225, Footstep .285 |
| Charged spin release | .10 | .10 | Windup, Swing |
| WS1 Whirlwind | .133 (first pulse) | .12 | Swing .13/.35, Pulse .37 |
| WS2 Battle Cry | .20 | .20 | Windup |
| WS3 Skyfall Blade | .60 | .60 | Swing .525, Footstep .625 |
| Parry | .117 | (parry window .2) | |

## Wiring (Warrior only)

- `AnimationConfig.Kits.Warrior`: combo, lunge, charge, skills, parry, guard states, `Locomotion`
  (idle, walk, run, jump, fall), `OwnRun = true`, new `Reactions` table.
- `CharacterAnimator`: `locomotionFor` skips the shared `RunClip` only for a kit with `OwnRun`;
  `hookReactions` / `playReaction` play a kit's `Reactions` clip on: CombatEvent `Hit` (Hit),
  `Guarded` (Blocked), `Parried` (Knockback on the parried attacker), `StaggeredUntil` (Stagger),
  `KnockdownUntil` (Knockdown, then GetUp), `Humanoid.Died` (Death, held on its last pose), Landed (Land).
  A kit with no `Reactions` plays nothing, so the other classes do not change.
- `Stride.Kits.Warrior` 1 -> 0.84: playback speed of the run only (the new run covers 15.9 studs/s at 1x;
  16 studs/s * Animate's 1.2 needed 0.84 to keep the feet planted). WalkSpeed is unchanged.
- `FastEntryClips`: `WAAA_Guard_Raise` (its raise is the guard's own 0.15 s).
- `SampleMovePaths` regenerated from `art/char/sample_moves/root/WAAA_*.json` (zero root motion).

## In-game check (WarriorAAA_v3.rbxl, armoured Stormforged hero, KitSelect Warrior)

PASS (seen playing on the hero's rig, server states in step):
idle, walk, run (16 studs/s), combo x3, Lunge, charge coil -> spin release, guard raise -> loop,
Whirlwind, Battle Cry, Skyfall (leap), hit reaction (TestStrike from a dummy), block impact (guard held),
stagger (StaggeredUntil), death (plays, then holds).

NOT TESTED yet: Knockback (needs a parry by an enemy), Knockdown/GetUp, jump/fall/land loop on uneven
ground, phone. Authored but not wired (no gameplay trigger exists; adding one would add mechanics):
Sprint, Dodge, Turn_L, Turn_R.

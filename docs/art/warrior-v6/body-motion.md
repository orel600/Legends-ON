# Warrior V6 body motion (2026-12-11)

Built with rig-animator on the V6 skeleton (`creative-work/warrior-v6/rig/v6.json`), checked in Moon Animator 2
(WarriorAAAAnimBaseplate, WarriorMoonCheck, classic-root copy), uploaded to the LegendsOn group, wired on
art/warrior-aaa. No gameplay number changed (WalkSpeed, JumpPower, hitboxes, combat timing, Stride.Kits.Warrior 0.84).

| Clip | Id | Skill step | What changed |
|---|---|---|---|
| V6_Run (not wired: Orel 12-11 kept Nir's shared run) | 71835586320098 | rig-animator `gait --style run` + sword-carry arm, `bake`, `push --exact` | stride matched to 16 studs/s at the V6 visual's 1.25 scale |
| V6_Walk | 93543748132686 | rig-animator `gait --style walk`, same | stride matched to walk speed |
| V6_Knockdown | 110768913896556 | rig-animator hand sheet (hit, stumble, drop, kneel on the planted sword, breath) | replaces WAAA_Death as the knockdown; held until GetUp |
| V6_GetUp | 78289564082920 | rig-animator hand sheet (push off the sword, rise, set, stance) | replaces WAAA_Land as the get-up |

Sheets: `art/char/warrior/anims/sheets-v6/`, rbxmx: `art/char/warrior/anims/kfs/V6_*.rbxmx`.

## Measured in Play (WarriorV6_build, armoured V6 hero, real character controller)

Share of frames where a foot is planted (world speed near zero), at the game's own playback rate:

| | old (WAAA, 12-10) | new (V6) |
|---|---|---|
| Run at 16 studs/s | 9-11 % | 31-35 % |
| Walk at 6.5 studs/s | 36-48 % | 45-53 % |

Knockdown: KnockdownUntil set for 1.4 s from the server: the hero stumbles, drops to one knee on the sword, holds,
then GetUp takes over (CharacterAnimator stops the held knockdown track with a 0.08 s fade).

## Bake checks
- V6_Knockdown: passed, 1 warning (left foot dips 0.03 hip heights at 0.27 s); push worst error 10.6 deg.
- V6_GetUp: passed; push worst error 12.1 deg.

## Not changed / not built
- Idle, jump, fall, land, guard, block impact, hit react, stagger, knockback, death stay the 12-10 rig-animator
  clips (they play on the same skeleton; no slide problem since the feet stay planted).
- Sprint, dodge and turn-in-place have no gameplay trigger for the Warrior; adding one would add mechanics.

## Orel 12-11: keep Nir's run
The Warrior runs on Nir's shared run again (`RunClip` 616117076, Stride.Kits.Warrior back to 1 as on main).
The V6 walk keeps its own stride through the new `Stride.WalkKits.Warrior = 0.84`. Checked in Play: running
plays 616117076 at 1.17, walking plays V6_Walk at 0.81.

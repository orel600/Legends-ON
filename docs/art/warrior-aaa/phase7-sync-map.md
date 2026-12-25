# Warrior AAA phase 7: marker sync map

One clock per move: the WAAA clip's own KeyframeMarkers (rig-animator, phase 2). Every VFX layer (vfx-designer, phase 3),
every sound beat (sfx-designer, phase 4), the hit text (ui-designer, phase 5) and the camera (cutscene-designer,
phase 6) hangs off those markers. Nothing runs on a client timer, and no gameplay value is read or changed.

Times are seconds from clip frame 0. Sound: one file per move, started at clip frame 0 (C is two files: the charge
loop from 0, the release at Spin_Release frame 0). The delivered OGGs have about 25-28 ms of leading silence trimmed, so
each sound starts about that much early. That is inside the 6-32 ms "hit lands early" window measured on the films.

| Move (clip, length) | Marker | t | VFX layers (Storm / KitWarrior) | Sound beat (file) | Hit text | Camera |
|---|---|---|---|---|---|---|
| Z Basic Combo (1.9) | Windup | 0.03 / 0.43 / 0.83 | L1 small rune + gather | notch + cloth (warrior-z-combo) | - | - |
| | Swing | 0.13 / 0.53 / 1.02 | L3 crescent + blade crackle (L4) | swing air + electric | - | - |
| | Hit | 0.15 / 0.55 | L4 small rune, L5 ray star, sparks, chips, L7 light | steel hit + zap + body | cyan number | small kick, no hit-stop |
| | Hit (finisher) | 1.05 | L4 big sigil, L5 big impact + rising rings, L7 dim + light | heavy steel + sub + sparks (loudest with G) | ice number + BREAK | strong kick + lens + hit-stop |
| | Footstep | 0.33 / 0.65 / 1.09 | - | armoured step | - | - |
| X Piercing Lunge (1.0) | Windup | 0.025 | L1 rune + gather | charge notch (warrior-x-lunge) | - | - |
| | Swing | 0.225 | L3 streak (width 0.7, life 0.26) | lunge air + zap | - | - |
| | Hit | 0.25 | L4 rune 2.6, L5 impact 1.5 big + 5 chips, L7 | steel hit + ARC + sub | PIERCE | strong kick + hit-stop |
| | Footstep | 0.285 | - | plant step | - | - |
| C Charge Spin: charge (0.8) | (none) | 0-0.8 | L1 gather + body forks, L4 crackle | charge loop + static (warrior-c-charge) | - | - |
| C Charge Spin: release (1.0) | Windup / Swing / Hit | 0.025 / 0.065 / 0.1 | L3 crescent ring, L5 impact, L7 | release swing + steel + sub (warrior-c-release) | SPIN | strong kick + hit-stop |
| V Whirlwind (1.2) | Windup | 0.03 | L1 sigil | wind-up jingle (warrior-v-whirlwind) | - | - |
| | Swing | 0.13 / 0.35 | L3 blade field, two waves | two swing waves | - | - |
| | Hit / Pulse | 0.133 / 0.37 | L5 per wave, L7 | steel + zap per wave | WHIRLWIND once, then numbers | strong kick per wave (multi-target de-dup) |
| B Battle Cry (1.2) | Windup / Hit | 0.03 / 0.2 | L1 huge sigil, L4 sky ring, L5 shockwave | shout-free metal + electric burst (warrior-b-battlecry) | BATTLE CRY (if it hits) | strong kick |
| G Skyfall (1.5) | Windup | 0.025 | L1 pillar + sigil, L3 light sword in the sky | rising charge (warrior-g-skyfall) | - | look-up beat starts (pitch +8 deg by 0.45) |
| | Swing | 0.525 | L3 sword falls | drop whoosh | - | held at the top |
| | Hit | 0.6 | L5 ground + shatter + chips, L4 rune, L7 dim | heavy steel + earthquake + rubble (loudest) | SKYFALL | drop kick + rumble + hit-stop |
| | Footstep | 0.625 | - | land | - | - |
| F Parry (0.55) | Hit | 0.11667 | L4 small rune, L5 sparks, L7 | parry ring steel (warrior-f-parry) | - | small kick |

Body motion sounds (sfx-designer): steps 1-4 on Footstep markers of walk/run/sprint, dodge, land, guard, block.

## Files

- VFX: vfx/kit/scripts/luau/Storm.luau, KitWarrior.luau (creative-work; port pending, phase 8).
- Sound: creative-work/warrior-aaa/sfx/roblox/*.ogg + *Sfx.luau players (upload pending, group key).
- Hit text: src/client/VFX/WarriorHitText.luau, src/shared/Config/WarriorHitTextConfig.luau.
- Camera: src/client/VFX/WarriorCamera.luau, HitFeedback.luau Warrior branch, WarriorFXConfig.Kicks.

## Rollback

- Hit text: remove the WarriorHitText branch in CombatFeedback (one `if`), or revert its commit.
- Camera: WarriorFXConfig.Kicks = false.

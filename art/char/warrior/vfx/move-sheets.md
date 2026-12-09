# Warrior (Stormguard) VFX: move sheets, the approved pick ported 1:1

Made with the vfx-designer skill (reference-to-moveset.md, modern-look.md, art-direction.md), the same way as the
Tank (art/char/tank/vfx/move-sheets.md, src/client/VFX/TankRune.luau).

**Reference = the approved pick, not a new design.** docs/concept/picks-final.md: anime look = Neon Toon (look 2)
for all classes, Anime 3D impact style C, the Warrior's approved WN1-WN6 look. The sample is
`art/vfx/class-preview-3d` on branch `claude/project-thread-ot3xmq`: warrior.js (`W = 'A'`, the WN moves, way
"storm"), engine.js (hit / crunch / darkCore / burst / ring / beam / trail, look 2 = `toonHits` + `lookPost`),
toon.js (the impact crown, cup, jagged rings, spikes), tex2.py + tex/ (the sprites). Every layer below is a row of
that code, rebuilt as a Roblox system. Nothing is invented; where the sample draws with a shader the port bakes the
same shader into the texture (the look-2 bands: black core, set colour, white-hot edge).

The basic combo (WN1 / WB) is NOT in this pass: it is the separate WB B (Thunder Blade) overhaul, waiting on Nir.

## The kit idea in one sentence (from the sample's own comment)
"The Warrior's character: weight. Every move winds up low, commits the whole body, overshoots and skids to a stop."
Every blow is a red body with a black core and a cyan cutting edge; white only at the instant of contact.

## Colour as meaning (warrior.js ways.storm)
| colour | means | where |
|---|---|---|
| red #FF1A2E (main) | the blade's force, the body of every layer | swoosh body, rings, beams, crack, dark-core rim, toon volumes |
| cyan #4DE8FF (hot) | the cutting edge, heat, the guard | swoosh edge, hot rings, embers, hex sigil, tip glow |
| white #FFFFFF (core) | contact, 1-3 frames | flash, snap sparks, parry ring + shell, beam cores |
| purple #8A2BFF (acc) | stun / stagger only | stars over the struck |
| black #04050C / #05060C | what the force leaves | the look's band cores, dark core, smoke, toon fill |
| gold #FFE9A0 | the Skyfall blade of light only | its beam core |

## The recipe (engine.js, look 2)
- `hit()` on every blow: crunch (white snap sparks, black smoke kick, contrast spike, dark core), a second dark core,
  one white flash, red / purple sparks + cyan embers, the red slash flipbook (0.3 s), a red tint.
- `toonHits()`: big hits get the toon impact (crown + cup + 2 jagged rings + spikes, size 1.35) on the ground under
  the target and **2 inverted frames** at 30 fps; small hits get the small one (spikes + 1 ring, size .55) at chest
  height facing the hero, no invert.
- `pring()`: a flat ring of red / cyan particles flying out + one thin hot ring.
- Rings, beams, trails and decals are opaque banded (normal blending, no bloom: `lookPost` caps it), particles are
  flat colour x alpha.
- Camera: shake / contrast / tint / desaturation numbers come straight from each move's `post.*` lines.

## Systems used (the skill's five, all in every move)
| sample piece | Roblox system | texture (LegendsOn group) |
|---|---|---|
| ring() (red / white / cyan) | SurfaceGui decal on a flat part, 2x2 band-level sheet | w_ring_red, w_ring_white, Tank ring_acc (same cyan) |
| beam() streaks, blade of light | Beam, banded strip | w_beam_red, w_beam_white, w_beam_gold, Tank beam_acc |
| trail() swoosh (blade) | Trail on two attachments along the blade | w_trail_red (body), Tank trail_acc (edge) |
| decal('crack'), decal('hexsigil') | SurfaceGui decal, 2x2 band levels | w_crack_red, w_hexsigil_cyan |
| burst ember / smoke / flash / shard / slash / star | ParticleEmitter:Emit | Tank ember, smoke, flash (white masks); w_shard, w_slash, w_star |
| darkCore / sphere | black Ball + rim billboard / Neon Ball | w_core_rim_red |
| TOON.impact | MeshParts (toon.js geometry) + Highlight | Tank toon meshes (colour-free, group owned) |
| rockBurst | anchored slate chips on a ballistic path | - |
| afterimage | snapshots of the hero's limbs, Neon red, fading | - |
| post (shake, invert, contrast, tint, sat) | ColorCorrection + camera shake (local screen only) | - |
| light | one PointLight per blow | - |
| P.glow (blade tip) | BillboardGui on the blade tip | Tank ember mask |

## Timing rule
The sample's moves are 2.4-3 s cards with their own pose. In the game the clip and the server own the timing
(Orel 12-04: VFX follow the clip, not the sample's absolute times). Each layer is re-based on the game moment that
matches its sample beat: the sample's hit time `h` = the game's strike (Hit marker / ActionState Active), beats
before `h` run in the windup (AttackStarted), the held parts follow the held state (Charging, Guarding).
No damage, hitbox, range or cooldown number changes; sizes follow the move's real reach where the sample has
enemies at a set distance (WN3 ring at 3.6 units = the spin's 7-stud radius, Whirlwind 9).

## WN2 hit (every Warrior blow except the combo: skills, Rising Cut, Overhead, Lunge, Whirl, Skyfall)
Ideas: A. the sample's hit() + toon impact (chosen: it IS the pick). B. the old WN2 flipbook (camera-facing
recording: removed). C. none.
| t | beat | layers (big / medium / small) |
|---|---|---|
| 0 | contact | white flash flipbook (1), crunch: 8 white snap sparks + 6 black smoke puffs, dark core 1.2 pw (rim red) |
| 0 | body | 2nd dark core .9 pw, red slash flipbook 1.8 pw (0.3 s), 12 pw red->purple sparks + 6 cyan embers |
| 0 | toon | small: spikes + 1 jagged ring facing the hero at chest; big (pw >= 1): crown, cup, 2 rings, spikes on the ground |
| 0-0.07 | post | big: 2 inverted frames; contrast punch, red tint .1 pw, a 0.25 s PointLight |
Big: toon volume. Medium: slash + dark core. Small: sparks, embers, smoke.

## WN3 charged Whirlwind (Q2 Spin pick; also the Whirlwind skill's release)
| t (sample) | game moment | layers |
|---|---|---|
| .15-.85 drag | while Charging | 3 cyan->red sparks every 0.05 s scraping off the floor at the blade tip + a red glow there |
| .1-.8 charge | while Charging | red ring at the feet shrinking 1.6 -> .8 (alpha up), cyan tip glow growing, desaturation .25 |
| .88-1.45 whirl | strike +0 .. +0.55 | swoosh (red body + cyan edge trails on the blade, width 1.4), cyan ring 3.9 at waist + red ring 3.4 (w .2) |
| 1.0 / 1.25 | each hit | hit() on each target (.5 / .9 pw) |
| 1.25 / 1.33 | strike +.37 / +.45 | pring 6 (32) and 4 (22) on the floor |
| 1.3 | strike +.42 | 18 black smoke puffs, hemisphere |
| 1.6-1.85 | strike +.72 | shake .12 |
Whirlwind skill: no charge; the whirl, rings, prings and smoke at its strike, scaled to its 9-stud radius.

## WN4 Piercing Lunge (Q3 Lunge pick)
| t | game moment | layers |
|---|---|---|
| .1-.6 | windup | cyan glow growing at the blade tip, red ring at the feet shrinking 1.4 -> .8 |
| .6-1.0 | strike (dash) +0 .. +.4 | 6 red afterimages of his body (every .03 s), swoosh |
| .62-1.02 | strike +0 .. +.4 | the streak: red beam 1.3 wide + white core .3 from the dash start to 1.5 ahead of him, fading |
| .72 | the hit | hit() 1.2 pw (big: toon impact + invert), pring 2.6 facing the dash |
| .85-1.25 | strike +.25 .. +.65 | skid: black smoke puffs + cyan embers kicked behind his feet |
| .9-2.2 | after the hit | 3 purple stagger stars turning over the struck |

## WN5 Guard (hold) and a blocked hit
| t | game moment | layers |
|---|---|---|
| 0-.2 on | Guarding starts | red glow along the blade (billboard on the blade's middle, .25 alpha) |
| each blow | Guarded | crunch .6 at the blade, 10 cyan->red shards, the cyan hex sigil growing .7 -> 2 facing the attacker, red ring .3 -> 1.8, black smoke at the feet |
| after a blow | Guarded +0 .. 1.2 | a red / purple skid trail on the floor behind his feet |
The old bubble (ForceField sphere / WN5 flipbook) is removed.

## WN6 Parry
| t | game moment | layers |
|---|---|---|
| .62 | Parried | at chest height toward the attacker: white ring .3 -> 3.5 + red ring .3 -> 2.7 (w .12), a white shell .4 -> 1.2, crunch 1, 22 sparks (1.2 pw), pring 2.8; screen: bright flash .2 then desaturate .3 -> 1 over .5 s |
| .8-2.3 | Parried +.2 | 3 purple stun stars turning over the attacker |
| 1.2 | his riposte | (its own action: hit() as above) |

## Battle Cry (WCRY)
| t | game moment | layers |
|---|---|---|
| .3-.55 | windup | 10 black smoke puffs at the sword point on the floor |
| .55 | strike | 3 roar waves .14 s apart: red floor ring .5 -> 7.5 + an air ring at head height .4 -> 4.9 facing out (red / cyan / red); crunch .8 at the chest; pring 6.5 on the floor; blur-like zoom, shake .2, red tint .2 |
| .55+ | fury (buff time) | rising red -> orange embers round him (4 every .1 s), a pulsing red afterimage aura, cyan-red blade glow 1.5 |

## Skyfall Blade (WSKY)
| t | game moment | layers |
|---|---|---|
| .45-.6 | windup start (takeoff) | 14 black smoke puffs, hemisphere, at the takeoff spot |
| .55-1.3 | the leap (windup) | 5 red afterimages every .04 s |
| .75-1.5 | windup 35 % .. strike +.25 | the blade of light: red beam .9 + gold core .3 along the blade, growing 1 -> 4.5 units, a gold glow |
| 1.05-1.35 | strike -.2 .. +.1 | swoosh, width 2 |
| 1.25 | landing (strike) | hit() 1.5 pw (big), pring 7 + 4.5, red crack decal 4.2, 14 rocks with red glow, 22 smoke puffs, cyan ring .5 -> 8.5, red squashed dome .5 -> 4; shake .35, contrast 1.4, red tint .25, invert |

## A/B (two systems for one layer)
- Shock rings: A = banded SurfaceGui decal (the Tank's approved path, chosen), B = the toon Ring mesh. A is used for
  the sample's ring(); B only inside the toon impact, as the sample does.
- Swoosh: A = two Roblox Trails on the blade (chosen: a real trail follows the clip's real swing), B = a Beam arc.

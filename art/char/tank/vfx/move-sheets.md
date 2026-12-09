# Tank (Voidwarden) VFX: move sheets

Made with the vfx-designer skill's method (references/reference-to-moveset.md, modern-look.md, art-direction.md):
three ideas per move, one chosen, beats on the move's own clock, big / medium / small layers, a palette whose
colours mean something, art from the skill's painted library (assets/library), geometry drawn in code.
Timings come from TankKitConfig (unchanged; no gameplay number moves).

## The kit idea in one sentence
The Tank is a wall that the void leans on: every blow is born as a white-cyan crack, swells void purple, and dies
as black ink and dust on the ground.

## Colour as meaning
| colour | means | where |
|---|---|---|
| white-cyan (5FE6FF), 1-3 frames only | contact, the instant of force | hit flash, crack seams at birth, shock ring birth |
| void purple (8A2BFF) | living force | bursts, slashes, tendrils, rune light |
| black ink (05030A) | what the force leaves | ink twin behind every bright burst, ink smoke, void core, cooled cracks |
| slate (2A2533 / 4A4256) | the ground itself | rocks, rubble, dust |

## The recipe (skill modern-look 9, ink fire, applied to void)
- Neutral sprites, colour by life: born white-cyan, purple, dying black; LightEmission 0 on the dark layers.
- A black twin behind each bright burst (same sprite, ink, a little bigger, lower ZOffset): reads on the bright town.
- One-shot bursts that grow from 0 and snap to full in 2-3 frames; contact flashes live 0.03-0.1 s at Brightness 12-18.
- Flat things lie flat: shock rings are flipbooks on the ground plane (VelocityPerpendicular), cracks are floor decals.
- Strokes face the camera (+-0.95 rad tilt at most); thin and fast reads as a cut, slow and fat as a smudge.
- Only small hot things light the world (a 0.25 s PointLight, range <= 1.3x the radius); no Bloom, ColorCorrection
  punch only.
- Waves at uneven gaps (+0, +0.07, then a pause); formations break in the order they formed.

## Library pieces used (assets/library -> tank-overhaul/vfx_v3/tex, uploaded to LegendsOn)
| role | piece | layout |
|---|---|---|
| contact flash | hits/hitspark_sheet + hits/impact_stars | 4x4 flipbook / 2x2 random |
| shock ring | explosions/shockwave_sheet (A) or drawn ring decal (B) | 4x4 flipbook / single |
| slash | hits/slash_arcs | 2x2 random |
| rod trail | hits/trail_a | strip |
| cracks | earth/ground_cracks (dark + seam) | 2x2 random |
| crater | hits/crater | single (soot) |
| void core under a slam | dark/void_core | single (soot) |
| ink smoke | dark/dark_smoke_sheet | 4x4 flipbook |
| dust | earth/dust_burst_sheet, smoke/ground_dust_sheet, explosions/explosion_dust_sheet | 4x4 flipbooks |
| debris | earth/rubble (particles) + slate rock parts (rock ring) | 4x4 random |
| tendrils | dark/tendrils | 2x2 random |
| parry tear | dark/rift | single |
| guard / shield | arcane/circle_runes, dark/void_orb | single |
| sparks, embers, motes, glints | particles/spark_streaks, embers, motes, glints | 4x4 / 2x2 random |
| Titan blast | explosions/explosion_magic_sheet | 4x4 flipbook |

## TN1 Basic combo (F x3): small, small, big
Ideas: A. rods carve void crescents, the finisher splits the floor. B. every hit leaves a rune scar. C. the rods
leave ink drips. Chosen: A (reads at phone size, ties to the slams).
| t (s) | beat | layers |
|---|---|---|
| windup 0.2 / 0.2 / 0.35 | rods load | rim trail + ink trail on both rod heads (trail_a), 4-6 motes pulled in |
| active | swing | one slash_arcs crescent facing the camera, white-cyan edge 2 frames -> purple -> ink, ink twin behind |
| contact (on hit) | hit | hitspark 4 frames (Brightness 14) + 1 impact star + 6 spark streaks along the swing + ink twin |
| finisher +0 | slam | void core under the rod, cracks with cyan seams cooling to black in 0.55 s, shock ring, 6 rubble chips |
| finisher +0.07 | second beat | a smaller ring, dust_burst low and sideways |
Big: the finisher's cracks. Medium: crescents. Small: sparks, motes, chips.

## TN4 Earth Breaker (C hold, release)
Ideas: A. charge draws the void up the rods, the slam tears a ring of rocks. B. a pillar of ink rises. C. the ground
sinks. Chosen: A.
| t | beat | layers |
|---|---|---|
| hold | gather | tendrils curling inward round the rods, embers rising, a PointLight growing to 1.2 |
| release +0.15 | slam | 2-frame white-cyan flash, void core, ink smoke puff, cracks, shock ring (A/B), rock ring 4.4 + outer 7 popping up leaning out, 14 rubble chips (ballistic, one bounce), dust_burst ring |
| +0.07 | echo | second thinner ring, sparks |
| +0.3-2.2 | hold | rocks sink in the order they rose, seams cool to black, ink smoke drifts and thins |

## TN5 Hook / Throw (G)
| t | beat | layers |
|---|---|---|
| throw | chain out | the chain beam (kept), a thin purple line with an ink twin, a tendril at the head |
| pull | taut | chain beam taut, glints along it |
| throw landing | slam | small slam (radius 3.4): void core, cracks, ring, dust, chips |

## TN6 Quake Stomp (R)
Ideas: A. three uneven waves rolling out. B. one big ring. C. spikes. Chosen: A (uneven rhythm).
| t | wave | layers |
|---|---|---|
| +0 | r 2.6 | flash, cracks, ring, rocks, dust |
| +0.09 | r 4.6 | ring, rocks, ground dust rolling out, sparks |
| +0.36 | r 7.2 | the big one: void core, ink smoke, rock ring, 18 chips, ColorCorrection punch |

## TN7 Iron Bulwark (T)
| t | beat | layers |
|---|---|---|
| cast | plant | circle_runes on the floor snapping from 0 to full in 3 frames, cyan -> purple, one shock ring |
| hold | shield | rune circle turning slowly under the feet, void_orb swirl low, motes rising, Highlight outline (thin) |
| end | release | circle breaks into embers, fades in 0.3 s |

## TN8 Titan Slam (class skill)
| t | beat | layers |
|---|---|---|
| land +0 | impact | 2-frame white-cyan flash, explosion_magic burst + ink twin, crater decal, void core, cracks (hold 2.2 s), ring |
| +0.07 | echo | second ring, rock ring 11 + outer 13 (height 1.4, hold 1.2), 18 chips |
| +0.2 | dust | explosion_dust blast, ink smoke column |
| 0.5-2.2 | settle | rocks sink, seams cool, smoke thins, ColorCorrection back over 0.3 s |

## Guard (X hold) / guarded / parry
- Guard hold: a ring of runes upright in front of the rods (circle_runes, purple, slow turn), thin Highlight.
- Guarded hit: 3 spark streaks off the ring + a small cyan star, ring pulses.
- Parry: the rift tears open at the contact point (2 frames white, then purple, closes in 0.25 s), impact stars,
  shock ring, the attacker gets a void flash.

## A/B samples (where two systems make the same layer)
1. Shock ring: A = shockwave_sheet flipbook lying flat (particles); B = a drawn ring decal tweened (mesh + Tween).
2. Contact flash: A = hitspark_sheet flipbook; B = impact_stars.

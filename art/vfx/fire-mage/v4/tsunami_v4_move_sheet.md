# Inferno Tsunami V4: move sheet (vfx-designer v2.2)

Kit: Inferno (Legends ON Fire Mage). Key: G tap. Clip FM4_Tsunami (1.45 s): Windup 0.00, Charge 0.34, Hit/Cast 0.62.
Server: MageKitConfig.Fire.Tsunami (Windup 0.62, WaveSpeed 30, Length 26, Width 12, Height 9): unchanged.
Wave shape: FM4_Crest (blender-3d-modeler, Gate B), 12 life stages, 18 wide, ~11 tall, travels 26 along the cast.

## The one idea

"The Mage rips a breaking wave of fire out of the ground and it rolls over everything in front of her, then falls to
embers." Meaning: fire that should rise goes forward instead, because she commands it; the wave ends as ash and a
burnt path (the last image answers the first: a scrape in the ground at the start, a scorched road at the end).

## Reference study (the Flow Mage library, refs 183-190; measured with tone.js / crop.js / sheet.js)

- tone.js on refs 183-190 (refvid/ref_tsunami2.mp4): near-black 16-33 %, effect coverage 17-25 %, effect saturation
  0.62-0.71, hue 31-41 deg, white 0-1 % of the effect. Orel's own art direction is SATURATED orange, not the Blaze
  pale gold: the take is held with `qa.py picture --tone ember` (the skill's saturated red-orange limits) and the
  `fire` reading is reported beside it, as measured, never loosened.
- crop.js strip (vfx/ref_crops_wave.jpg): the wave is made of LONG STREAKED TONGUES running along the profile: up the
  back, over the crest, down into the curl. Dark ember-red veins between the streaks (never a filled surface). The
  crest is torn into spiky tongues with a ragged lip; a dark pocket under the lip; the foot dissolves into a low
  carpet of flame, rubble and cracked glowing flagstones; embers in the air; smoke behind (183, 186).

### Detail inventory (each row is a layer, checked on the film)

| # | clip s | what | where / size | motion | colour | beat |
|---|---|---|---|---|---|---|
| 1 | 0.00-0.34 | embers drawn up out of the ground into the crystal | feet -> crystal | accelerate inward | gold | gather |
| 2 | 0.34-0.62 | crystal swells with light, a warm pool under the coil | staff head, 12-stud light | builds, flickers | cream-gold | charge |
| 3 | 0.34-0.62 | ground under the coil starts to crack and glow | 4 studs at her feet | cracks write in | red -> gold | charge |
| 4 | 0.62 | RELEASE: a white-gold flash line along the scrape; the world dims 0.4 | 18 studs wide, 2 ahead | 2 frames | cream | release |
| 5 | 0.62-0.76 | the wave tears up out of the line (stage 0 -> 3 in 0.14 s) | 18 wide | out-expo rise | gold | release |
| 6 | travel | FLOW SHEETS: streaked flame ribbons laid on the wave's profile lanes, texture flowing up the back, over the crest, into the curl | 13 lanes over 18 studs | flow 2.2 tiles/s, lanes shimmer | red back -> amber -> gold crest | body |
| 7 | travel | volumetric flame mass on the back slope and crest (painted flame flipbooks) | back half of each lane | licks up + forward | amber, rust rims | body |
| 8 | travel | torn crest: flame spikes and flicks thrown off the lip | along the lip | thrown forward 10-16 stud/s | gold -> red | crest |
| 9 | travel | BRIGHT LEADING EDGE: a hot ribbon along the lip tip across the width | lip | rides the lip | cream-gold core | read |
| 10 | travel | SPRAY BLOWN BACK over the crest toward the camera | crest -> above the caster | up + back, slow, fading | gold embers, fire flicks | read from behind |
| 11 | travel | ground surge at both ends and under the toe: low roaring flame | the wave's ends + toe | runs with the front | amber | read from behind |
| 12 | travel | the floor fractures ahead of the toe: glowing cracks, rubble kicked up | toe, every 3 studs | cracks write forward | red-gold -> dark | ground |
| 13 | travel | Blender debris (FM4 rock chunks) flung by the toe, with gravity and a bounce | toe | arcs, spin, settle | dark basalt, hot edges | ground |
| 14 | travel | a light rides the crest; a flash light on the release and the break | crest | follows | warm | light |
| 15 | travel | smoke rolling off the back of the crest | behind the crest | rises, leans back | dark brown | body |
| 16 | each hit | enemy struck as the front reaches it: hit flash, sparks, knock (server Wave timing) | enemy | | gold | hit |
| 17 | 0.62+0.87 | BREAK: the crest pitches forward and collapses: splash of flame tongues, droplets, a smoke burst | end of path | out + down | gold -> red | break |
| 18 | after | dissipation: the sheets erode from the base up, the scorched road and cracks cool over 1.5 s, embers drift, smoke rises | the path | erode, cool | red -> brown -> dark | leaving |

## Three ideas (they differ in kind)

- (a) **Flow-line wave**: the Gate B crest is the RIG, never drawn as a surface; the fire is streaked flame ribbons laid
  on its lanes every frame with the texture flowing along the profile, plus painted flame mass, a torn crest, a hot
  leading edge and spray blown back toward the camera. Line, not mass (modern-look 2); matches the reference's
  streaks; the flow up the back and over the crest is what reads "advancing" from behind.
- (b) **Vertex-coloured wave mesh with a translucent skin** (the V3 route): a lit mesh with heat in its vertex
  colours. Rejected: it is the opaque shell the brief forbids and the "plastic" read of V3.
- (c) **Particle wall**: a moving emitter line throwing flame flipbooks with an upward-curling velocity field.
  Rejected: no curl survives the particle soup (the old Roblox "globs" look), and no lip to read.

**Chosen: (a).** The wave's motion lives in the geometry (Gate B), the fire is line work on it.

## Palette (each colour means something)

- cream-gold (255, 236, 190): the hottest instant only: the release line, the leading edge's core, the break flash
- gold (255, 190, 90): live fire at the crest; amber (255, 130, 40): the body of the wave
- blood red / rust (170, 40, 12) -> (70, 16, 8): fire that has burned (the back slope, the trail cooling)
- dark brown smoke and charcoal: the burnt; no other hue (the Mage's crystal violet stays on the staff only)

## Timing (one shared clock: the clip's Hit marker = t 0)

- gather 0-0.34 (rows 1), charge 0.34-0.62 (2, 3) on the clip's own markers
- t 0: release (4); form 0-0.14 (5); travel 0-0.87 at WaveSpeed 30 (front = 2 + 30 t); the server strikes each
  enemy at along / 30 from the same instant (Windup 0.62 = Hit), so damage follows the lip
- break 0.87-1.2 (17); dissipation to ~2.6 (18)

## Layers

Big: the flow sheets on the wave (6, 7). Medium: the torn crest (8), the leading edge (9), ground surge (11), the
break (17). Small: spray (10), embers, cracks (12), debris (13), smoke (15), lights (14).

## Camera (cutscene-designer, phase 4)

Gameplay camera stays the player's. A short side-angle beat (works with cinematics off: the move is complete
without it).

# Eclipse kit, V "Eclipse": layer "Descent" (dark pillar + lightning), compact move sheet

Format: the skill's own move sheet (`references/kits/eclipse-move-sheets.md`): one idea, colour as meaning, beats, layers,
camera. This is ONE added layer over the unmodified Eclipse V (Baseline A). The Eclipse impact, its aftershocks, its
cooling and their timing are not touched; the layer only adds instances and switches off with one attribute.

## The idea in one sentence
The eclipsed sun tears down through a column of its own darkness: the sky over the target opens, a torn black-and-crimson
pillar comes down with the sun, and at contact the column is swallowed into the crater.

Meaning (art-direction §1): the eclipse was the sun swallowed by its own shadow; the descent is that shadow showing the
sun where to fall. Cause and effect: the sky darkens over the target -> lightning finds the falling sun -> the column
comes down with it -> both arrive together -> the column is pulled into the crater. The last image (the Eclipse's black
smoke column over the crater) answers the first (the dark gathering over the same point).

## Colour as meaning (Dark Fire palette primary)
- soot black (6,4,4): the shadow, the column's body, the gathering (LightEmission 0: dark on any sky)
- dark crimson (64,8,12) -> crimson (176,22,32): the shadow's burning seams, cooler at the sky end
- ember (255,98,42) -> hot (255,178,128): the column near the sun, lightning cores
- white-hot (255,236,214): one bolt only, the last frames before contact; the Eclipse contact keeps the white

## Beats (seconds from the key press; Eclipse V's own beats in brackets)
| t | beat | what the layer adds |
|---|---|---|
| 1.42-2.08 | sky activation [eclipse 1.45, hold 1.95] | 24 studs over the landing point: ink smoke drawn in from a 20-stud box that contracts to 9; ink tendrils with crimson twins; 6 torn ink+crimson strokes (fire_slashes_thin, camera-facing, +-0.9 rad tilt, spin) at uneven times; 5 short branching crackles inside it with a crimson light blink each (+0.12, +0.29, +0.36, +0.51, +0.59) |
| 1.95-2.05 | the column starts [hold] | torn strands drop 20 % of the way from the sky point toward the landing point; a crimson crackle mark starts spreading on the ground under it |
| 2.05-2.35 | descent [fall 2.05-2.35] | the column's front follows the falling sun's height (front and sun reach the ground together); 4 torn strands (crimson seam over a wider black twin, fire_whip_torn / smoke_trail, cut into 3-4 sliding pieces with gaps), 2 beam_lightning strands (additive, flickering); bolts + bolt_forks flashing along a box spanning the column; branching native crackles along the column every 35-70 ms; crackle tethers from the sun to the column front every 50-90 ms; two leader bolts sun -> landing point (the second with the brief white-hot core). Eclipse's flame + soot trail untouched: the meteor stays the brightest thing |
| 2.35 | contact [hit 2.35] | the column collapses into the landing point in 0.14 s (outExpo, widths to 0); 6 thin crimson crackles run out along the ground (+0.02 .. +0.1); no light of its own: the Eclipse impact stays dominant |
| 2.5 -> | [aftershocks, cooling] | nothing: the layer is gone |

## Layers (big / medium / small)
- big: the column (strands, 10 beams), the gathering (one smoke emitter, rate 18)
- medium: torn strokes (12 one-shot bursts), lightning strands, crackle mark
- small: native crackles (about 30-45 per cast), bolt and fork sprites, 5 light blinks, ground discharge

## Rules it holds (modern-look §2-3, §9; art-direction §6)
- line, not mass: strands are thin tapered torn pieces with gaps (negative space), never a cylinder, wall or rectangle
- black twin behind each bright stroke; bodies LightEmission 0-0.35, only lightning cores additive
- uneven gaps everywhere (flashes, strokes, crackle cadence); no ring, no constant spin, no copies on a circle
- grow from 0 / snap: strokes snap to size in 0.14 of their life; the column strikes down in the first frames
- white-hot only for the last leader (about 3 frames) and the Eclipse contact

## Camera and stage
As the Eclipse V: `film.py camera eclipse` on the dark grid stage (benchmark) and the Baseplate template's daylight
(no dimming: kit ScreenFxNearby off). Extra angles: Legends ON's gameplay camera (behind the caster, FOV 70), rear,
elevated. Hero film: the real Fire Mage in MeteorV4Game under the game's lighting.

## Bundled art used
Imported by the skill's own `scripts/sprites.py descent OUT --library beam_lightning,bolts,bolt_forks,strike_sheet,crackle,fire_whip_torn,tendrils,smoke_trail --luau`
(stem SpriteDataLibDescent, coloured through the ink ramp). Reused from the kit's ink data: dark_smoke_sheet, fire_slashes_thin.
Native functions: Fx.crackle, Fx.run, Fx.anchor, Fx.seq/cseq, Fx.outExpo/outCubic, Eclipse.emitter, Eclipse.snapSize,
Sprites.get/layout. strike_sheet is imported but not used in this version (a full strike flipbook read as a second hit).

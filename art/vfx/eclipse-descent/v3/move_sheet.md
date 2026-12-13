# Move sheet: Eclipse Descent v3 (native assets), the layer over Eclipse V

Format: `references/kits/eclipse-move-sheets.md`. The layer adds to the unmodified Eclipse V. Its impact, aftershocks
and cooling are untouched.

**Idea.** The eclipse opens a dark shaft from the sky to the enemy, and the eclipsed sun falls down it. The shaft is
ink with crimson fire inside and library lightning crawling on it. Its sky end chases the sun down and is swallowed into
the landing point with it, so the kit's own impact is the release.

**Colour as meaning (Eclipse temperature progression, Dark Fire palette).** Black ink and charcoal = the eclipse's
darkness (the pillar's body). Deep crimson = heat held inside (the inner glow, the flame and helix beams). Ember orange
= energy moving (bolts, arcs, restrikes). White-hot = the first frame of a leader strike only. Everything cools to
crimson, then black, over its life.

## Beats (seconds from the V cue; kit: eclipse 1.45, hold 1.95, fall 2.05, hit 2.35)
| t | Layer | What happens | Native asset / implementation |
|---|---|---|---|
| 1.42 | sky | the pillar's sky end gathers: ink smoke contracting, library arcs crawling in it, a crimson blink | kit `ink_dark_smoke_sheet` via `Eclipse.emitter`; `arcs` |
| 1.95 | pillar | the pillar strikes down from the sky end to the ground in about 0.09 s (ink tube + crimson glow), the fire inside it lights | `MeshData` pillar via `Mesh.bake/flip` (Fx3 streak + scroll terms); `fire_column` (stretched core), `beam_flame`, `beam_helix` (scrolling to the ground) |
| 1.95 | bolts | three `beam_lightning` ribbons, white-hot for one frame on the first strike only, then re-struck on new sides every 0.05-0.09 s (born ember); `bolts` and `bolt_forks` flicker in the pillar's volume | `beam_lightning`, `bolts`, `bolt_forks` |
| 2.05 | bolts | the sun falls inside the pillar; library arcs crawl round it; bolt rate rises | `arcs` |
| 2.23 | collapse | the pillar's sky end chases the sun down (never passing it); the glow heats; the sky cloud is pulled down into G | Play:frame along the live span |
| 2.29 | collapse | one library strike down the lower pillar into G, turned to the track as seen on screen | `strike_sheet` (4x4 flipbook, one shot) |
| 2.35 | (kit) | the UNMODIFIED Eclipse impact | none of ours |
| 2.37 | collapse | library bolts lying on the ground, out from G, under the kit's impact | `bolts`, `bolt_forks` |
| <= 2.70 | | everything the layer made is gone (`AliveAtHit035 = 0`) | |

## Sizes (sun radius R = 5.2)
Ink tube radius 1.5 R (the sun falls inside it), glow 1.12 R; sky end = the track extended 75 % past the sun's start
(at least 22 studs); `beam_lightning` width 0.75 R; bolts 1.2-1.9 R; arcs 1.7-2.3 R; strike up to 38 studs.

## Camera
Bench and daylight: the skill's side camera `eclipse`, plus gameplay (behind the caster, FOV 70), rear and elevated
(`layer/cam.luau`). Hero: the MeteorV4Game views (gameplay, side, rear, elevated, hero close-up).

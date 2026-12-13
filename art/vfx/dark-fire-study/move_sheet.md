# Dark Fire study: one meteor (descent + impact), key V

Format: the skill's move sheet (`references/kits/eclipse-move-sheets.md`, `blaze-move-sheets.md`).
Scope: one isolated study, one meteor. Not Meteor V5, not a barrage, no sound.

## Study (what the references give, what we take)
References: Orel's Flow Mage collection 060 (rock), 067 (flight), 068 (impact), all stills 390x224 (their native
size; crops magnified in `work/reference_study_sheet.jpg`), and the Eclipse native baseline take
(`scratch/vfx-baseline-2026-12-13/takes/run2/eclipse`).

| source | what it shows | what we take | what we do NOT take |
|---|---|---|---|
| 060 rock | charcoal plates split by molten seams, a hot glow in the deepest seams, small flecks breaking off | the Meteor V4 rock as it is (shell + Neon core, group image ids); flecks of basalt shed in flight | no new rock |
| 067 flight | a hot spiral core at the head, a torn tail of flame tongues, smoke and basalt grit behind it | a bright core inside dark outer layers; a torn tail that cools: gold -> crimson -> black; soot + grit behind | 067's pale gold-white tail (the study is dark fire: no persistent cream) |
| 068 contact | a flat hot flash with radial streaks low on the ground | a 2-3 frame white-hot contact, then gone | a lingering white disc |
| 068 burst | a dark smoke cap, thrown rocks, a white core, flame tongues | dark cap, volcanic debris (painted rubble + V4 rock chunks), torn tongues dying black | the white core held for frames |
| 068 dissipation | a tall smoke column, embers, a burning scar | crater flames dying unevenly, a leaning soot column, embers, molten cracks cooling to black | |
| Eclipse | the ink-fire recipe: neutral sprites coloured over life, LightEmission 0, black twins, one-shot bursts growing from 0, ZOffset order, contact flashes of 2-4 frames, cooling as part of the move | the recipe and its library sprites (`SpriteDataLibInk`), its helpers (emitter, puff, light) | its beats (gather -> sun -> eclipse -> fall), its sun, moon, corona, sky dim and B/W ink frames (no world darkening here) |

Tone measured on the refs (`qa.py picture --hue 0,75`, stills): 060 near-black 27 %, white 7 %, sat 0.59;
067 near-black 69 %, white 4 %, sat 0.57; 068 near-black 65 %, white 22 %, sat 0.45. The refs are more saturated
than the skill's fire tone; the study keeps the skill's limits unmoved and is judged against them.

## The idea in one sentence
What the staff throws to the sky comes back as a stone of night: the fire returns black and burning, and everything
it touches cools to soot.

## Three ideas (chosen: A)
- A. **Night-stone.** A torn bolt leaves the staff for the sky; the sky answers with a wound of ink; the black V4 rock
  falls out of it wrapped in crimson tongues and soot, hits, throws volcanic debris and a tower of tongues that die
  black, and the crater cools to cracks and smoke.
- B. Twin comets (one bright, its black twin): needs two rocks, which is a barrage in all but name. Out of scope.
- C. Sky wound only (a column of fire pouring from a crack in the sky, no rock): loses ref 060 and the V4 rock.

## Colour as meaning
- white-hot: the contact only (3 frames at most); never a held layer
- pale gold -> ember orange (255,146,66): living heat, the cores and the newest tongues
- deep crimson (150,30,14): heat leaving, every tongue's middle life
- black ink / charcoal (8,4,4)-(26,12,9): what the fire leaves; the twins behind every hot burst
- soot grey-brown (48,42,40): cooled smoke at the end of its life

## Beats (seconds from the key / the FM5_Meteors cast clock; Cast marker 0.42)
| t | beat | what |
|---|---|---|
| 0.00-0.40 | anticipation | embers and thin streaks pulled into the raised hand / staff crystal, a small hot core with an ink twin swelling; the hold keeps moving |
| 0.42 | release (staff-to-sky) | 2-frame glint at the hand/crystal, a small ink+crimson crescent at the launch, a torn flame bolt shot straight up (0.42-0.74, 52 studs) with ink twins, leaving a soot thread that hangs and drifts |
| 0.74-0.92 | the sky answers | at the meteor's entry point: an ink bloom with crimson torn rims (two black crescents, one burning), a dark smoke puff: the cue frame, no empty sky |
| 0.92-2.02 | descent | the V4 rock leaves the bloom on a steep slant (from left-behind-high), accelerating (x^1.6), tumbling; torn tongues shed back along the path with ink twins, a hot core at the leading face, a charcoal smoke trail cooling to soot, embers and basalt grit (painted rubble) falling off; one crimson light |
| 2.02 | contact | rock gone that frame; 3-frame white-hot star + hitspark (small), the frame after: a crimson fireball |
| 2.02-2.35 | burst | crescent spray (hot + black twins), a tower of torn tongues black from mid-life, volcanic debris (painted rubble, molten chunks, four V4 rock chunks on arcs), sparks, a dark smoke cap rising, a low soot roll, a dust shockwave flat on the ground, crater + molten cracks (hot -> crimson -> black within ~1.5 s) |
| 2.30, 2.57 | aftershocks (uneven) | a small burst; a thin crown of spikes |
| 2.6-6.0 | recovery | crater tongues shrinking unevenly, a soot column leaning with the wind, embers rising, cracks cooled to black, scorch fading by 6.0; light back to nothing |

Recovery 2.02 -> 6.0 = 4.0 s of a 6.0 s move (at least half).

## Layers
- Big: the descent (rock + tongues + soot trail); the burst (tower, cap, debris).
- Medium: the launch bolt; the sky bloom; crescent spray; dust shockwave; soot column.
- Small: embers, basalt grit, glints, sparks, molten cracks, light flicker.

## Detail inventory (rows checked against the takes)
| # | element | from-to (s) | where | size vs caster | path / growth | colour | beat |
|---|---|---|---|---|---|---|---|
| 1 | gather streaks + embers | 0.00-0.40 | sphere round the hand | 3x radius | pulled in, faster at the end | gold -> orange | anticipation |
| 2 | hand core + ink twin | 0.10-0.42 | the hand | 0.3x | swells | gold core, black rim | anticipation |
| 3 | launch glint | 0.42-0.46 | hand | 0.6x | 2 frames | pale gold, Brightness 8 | release |
| 4 | launch crescent (hot + ink) | 0.42-0.70 | hand | 1x | snaps open, spins | crimson / black | release |
| 5 | bolt (core + tongues + ink twins) | 0.42-0.74 | hand -> +52 up | core 0.4x | out-expo rise | gold -> crimson -> black | release |
| 6 | soot thread | 0.42-2.0 | along the bolt path | thin | hangs, drifts, fades | charcoal -> soot | release |
| 7 | sky bloom (ink crescents, burning crescent, smoke puff) | 0.74-1.2 | entry point | 2x | snaps open | black, crimson rim | answer |
| 8 | rock (V4 shell + core) | 0.92-2.02 | entry -> ground | 1.5x | accelerating, tumbling | charcoal, molten seams | descent |
| 9 | trailing tongues + ink twins | 0.92-2.02 | behind the rock | 1-1.5x | shed backwards, thin, cool | gold -> crimson -> black | descent |
| 10 | head core | 0.92-2.02 | rock's leading face | 0.8x | locked to the rock | pale gold -> orange (no white) | descent |
| 11 | soot trail | 0.92-3.0 | along the path | 1-2x | grows, drifts, fades | brown -> charcoal -> soot | descent |
| 12 | basalt grit + embers | 0.92-2.6 | off the rock | tiny | fall with gravity / rise | char / orange | descent |
| 13 | contact star + hitspark | 2.02-2.07 | contact | 2.5x | 3 frames | white-hot | contact |
| 14 | crimson fireball | 2.03-2.30 | contact | 2.5x | snaps, cools | orange -> crimson -> black | burst |
| 15 | crescent spray + ink twins | 2.02-2.25 | contact, upward cone | 1x each | flung, drag stops them | crimson / black | burst |
| 16 | tower of tongues | 2.02-2.7 | contact, up | 3x tall | thrown up, black from mid-life | gold -> black | burst |
| 17 | painted rubble + molten chunks | 2.02-3.3 | contact | small | ballistic arcs | char / hot -> black | burst |
| 18 | V4 rock chunks (4) | 2.02-3.1 | contact | 0.25x each | parabolas, sink | charcoal, seams | burst |
| 19 | sparks | 2.02-2.6 | contact | small | streak along velocity, fall | orange | burst |
| 20 | smoke cap | 2.05-4.5 | above contact | 3x | rises, grows | crimson-lit -> charcoal | burst |
| 21 | low soot roll | 2.05-4.0 | ground ring | 2x | rolls out, slows | charcoal | burst |
| 22 | dust shockwave (flat) | 2.02-2.5 | ground | 6x across | snaps out, fades | dark brown-grey, crimson inner | burst |
| 23 | crater + scorch | 2.02-6.0 | ground | 2-3x across | fixed, fades at end | soot | recovery |
| 24 | molten cracks | 2.02-6.0 | ground | 2.5x across | cool hot -> crimson -> black (~1.5 s) | orange -> black | recovery |
| 25 | aftershock burst / spike crown | 2.30 / 2.57 | crater | 1-1.5x | snap, cool | crimson / black | burst |
| 26 | crater tongues, soot column, embers | 2.57-6.0 | crater | 1-2x | rate falls k^2, lean with wind | crimson -> black / soot | recovery |
| 27 | lights (rock, contact, crater) | 0.92-6.0 | | | at most 2 live | crimson-orange, small pools | all |

## Camera and stage
Benchmark: the skill's grid stage (dusk look, as the Eclipse baseline) with `film.py camera eclipse` (far, from the
side, high enough for the sky). Game: Stage1Arena in the MeteorV4Game test copy, the game's own lighting (ClockTime
pinned 14, as V4), the real Fire Mage (body, armour, Crystal Staff) casting FM5_Meteors v2; gameplay camera.
No world darkening, no colour grade, no B/W ink frames.

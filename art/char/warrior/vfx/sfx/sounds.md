# Warrior pick: one sound per visual layer (sfx-designer)

Every visual layer of the ported pick (move-sheets.md) has its own sound, played on the frame its layer
starts (WarriorFXConfig.Rune.Beats; WarriorFX `runeBeats`). The picked ElevenLabs takes come first; the
layers that had no take were built with the sfx-designer skill from CC0 recordings (Freesound, bundled) and
its measured presets, delivered as 48 kHz mono OGG (-17 LUFS target, true peak <= -1 dBTP), uploaded to the
LegendsOn group (audio_ids.json). No paid generation.

## New layers (sfx-designer)
| key | id | made from | skill step |
|---|---|---|---|
| WRoar | 123751432794232 | CC0 roar fs410343 (light drive) + CC0 rock hit fs385938 an octave down on the mono sub bus | full recipe roar.json |
| WShock | 92902766551815 | preset bass-impact (size .9, weight 1.2), A | quick |
| WSnap | 113805823517923 | preset combat-crack (brightness 1.1), A | quick |
| WSmoke | 93960820406713 | preset whoosh (size .7, brightness .8), A | quick |
| WSkid | 123047433077590 | CC0 gravel stop fs584322, stereo | full recipe skid.json |
| WScrape | 126728072067673 | CC0 metal scrape fs530075 + CC0 grit fs569745 | full recipe scrape.json |
| WBladeHum | 130162415442528 | preset power-up-charge (brightness 1.2), A | quick |
| WFury | 82293600081951 | preset charge-aura (size .9), A | quick |
| WRubble | 95829250047321 | CC0 rock hit fs385938 (-3 st) + its sub an octave down + CC0 debris fs569745 | full recipe rubble.json |
| WTakeoff | 86252050708156 | preset whoosh (size 1.2, weight 1.2), A | quick |

## Layer -> sound (t = seconds after the event)
| move | visual layer (vfx-designer) | sound | t |
|---|---|---|---|
| hit (WN2) small | slash flipbook, sparks, embers, spikes + ring | HitBody (picked) | 0 |
| | crunch smoke | WSmoke | 0 |
| hit (WN2) big | dark cores, slash, sparks, toon crown/cup | FinisherBody (picked) | 0 |
| | crunch snap + 2 inverted frames | WSnap | 0 |
| | toon rings / crown on the ground | WShock | .01 |
| | spark crackle, light | Lightning (picked) | .02 |
| WN3 charge | shrinking red ring, desaturation | WhirlCharge (picked) | 0 |
| | drag sparks at the tip (repeats every .9 s) | WScrape | 0 |
| | cyan tip glow | WBladeHum | .1 |
| | full charge | Lightning (picked) | .55 |
| WN3 release / Whirlwind | swoosh (red body + cyan edge), waist rings | Spin (picked) (+ WhirlCharge first for the skill) | 0 / .12 |
| | prings on the floor | WShock | .37 |
| | 18 smoke puffs | WSmoke | .42 |
| | (charge release crackle) | Lightning (picked), WN3 only | .25 |
| WN4 windup | tip glow + shrinking ring | WBladeHum | 0 |
| WN4 strike | afterimages, streak beam, swoosh | Lunge (picked) | 0 |
| | skid: smoke + embers behind the feet | WSkid | .25 |
| | the hit | hit (big) above | hit |
| | stagger stars | Stun (picked) | hit |
| Rising Cut / Overhead | swoosh | SwingHeavy (picked) | 0 |
| WN5 guard | red blade glow | GuardRaise (picked) | on |
| WN5 blocked | crunch at the blade | BlockRing (picked) + WSnap | 0 |
| | hex sigil + red ring | WShock | .02 |
| | smoke at the feet | WSmoke | .05 |
| | skid trail | WSkid | .1 |
| WN6 parry | white + red rings, shell, flash | Parry (picked) | 0 |
| | crunch, sparks | WSnap | 0 |
| | pring | WShock | .02 |
| | stun stars | Stun (picked) | .3 |
| Battle Cry windup | smoke at the sword point | WSmoke | .05 |
| Battle Cry strike | roar (zoom, tint, shake) | WRoar | 0 |
| | 3 roar waves (floor + air rings) | WShock | 0 / .14 / .28 |
| | crunch at the chest | WSnap | 0 |
| | fury embers + aura | WFury | .1 |
| Skyfall windup | takeoff smoke | WTakeoff + WSmoke | 0 / .05 |
| | blade of light (35 % of the windup) | WBladeHum | .21 |
| Skyfall landing | swoosh | SwingHeavy (picked) | 0 |
| | hit 1.5, dome | Skyfall (picked) | 0 |
| | invert, contrast | WSnap | 0 |
| | prings, cyan ring | WShock | .01 |
| | light, sparks | Lightning (picked) | .02 |
| | crack decal, 14 rocks, smoke | WRubble | .03 |

Budget: these beats play past the per-action layer budget, capped at Rune.MaxSounds (14) live Warrior
sounds. Measurements passed (no FAIL, no cheapness warning on the kept takes except: fury's bed keeps its
mids steady by design, snap's body recording tops out at 13.9 kHz). Ears decide.

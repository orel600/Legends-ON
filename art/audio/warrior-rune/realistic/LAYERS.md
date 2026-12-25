# Warrior sounds, realistic v3 (12-09): layer table

Orel 12-09: "the sound sounds very bad, make it more realistic". v3 (sfx-designer) removes every synthetic or processed layer of v2: the generated whoosh under the smoke, the owner-charge riser, aura, crackle, roar and rumble, the combat snap and the gravel (it read as toy debris). In their place: real recordings only (whoosh_med_mid fs449994, a long real crackle fs582631 for the sparks, cracking earth fs222521 for the gathers, a wind gust fs738085 for the fury aura, the real roar an octave down for the chest, a metal impact for the gauntlet on the hilt, rubble fs691985). All 17 pass every sfx-designer check (no FAIL, no WARN). 3 variations each, 48 kHz OGG, LegendsOn group ids in audio_ids.json.

## w-cry-windup (0.6 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | body: armour + cloth move | rpg_clothBelt2.ogg | main | -8 |
| 0.05 | body: plate clank | impact_impactMetal_heavy_002.ogg | main | -12 |
| 0.02 | deep breath in (chest) | fs494791.mp3 | main | -10 |
| 0.05 | smoke puffs (air) | fs449994.mp3 | main | -12 |
| 0.0 | power gathers | fs222521.mp3 | magic | -16 |

## w-cry (2.4 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | roar (zoom, tint, shake) | fs410343.mp3 | main | 0.0 |
| 0.0 | roar: chest | fs410343.mp3 | main | -9 |
| 0.0 | stamp: boot plants | fs517136.mp3 | main | -4 |
| 0.01 | crunch at the chest: armour flexes | impact_impactMetal_heavy_002.ogg | main | -8 |
| [0.0, 0.14, 0.28] | roar wave 1-3 (floor rings): ground thumps | impact_body_01.wav | sub | -3 |
| [0.02, 0.16, 0.3] | roar wave 1-3: dust lifts | fs691985.mp3 | main | -14 |
| [0.0, 0.14, 0.28] | roar waves (air rings): air push | fs422495.mp3 | main | -12 |
| 0.1 | fury embers + aura | fs738085.mp3 | magic | -14 |

## w-cut (0.7 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | body: armour + cloth move | rpg_clothBelt.ogg | main | -10 |
| 0.05 | body: plate clank | impact_impactMetal_medium_001.ogg | main | -14 |
| 0.02 | swoosh: the cut | fs512785.mp3 | main | 0.0 |
| 0.0 | swoosh: weight | fs475133.mp3 | main | -6 |

## w-sky-land (2.2 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | swoosh: the drop | fs718749.mp3 | main | -8 |
| 0.0 | hit 1.5: invert frames (stone crash) | fs711657.mp3 | main | 0.0 |
| 0.005 | hit 1.5: blade + body slam into stone | fs691985.mp3 | main | -1 |
| 0.01 | hit 1.5: armoured body lands | fs614062.mp3 | main | -6 |
| 0.01 | prings + cyan ring: ground weight | impact_big_01.wav | sub | -1 |
| 0.03 | crack decal: ground splits | fs701309.mp3 | main | -8 |
| 0.18 | 14 rocks: rubble falls | fs691985.mp3 | main | -6 |
| 0.3 | 14 rocks: dirt rains down | impact_roll_01.wav | main | -12 |
| 0.02 | light + sparks | fs582631.mp3 | magic | -16 |
| 0.08 | smoke column (room tail) | impact_tail_01.wav | main | -14 |

## w-sky-windup (0.75 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | takeoff: legs drive off (boots) | fs517136.mp3 | main | -2 |
| 0.0 | takeoff: armour + body lift | impact_impactMetal_heavy_002.ogg | main | -7 |
| 0.02 | takeoff: air | fs475133.mp3 | main | -5 |
| 0.05 | takeoff smoke: grit kicked up | fs691985.mp3 | main | -12 |
| 0.21 | blade of light: blade raised overhead (steel) | fs530075.mp3 | main | -12 |
| 0.21 | blade of light (rising) | fs222521.mp3 | magic | -14 |

## w-whirl (1.5 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | whirl gather (surge) | fs222521.mp3 | magic | -14 |
| 0.07999999999999999 | body: armour + cloth move | rpg_clothBelt2.ogg | main | -8 |
| 0.13 | body: plate clank | impact_impactMetal_heavy_002.ogg | main | -12 |
| 0.09999999999999999 | feet: boot plants | fs517124.mp3 | main | -6 |
| 0.12 | swoosh: the heavy blade's arc | fs475133.mp3 | main | -4 |
| 0.16 | swoosh: cyan edge cuts | fs512785.mp3 | main | 0.0 |
| 0.32 | feet: boot plants (2) | fs517124.mp3 | main | -9 |
| 0.37 | prings on the floor: stone cracks | fs691985.mp3 | main | -1 |
| 0.37 | prings: ground thud | impact_body_01.wav | sub | 0 |
| 0.38 | prings: body | combat_heavy_04.wav | main | -5 |
| 0.15 | waist rings (red force) | fs582631.mp3 | magic | -17 |
| 0.42 | smoke puffs (air) | fs449994.mp3 | main | -13 |
| 0.45 | dust settles | fs691985.mp3 | main | -17 |

## w2-hit-big (1.5 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | crunch + invert frames: blade into armour | fs326862.mp3 | main | 0.0 |
| 0.01 | dark cores + slash: flesh and bone | fs429226.mp3 | main | -2 |
| 0.02 | dark cores: heavy body | combat_heavy_04.wav | main | -3 |
| 0.02 | toon crown / rings: ground weight | impact_big_01.wav | sub | -4 |
| 0.03 | toon crown / rings: body thud | fs614064.mp3 | main | -8 |
| 0.03 | spark crackle + light | fs582631.mp3 | magic | -15 |
| 0.06 | ring tail (room) | impact_tail_01.wav | main | -16 |

## w2-hit-small (0.8 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | slash flipbook: blade bites (steel) | fs395373.mp3 | main | 0.0 |
| 0.008 | slash flipbook: into flesh | fs779805.mp3 | main | -3 |
| 0.02 | spikes + ring: body thump | combat_body_02.wav | main | -4 |
| 0.02 | spikes + ring: weight | impact_body_01.wav | sub | -8 |
| 0.01 | sparks + embers (edge static) | fs582631.mp3 | magic | -16 |
| 0.05 | smoke puffs (air) | fs449994.mp3 | main | -16 |

## w3-charge (1.2 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | body: armour + cloth move | rpg_clothBelt2.ogg | main | -10 |
| 0.05 | body: plate clank | impact_impactMetal_heavy_002.ogg | main | -14 |
| 0.02 | feet: boot plants | fs517124.mp3 | main | -8 |
| 0.06 | drag sparks: blade tip on stone | fs530075.mp3 | main | -5 |
| 0.1 | cyan tip glow: steel ring | fs788532.mp3 | main | -12 |
| 0.0 | shrinking red ring (gather) | fs222521.mp3 | magic | -16 |
| 0.55 | full charge: gauntlet clamps the hilt | impact_impactMetal_medium_003.ogg | main | 7 |
| 0.58 | full charge: hilt rings | fs439540.mp3 | main | -8 |
| 0.59 | full charge: armour settles | impact_impactMetal_heavy_002.ogg | main | -6 |
| 0.57 | full charge spark | fs582631.mp3 | magic | -16 |

## w3-drag (0.95 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | drag sparks: blade tip on stone | fs530075.mp3 | main | -4 |
| 0.05 | drag: grit under the tip | fs691985.mp3 | main | -16 |
| 0.05 | held edge static | fs582631.mp3 | magic | -20 |

## w3-release (1.4 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.07999999999999999 | body: armour + cloth move | rpg_clothBelt2.ogg | main | -8 |
| 0.13 | body: plate clank | impact_impactMetal_heavy_002.ogg | main | -12 |
| 0.09999999999999999 | feet: boot plants | fs517124.mp3 | main | -6 |
| 0.12 | swoosh: the heavy blade's arc | fs475133.mp3 | main | -4 |
| 0.16 | swoosh: cyan edge cuts | fs512785.mp3 | main | 0.0 |
| 0.32 | feet: boot plants (2) | fs517124.mp3 | main | -9 |
| 0.37 | prings on the floor: stone cracks | fs691985.mp3 | main | -1 |
| 0.37 | prings: ground thud | impact_body_01.wav | sub | 0 |
| 0.38 | prings: body | combat_heavy_04.wav | main | -5 |
| 0.15 | waist rings (red force) | fs582631.mp3 | magic | -17 |
| 0.42 | smoke puffs (air) | fs449994.mp3 | main | -13 |
| 0.45 | dust settles | fs691985.mp3 | main | -17 |

## w4-stars (1.0 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | stun stars (struck-helmet ring) | fs326795.mp3 | main | -6 |
| [0.05, 0.25, 0.45] | stun stars (orbit tings) | fs439540.mp3 | main | -10 |

## w4-strike (1.2 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | feet: boot plants | fs517124.mp3 | main | -3 |
| 0.0 | push-off: armour lurch | impact_impactMetal_heavy_002.ogg | main | -7 |
| 0.01 | streak beam: the thrust cuts air | fs370204.mp3 | main | 0.0 |
| 0.0 | afterimages: body rushes | fs718749.mp3 | main | -9 |
| 0.03 | cloth whips | fs494790.mp3 | main | -12 |
| 0.02 | streak beam (edge static) | fs582631.mp3 | magic | -18 |
| 0.25 | skid: boots grind to a stop | fs584322.mp3 | main | -4 |
| 0.27 | smoke puffs (air) | fs449994.mp3 | main | -14 |

## w4-windup (0.6 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | body: armour + cloth move | rpg_clothBelt.ogg | main | -8 |
| 0.05 | body: plate clank | impact_impactMetal_medium_001.ogg | main | -12 |
| 0.0 | feet: boot plants | fs517124.mp3 | main | -6 |
| 0.02 | tip glow: blade turned (steel) | fs788532.mp3 | main | -9 |
| 0.0 | shrinking ring (gather) | fs222521.mp3 | magic | -15 |

## w5-blocked (1.2 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | crunch at the blade: steel on steel | fs326795.mp3 | main | 0.0 |
| 0.01 | crunch: the blow's weight on his arms | combat_heavy_22.wav | main | -4 |
| 0.02 | hex sigil + red ring: armour shudders | impact_impactMetal_heavy_002.ogg | main | -7 |
| 0.02 | hex sigil + red ring: weight | impact_body_01.wav | sub | -6 |
| 0.04 | black shards: grit | fs691985.mp3 | main | -16 |
| 0.1 | skid trail: boots pushed back | fs584322.mp3 | main | -7 |
| 0.06 | smoke puffs (air) | fs449994.mp3 | main | -15 |

## w5-guard (0.8 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.07 | body: arms + cloth rise | fs494790.mp3 | main | -10 |
| 0.08 | feet: boot plants | fs517124.mp3 | main | -9 |
| 0.0 | blade raised: guard locks (gauntlet on hilt) | impact_impactMetal_medium_003.ogg | main | 4 |
| 0.006 | blade raised: armour plate | impact_impactMetal_medium_001.ogg | main | -5 |
| 0.02 | blade raised: hilt rings | fs439540.mp3 | main | -8 |
| 0.05 | cyan edge beam: steel hums | fs788532.mp3 | main | -11 |
| 0.06 | cyan edge beam (static) | fs582631.mp3 | magic | -20 |

## w6-parry (1.5 s)
| at (s) | layer (the VFX beat it voices) | source | bus | dB |
|---|---|---|---|---|
| 0.0 | body: armour + cloth move | rpg_clothBelt.ogg | main | -10 |
| 0.05 | body: plate clank | impact_impactMetal_medium_001.ogg | main | -14 |
| 0.0 | white + red rings, flash: the blades meet | fs326787.mp3 | main | 0.0 |
| 0.03 | crunch: the attacker's blade thrown off | fs423935.mp3 | main | -8 |
| 0.02 | pring: weight | impact_body_01.wav | sub | -5 |
| 0.02 | pring: body | combat_body_16.wav | main | -6 |
| 0.01 | sparks | fs582631.mp3 | magic | -16 |
| 0.3 | stun stars (struck-helmet ring) | fs326795.mp3 | main | -14 |
| [0.35, 0.55, 0.75] | stun stars (orbit tings) | fs439540.mp3 | main | -18 |

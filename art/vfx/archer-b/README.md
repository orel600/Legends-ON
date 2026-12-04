# Archer starfall (AR1-AR8 option B) — game assets

Source of truth: the picked samples in `art/vfx/class-preview-3d` (branch claude/project-thread-ot3xmq:
`archer.js`, `toon.js`, `arrow.js`, `engine.js`), picks in `docs/concept/picks-final.md`
(AR1-8 B, arrow B Shard, bow C Wyvern, set sapphire, special AR4, Neon Toon look).
Game code: `src/client/VFX/ArcherFX.luau`, numbers in `src/shared/Config/ArcherFXConfig.luau`.

Every file here is generated from the sample's own code, never re-drawn:

- `export_meshes.mjs` imports `toon.js` (and builds the engine's bolt/torus/cone/helix/star geometry with the
  same three.js parameters) and writes `meshes/Archer_*.obj`.
- `export_arrow_b.mjs` runs `arrow.js buildArrow('B')` and writes the arrow's three layers.
- `textures/convert.py` turns the sample's sprite sheets into white RGB + alpha-from-luminance PNGs
  (4x4 grids, 128 px cells, so Roblox can tint them with the set colour).

Run the two .mjs files with node in a folder where `three@0.170.0` is installed (pass the preview folder).

## Upload list (LegendsOn group 1009357979, via the PC operator)

Put each returned id into `ArcherFXConfig` (images: the IMAGE id, not the decal id). While an id is 0 the
module draws a primitive stand-in, so the branch runs before the uploads land, but the 1:1 check needs them.

### Images -> `ArcherFXConfig.Textures`

| File | Key |
|---|---|
| textures/star.png | Star (4x4 flipbook) |
| textures/star_6.png | StarStill |
| textures/flash.png | Flash (4x4 flipbook) |
| textures/glow.png | Glow |
| textures/ember_0.png | Ember |
| textures/smoke.png | Smoke (4x4 flipbook) |
| textures/starsigil.png | StarSigil |
| textures/hexsigil.png | HexSigil |

`ember.png` is the full sheet (kept for reference; the game uses the cropped `ember_0.png`).

### Meshes -> `ArcherFXConfig.Meshes[<Key>].Id`

Keep the `Center` values already in the config: they undo Roblox re-centring each mesh on its bounding box.

| File | Key |
|---|---|
| meshes/Archer_Bolt.obj | Bolt |
| meshes/Archer_Torus.obj | Torus |
| meshes/Archer_TorusCore.obj | TorusCore |
| meshes/Archer_Cone.obj | Cone |
| meshes/Archer_Helix.obj | Helix |
| meshes/Archer_StarBit.obj | StarBit |
| meshes/Archer_ToonCrown.obj | ToonCrown |
| meshes/Archer_ToonCup.obj | ToonCup |
| meshes/Archer_ToonRing.obj | ToonRing |
| meshes/Archer_ToonSpikes.obj | ToonSpikes |
| meshes/Archer_ArrowB_Core.obj | ArrowCore |
| meshes/Archer_ArrowB_Trim.obj | ArrowTrim |
| meshes/Archer_ArrowB_Glow.obj | ArrowGlow |

`Archer_Crystal.obj` and `Archer_ToonLance.obj` are exported for completeness; the picked B moves do not use them.

### Audio -> `ArcherFXConfig.Sounds[<Move>].Windup / .Hit`

The chosen versions (art/audio/picked-attacks/AUDIO_SOURCES.md); no new SFX.

| Move | Windup | Hit |
|---|---|---|
| AR1 | AR1_windup_v3.mp3 | AR1_hit_v3.mp3 |
| AR2 | AR2_windup_v3.mp3 | AR2_hit_v2.mp3 |
| AR4 | AR4_windup_v3.mp3 | AR4_hit_v3.mp3 |
| AR5 | AR5_windup_v3.mp3 | AR5_hit_v1.mp3 |
| AR6 | AR6_windup_v1.mp3 | AR6_hit_v2.mp3 |
| AR7 | AR7_windup_v1.mp3 | AR7_hit_v1.mp3 |
| AR8 | AR8_windup_v1.mp3 | AR8_hit_v3.mp3 |

Timing reference: the final videos in `/mnt/project-files/sfx-picked/final/AR*.mp4`.

# Class FX previews (Archer, Mage, Assassin)

3D options pages in the style of the Tank page: each move x 3 styles (A/B/C) on the real rig and weapon, mixing the 5 Roblox VFX systems, plus each class's armour set in 3 colourways (attack colours follow the set).

- `engine.js` generic engine (fork of the Tank's fx3d.js); `archer.js`, `mage.js`, `assassin.js` class modules.
- `page.js` + `page_tpl.html` the options page; `build.py <mix> <vid> <out>` builds one folder per class.
- `mix.py` preview sounds: existing ElevenLabs clips (Tank/Warrior) + numpy synthesis. No credits. Real SFX come after Orel picks.
- `render.cjs` renders the mp4 clips (Playwright + ffmpeg); `grab.cjs` contact sheets; `tex2.py` new textures.
- `picks/index.html` the picks sheet source; `mkinfo.mjs` writes its classes.js.

Published: Archer https://claude.ai/artifact/2u4hBqLDEAGfHJfB8WN1Yg, Mage https://claude.ai/artifact/Lc16TAEc7vLSdNSHzDxGbH, Assassin https://claude.ai/artifact/AR5qc152z6a93XYt3NjcSw, picks https://claude.ai/artifact/EAH4J3ymXjXkCFYnwqcW9y
Class colours: Tank void purple-cyan, Warrior cyan, Archer sapphire blue + white, Mage cold white + black (was violet-magenta, too close to the Tank), Assassin red + black.

## Anime 3D impact options (12-04)

Orel sent a TikTok "2D VFX TEST" clip (white cel smears and splash crowns) and asked for that look on our characters, in real 3D.
- `toon.js` cel-shaded 3D volumes: crescent slash, splash crown, cup, jagged shock ring, swirl ribbon, speed spikes, comet lance. Each is a swept mesh with thickness, hard colour bands, noise erosion with a burn line, and an inverted-hull outline. In Roblox: Blender MeshPart + TweenService (size/CFrame/transparency) + scrolling erosion texture; outline = second inverted-normal MeshPart.
- `anime.js` one signature attack per class (Warrior Skyfall Cleave, Tank Titan Slam, Archer Gale Piercer, Mage Starfall, Assassin Crimson Cross) x 3 styles: A ink splash (white volumes, class-colour shadow, black outline), B manga black (black core, class-colour band, white rim, invert frame), C neon toon (black core in glowing colour, 2 invert frames). Slow motion after each hit while the camera keeps orbiting.
- Render: `node anime_render.cjs <served root> <mix dir> <out>`; preview sound: `python3 mix_anime.py <wav dir> <out>` (impacts cut from our existing Tank/Warrior clips + numpy synthesis, no credits).
- Picks: section 9 of the picks sheet (`picks/anime-info.js`, field `anime.<class>`).
- Budget note: the preview meshes are dense (peak 9-16k cel tris per frame without outlines). Game versions should use Blender meshes of about 300-800 tris per layer.

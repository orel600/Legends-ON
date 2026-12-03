# Class FX previews (Archer, Mage, Assassin)

3D options pages in the style of the Tank page: each move x 3 styles (A/B/C) on the real rig and weapon, mixing the 5 Roblox VFX systems, plus each class's armour set in 3 colourways (attack colours follow the set).

- `engine.js` generic engine (fork of the Tank's fx3d.js); `archer.js`, `mage.js`, `assassin.js` class modules.
- `page.js` + `page_tpl.html` the options page; `build.py <mix> <vid> <out>` builds one folder per class.
- `mix.py` preview sounds: existing ElevenLabs clips (Tank/Warrior) + numpy synthesis. No credits. Real SFX come after Orel picks.
- `render.cjs` renders the mp4 clips (Playwright + ffmpeg); `grab.cjs` contact sheets; `tex2.py` new textures.
- `picks/index.html` the picks sheet source; `mkinfo.mjs` writes its classes.js.

Published: Archer https://claude.ai/artifact/2u4hBqLDEAGfHJfB8WN1Yg, Mage https://claude.ai/artifact/Lc16TAEc7vLSdNSHzDxGbH, Assassin https://claude.ai/artifact/AR5qc152z6a93XYt3NjcSw, picks https://claude.ai/artifact/EAH4J3ymXjXkCFYnwqcW9y
Class colours: Tank void purple-cyan, Warrior cyan, Archer sapphire blue + white, Mage cold white + black (was violet-magenta, too close to the Tank), Assassin red + black.

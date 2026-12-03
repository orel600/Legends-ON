# Tank VFX options, 3D preview (round 2)

Page: https://claude.ai/artifact/Sc2HcvDYjSyY4jdb1sv53L. 8 moves (TN1-TN8) x 3 styles (A molten iron, B void gravity, C blood runes) on the in-game Tank rig (`assets/char/tank/char_tank_rig.fbx`) with the rod mesh (`char_tank_weapon.obj`).

Every effect layer maps 1:1 to a Roblox system, so a chosen code ports from `fx3d.js` parameters:
- `burst()` = ParticleEmitter:Emit(n) (count, speed, spread, drag, acceleration, lifetime, size curve, colour sequence). `kind` with `frames` = the flipbook texture in `tex/` (4x4, FlipbookLayout Grid4x4).
- `trail()` = Trail between two Attachments on each ball; `beam()` = Beam (chain glow, square edges, heat rays).
- `ring()`, `sphere()`, `pillar()`, `decal()`, rocks, slabs, thorns = MeshParts / Decals animated with TweenService.
- `post` = client-only ColorCorrection / Bloom / Blur pulse, plus one PointLight per effect.
- Particle counts are shown per card; each effect peaks at <= 40.

The tank poses here are procedural (bone aiming in `poseTank`), not ARI's clips. Build the page: `dev.html` setup is in the thread; the published page embeds the rig as base64 (`a/rig.js`) because artifacts do not serve .fbx.

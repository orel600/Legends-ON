# Tank VFX options, 3D preview (round 2)

Page: https://claude.ai/artifact/Sc2HcvDYjSyY4jdb1sv53L. 8 moves (TN1-TN8) x 3 styles (A molten iron, B void gravity, C blood runes) on the in-game Tank rig (`assets/char/tank/char_tank_rig.fbx`) with the rod mesh (`char_tank_weapon.obj`).

Every effect layer maps 1:1 to a Roblox system, so a chosen code ports from `fx3d.js` parameters:
- `burst()` = ParticleEmitter:Emit(n) (count, speed, spread, drag, acceleration, lifetime, size curve, colour sequence). `kind` with `frames` = the flipbook texture in `tex/` (4x4, FlipbookLayout Grid4x4).
- `trail()` = Trail between two Attachments on each ball; `beam()` = Beam (chain glow, square edges, heat rays).
- `ring()`, `sphere()`, `pillar()`, `decal()`, rocks, slabs, thorns = MeshParts / Decals animated with TweenService.
- `post` = client-only ColorCorrection / Bloom / Blur pulse, plus one PointLight per effect.
- Particle counts are shown per card; each effect peaks at <= 40.

The tank poses here are procedural (bone aiming in `poseTank`), not ARI's clips. Build the page: `dev.html` setup is in the thread; the published page embeds the rig as base64 (`a/rig.js`) because artifacts do not serve .fbx.

## Round 3: hit depth (2026-12-03)
Orel: "still missing some depth in the hits", then "crunchy". Free changes only (no new sounds until Orel picks his moves):
- `HITS` per move lists the contact frames. `warp()` adds hit-stop: the action freezes 35 ms after contact (0.10 s on big hits, 0.05 s on small ones), then catches up over 0.22 s, so it ends in sync with the sound.
- The camera reacts on every contact with a punch zoom (FOV -11% big / -5% small), a forward kick and the existing shake. Bloom and light are capped while frozen, so the held frame stays crisp.
- Wind-up: for 0.38 s before contact the rod heads gather glow and inward sparks.
- Crunch layers in `impact()` / `smallHit()`: white snap sparks (0.16 s), small flying shards, a contrast spike, a crack or rune burn that stays, and late embers and smoke that keep rising.
- `mix.py` `DEPTH()`: a sub drop (52 to 22 Hz) plus pitched-down chop, mining and glass layers from the existing Kenney CC0 clips on big hits, a chop and click on small ones, a 45-90 ms duck before each contact, and slightly more saturation.
- Peaks are now about 40-80 particles on big hits; the in-game port needs the low-graphics fallback.

`LOOK_SPEC.md` is the spec for matching the Tank's look on this page in Roblox (ARI + BOB).

## Round 4: black cores (Orel: "paint it black wrapped in purple/red, that will be the depth", for the attacks)
Every `ring()`, `trail()` and `beam()` now draws a dark twin over its centre with normal blending (`RINGD`, `TRAILD`, `BEAMD`), so the colour survives only as a rim. Each hit and the wind-up add a black orb with a coloured fresnel rim (`darkCore`, the sphere `core=1`), plus a fast burst of black smoke. Style A lost its orange/white (hot #ff4a26), flashes use the main colour, and brightness lifts are replaced by a slight darkening and a contrast punch on contact. Roblox: a second Trail/Beam/mesh in black (LightEmission 0, Transparency 0.05-0.2) inside each coloured one.

## Armour-set sample (https://claude.ai/artifact/LpYRv2LureBJsq378kvU7V)
`loadArmour()` / `setArmour()` in `fx3d.js` mount ARI's Set_Claude pieces (assets/char/tank/armor_claude, mounts json) to the bones at rest and let them follow, the same rule as the game. Colourways (`ways.js`) only swap the 5-cell 40x8 palette; the glow cell gets an emissive mask. Page: `armour.js` + `armour_body.html` (the head adds the three importmap).

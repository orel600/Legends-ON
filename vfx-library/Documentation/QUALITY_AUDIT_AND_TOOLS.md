# VFX quality rebuild: audit + tools verdict (12-05)

Bar (Orel): studio-grade Roblox, not amateur. Keep every pick (shape, colours, timing, sound), much higher quality, sharp details.
Status: audit only. No production until the coordinator/Orel clears the tools question.

## 1. Why our VFX look blurry (root cause, measured)

Every class flipbook sheet is downsampled to small cells (130-341 px) and then drawn at ~500-1800 px on screen
(1346 px viewport, FOV 55, camera ~14 studs, ~51.6 px/stud). Upscale factor = screen size / cell size:

| Class | Worst layers (upscale) |
|---|---|
| Warrior | WB_FinisherGround x4.2, WN3_Release x3.7, WN3_Charge x3.6, WB_Finisher x3.4, WN1 cuts x3.2, WN6_Burst x3.2, WN2_Hit x3.1 |
| Tank | TN8_TitanGround x10.8, TN6_QuakeGround x8.7, TN4_SlamGround x7.7, TN8_Titan x7.2 |
| Mage / Assassin / Archer | cells ~158-325 px, same x2-4 range |

Second cause: the sheets were rendered from 1280x800 sample canvases that already carry soft canvas glow, so the source itself has no hard edges. Third: white blowout. BOB's audit (/mnt/project-files/bob3/sharpness-audit.md item 5) found 53 of 64 emitters at LightEmission >= 0.8, so overlapping particles add up to flat white and wash out the shape and colour. Glow layers stacked on top of soft sheets make it worse.
None of this is a tool limit. It is how the sheets were produced.

## 2. How pro Roblox studios build this look

Reference games for the target look: The Strongest Battlegrounds, Jujutsu Shenanigans, Type Soul (anime battlegrounds VFX; crisp, readable at phone size).
Their common pipeline:
- Shapes = 3D: Blender meshes (crescents, swirls, rings, spheres, spikes) as MeshParts with Neon or scrolling textures, tweened in size/transparency. Resolution-independent, so always sharp.
- Many small ParticleEmitters fired with :Emit() bursts, with small crisp hand-drawn textures (hard alpha, 256-512 px) instead of a few big soft sheets.
- Beams/Trails with scrolling textures for slashes and lightning; Bezier paths for travelling bolts.
- Flipbooks only for smoke/fire/smear accents, drawn at high resolution.
- Tight timing: 1-3 frame anticipation, hard impact frame, fast dissipation; bloom kept low.
- Textures drawn in Photoshop / Clip Studio / Krita; authoring often in a Studio VFX plugin with an emit module.
Our runtime (VfxLibrary + Layers: Burst, Flash, Shell, Ring, Spikes, Bolts, Debris, Decal, Light, Post, Shake) already covers all of these systems.

## 3. Warrior upgrade plan per layer (after clearance)

- Slash smears (WB cuts, WN1, WN4 lunge): move from flipbook to Blender crescent meshes + Beam with a crisp scrolling texture; keep exact arc, colour and timing of the pick.
- Impacts/bursts (WN2_Hit, WN6_Burst, WB_Finisher*): 3D Shell/Ring/Spikes meshes + crisp 512 px star/spark particle textures; flipbook only as a thin accent, re-rendered.
- Charge/release (WN3): Neon mesh core + beams; particles with hard-edged textures.
- Lightning (guard + attack 2): Bolts layer (Beams, jittered) with a sharp core texture instead of soft sheet frames.
- Ground (WB_FinisherGround, cracks): Decal at high res + mesh shards/debris.
- Remaining flipbooks: re-render with tight per-frame crop, >=512 px cells (2x2 per 1024 sheet), fewer frames, supersample then sharpen, hard toon alpha.
- Bloom/Post: cut glow stacking; one short controlled flash per impact.
- LightEmission: default 0-0.3 so colour and the black core read; >= 0.8 only on the 1-2 hot core layers per effect (fixes the 53/64 blowout). Same rule for every class.
- Phone memory: fewer, smaller sheets (Tank/Mage preload all today).
Gate: in-game same-camera before/after clip per class, to MAX.

## 4. Tools verdict

| Tool | Price | What it would add that free tools can't | Verdict |
|---|---|---|---|
| EmberGen | $300 first year (+$180/yr), bundle $525 | Realistic smoke/fire sims. Our look is toon/anime with hard edges; Blender sims + toon shading cover our smoke. | NOT needed (already declined) |
| IlluGen | $20/mo or $300 | Fast procedural VFX textures. Krita + Python + Blender make the same crisp textures; gain unproven. | NOT needed |
| Cartoon Coffee Essentials | $59.99 (~220 ILS) | Ready hand-drawn anime frames (smoke, sparks, slashes). Can't replace picked designs (1:1 rule); useful only for secondary layers (dust, sparks) and the library. Saves drawing time, not quality. | Nice-to-have |
| Cartoon Coffee Mega Pack | $98 sale (~360 ILS) | Essentials + Fire/Lightning/Water/Wind sets. More secondary material for Mage/Archer later. | Nice-to-have; if buying one, Essentials first (in budget) |
| VFX Forge (Studio plugin) | $16.67+ (~62 ILS), pay-what-you-want | Visual authoring/preview of emitters, beziers, mesh flipbooks in Studio. Our pipeline is code + Rojo (files are the source of truth) and already has the same layer types; no licence text on its page; "in development". | NOT needed |

Free stack that reaches the bar (already on Orel's PC): Blender 5.3 (meshes, Freestyle/toon renders at 2-4K), Krita (hand-drawn crisp textures), Python + Pillow/numpy (sheet packing, sharpening, alpha clamp), ImageMagick, FFmpeg, Roblox Studio + our VfxLibrary runtime.

**Bottom line: no tool is a must-have for the required quality.** The blur is a production fault (small cells, soft sources, glow stacking), fixed by moving shapes to 3D and re-rendering textures sharp. Cartoon Coffee Essentials is the one optional buy, for secondary layers only (Orel's call).
Prices to verify at checkout.

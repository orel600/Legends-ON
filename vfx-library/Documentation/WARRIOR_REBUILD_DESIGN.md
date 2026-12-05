# Warrior VFX rebuild: design (brainstorming + plan-design-review), 12-05

Goal (Orel 12-05): same picks (WN1-WN6, WB B, Skyfall, guard, lightning), studio-grade quality, sharp details.
Status: design for approval. No production code yet.

## 1. Context found (brainstorming step 1)

- The picks (claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b) are **vector drawings**: tapered crescents (polygons), filled stars, ellipse strokes, straight lines, jagged bolts, small squares, rotated quads, solid discs. The only soft element is `glow()` (a radial gradient).
- In game they are raster flipbooks: frames rendered at 1280x800 and packed into 341x203 cells. WN1 finisher fills 21% of its sheet; WB_FinisherGround fills 3%. Only 6-32% of visible pixels are hard-edged after downsampling. Shown at x3-4 upscale (Tank up to x10.8). That is the blur.
- BOB: 53 of 64 emitters have LightEmission >= 0.8, so they blow out to white.
- The runtime is already there. VfxLibrary has one RenderStep, pooling, tiers and budgets. Its drivers are Burst, Flash, Shell, Ring, Spikes, Bolts, Debris, Decal, Light, Post, Sound and Shake. WarriorFlipbook already syncs each effect to the clip's Hit marker.

## 2. Approaches (brainstorming step 4)

**A. Re-render the flipbooks sharper.** Render at 2x, crop tight per effect and use cells of 512 px or more across several 1024 sheets.
- Pro: exact pixels, least code.
- Con: phone texture memory rises 4-6x. The big layers stay soft (WB ground, Tank ground), the effects stay flat 2D cards, and the gain is only about x2.

**B. Native vector port in 3D (recommended).** Port each concept primitive, with the concept's own formulas and timing, to resolution-independent Roblox parts:
- crescents, rings, stars, lines and bolts become solid-colour Beams;
- sparks, embers and shards become ParticleEmitters with crisp 128 px textures;
- the glow becomes one soft 256 px radial texture, and smoke puffs become a crisp disc texture.
- Pro: sharp at any screen size, about 6 small textures in total instead of about 40 sheets, ground rings truly flat on the floor, recolour per set for free, and it reuses the library.
- Con: the most code. The particle scatter is re-seeded, not byte-identical, so QUINN's side-by-side decides.

**C. New studio art.** New Blender meshes and hand-painted textures in the reference games' style.
- Pro: the most "AAA anime" look.
- Con: it changes the picks (breaks the 1:1 rule), needs ARI, uploads and Orel's picks again, and is the slowest.

Recommendation: **B**. Use A only for a layer that B can't match, such as heavy smoke. Keep C for the library's new, unpicked effects.

## 3. Design (B)

### 3.1 Primitive map (concept function -> runtime)

| Concept | Runtime driver (new = *) | Notes |
|---|---|---|
| `crescent()` | *Crescent: a chain of curved Beams, 4 layers. Shadow: Dark, LE 0, a .75. Body: Body/Fury, LE 0, a .85. Edge: Edge/Core, thin, LE .5. Highlight: white, thin, LE .35. | Width follows `th*sin(pi*u)^.8` at the segment ends. Each frame the sweep end advances (`eo(a/.1)`), then the arc fades. 8 segments per layer. |
| `star()` filled | Spikes (exists): a triangle fan of Beams, Width1 = 0 | n, ro and ri come from the concept per frame. |
| `star()` outline (parry 14-pt) | *StarRing: a closed Beam polyline | 3 strokes (dark, red, white), as in the concept. |
| `ellipse()` stroke | Ring (exists), rebuilt as a 4-segment Bezier Beam loop | Ground rings (`ry .28/.3`) lie flat in world space. Impact rings (`.55`) are camera-facing ellipses. Width is animated. |
| `bolt()` | Bolts (exists) | 3 strokes on PC, 1 on a phone; the jitter is reseeded every 1/60 s as in the concept. |
| line / X / lunge streak | *Line: a Beam with a Width0/Width1 taper | The poly-streak is a 2-beam taper. |
| `sparks()` | Burst (exists): ParticleEmitter, velocity-parallel, squash from length | Speed `s*(.5-1.2)`, Drag fitted to `a - a^2/(2.4l)`, gravity per concept. |
| squares / embers | Burst with a crisp square texture | |
| `shards()` | Debris (exists), dark quads that spin | |
| smoke circles | Burst with a crisp disc texture (not a soft puff) | |
| `glow()` | Flash with a soft radial texture, additive, capped alpha | The only soft layer, as in the pick. |
| screen darken (WN6), `shake()` | Post, Shake (exist) | |

### 3.2 Space

- Each effect gets a **card frame**: an anchor (the current WarriorFlipbookConfig anchors: impact point, feet) and a CFrame that faces the camera every frame, like the billboard today. It is mirrored for left strikes.
- Concept px become studs through `KnightStuds / KnightPx` per effect, the same scale as today.
- Ground layers use the floor CFrame from the library's floor raycast.

### 3.3 Time

- The frame clock and Hit sync of WarriorFlipbook are kept (FromWindup, MaxHoldSeconds).
- Every layer is a pure function of `a` (time since its key), ported from the concept's `draw()`. One RenderStep updates the live layers.

### 3.4 Colour and value (blowout fix)

- LightEmission is 0 for red and black, at most .5 for cyan and at most .35 for white (the existing GlowColors rule; QUINN 12-03 found additive red reads cream). The concept's `lighter` on the red body is the one deliberate deviation, and it was already approved on 12-03.
- The library's emitters move to the same rule (BOB's 53/64).

### 3.5 Data

- New module `src/shared/VFXLibrary/Warrior/WN1.luau` and so on, one per pick, written in the library's Layer format (the new drivers add fields Points, Profile, Sweep and Card).
- A per-effect flag `WarriorFlipbookConfig.Effects.<id>.Native = true` hands the effect to the library. While false the sheet plays: a dev-only fallback until the effect's gate passes.

### 3.6 Textures (generated by `tools/vfx-library`, sharp, alpha clamped)

- Square 128, Disc 256, Shard 128, RadialGlow 256 and Spark streak 128x32.
- 5 uploads in total. They go through the PC operator to group 1009357979 as Image.

## 4. Plan-design-review (0-10 per dimension, gaps folded into the plan)

| Dimension | Before fix | Gap -> fix added to plan | After |
|---|---|---|---|
| Fidelity to pick | 7 | The particle scatter differs. Port the concept's `rng()` seed algorithm verbatim so each burst repeats the concept's own pattern. | 9 |
| Sharpness | 8 | Sub-pixel beams shimmer. Clamp each beam's width to at least 1.5 screen px from the camera distance, as the concept does (`Math.max(1.5, ...)`). | 10 |
| Phone readability | 6 | Thin cyan edges vanish at 720p. Keep the 1.5 px clamp and the black shadow layer, and check in the forced phone tier. | 9 |
| Timing (anticipation, impact, dissipation) | 8 | No gap in the pick. Keep the concept curves (`eo`, fades). The heavy hit gets 2 frames of hold via the existing hit-stop, with no new anticipation. | 9 |
| Colour / value | 6 | Blowout. Apply the LightEmission rule in 3.4 and cap the Flash alpha at the concept's .7/.4. | 9 |
| Performance | 5 | No beam budget. Add Budget.Beams (PC 160 per effect / 400 total; phone 70 / 160), pooling, phone tiers (1-stroke bolts, 0.5x particles) and PerfProbe frame-time numbers in each gate. | 8 |
| Testability | 7 | Add `compare:` in LibraryTest (sheet vs native, same camera), so QUINN films before and after in one run. | 9 |
| Rollout | 7 | Add the per-effect Native flag. Remove the old sheets only after all Warrior gates pass (NO OLD VFX). | 9 |

## 5. Order and gates

1. Pilot: **WN1 combo (3 cuts) + the shared `impact()`**, the most-seen effect. Gate: in-game 1080p before/after on the real Warrior in Stormguard, PC tier and forced phone tier, with design-review, to MAX.
2. WN2 hit, WN4 lunge, WN6 parry. All reuse `impact()`.
3. WN3 charge/release, WN5 guard bubble (hex cells as a Beam grid or a sharp hex texture on a sphere, decided at that step), lightning.
4. WB B (cuts + finisher + ground), then Skyfall (EnergyImpact gets the same primitives and the sharp textures).
5. Then Tank, Archer, Mage, Assassin, each with the same method and gate.

Out of scope: new picks, new sounds (the picked sounds stay), and characters.

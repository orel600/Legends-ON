# Legends ON art direction: characters and VFX

Status: draft 1 (character thread, 2026-12-04). This is the shared standard for character work and the VFX library (thread "Build a professional VFX library pipeline"). It is written FROM the existing game: the Tripo hero bodies, the picked VFX (docs/concept/picks-final.md) and the colour configs in `src/shared/Config/*FXConfig.luau`. It changes no pick. Where it disagrees with a config, the config wins until BOB changes it.

Audit behind it: `docs/art/character-audit.md`. Benchmark that tests it: `docs/art/benchmark-a-warrior.md`.

## 1. The direction in one line

**"Stylized heroic bodies, neon-toon power."** The heroes stay what they already are (hand-painted, stylized, slightly heroic proportions, from the Tripo bodies). Their power is drawn in the picked Neon Toon language: a black core wrapped in a glowing class rim, white-hot centres. The bridge between the two is the armour: dark shells with thin glowing seams in the class rim colour, so the character itself carries the same "black core, coloured rim" rule as its attacks.

Why this and not a full anime re-model:
- All five bodies, all clips (just re-exported in visual-rig bone space) and the feet work hang on the current meshes. A new body style would throw away the rigs, clips and grounding and cost weeks per class.
- At the phone camera distance (about 12-18 studs) a hero is 120-200 px tall. Read comes from silhouette, value and two or three colours, not from face style. The bodies already pass at that size; what fails is the clutter and style clash on top of them (audit C1-C4).
- The VFX are already anime (picked C, Neon Toon). Matching the characters' accents to them gives one game without re-modelling.

Orel's quality target (12-04, `/mnt/project-files/visual-overhaul/refs/orel_targets_warrior_skyfall.jpeg`): dark armour, glowing seams in the class colour, rich materials, depth and detail, at most 3 colours. We adapt the mood (dark layered plates, thin glowing seam lines, one hot accent), not the sci-fi design.

## 2. Proportions

| Rule | Value |
| --- | --- |
| Height | 5.5 studs authored (R15), shown at `RiggedVisualScale` (Warrior 1.25). One scale per class, set once. |
| Heads | about 6.5-7 heads tall (today's Tripo bodies). Do not shrink heads further: phone faces vanish. |
| Hands, feet | slightly oversized (x1.1-1.2 vs realistic). Weapons read from the hand, boots plant the hero. |
| Width per class | Tank widest (shoulders > 3.3 studs), Warrior broad (3.2), Archer/Assassin narrow (2.6-2.8), Mage widest at the hem (robe). |
| Hit box | always the hidden R15 avatar. Visual changes never move hit boxes. |

## 3. Shape language per class

Each class owns one primary shape. Armour, weapon, cape and VFX silhouettes repeat it.

| Class | Primary shape | Reads as | Silhouette anchor (must survive at 150 px) |
| --- | --- | --- | --- |
| Warrior | squares on a triangle (broad shoulders, tapered waist) | reliable, heavy hitter | one big right pauldron + cape + long blade |
| Tank | big circles and blocks | wall, immovable | the two rods + chain on the back, huge forearms |
| Archer | long thin diagonals | light, ranged | the Wyvern bow (picked C), short cloak, hood |
| Mage | tall triangle (narrow top, wide hem) | arcane, controlled | high collar + long robe + staff (picked C) |
| Assassin | sharp inverted triangles, asymmetry | fast, dangerous | mask, one pauldron, twin daggers (picked C) |

Rules: one dominant silhouette feature per class, never two competing ones. No floating ornaments. No piece smaller than about 0.15 studs (it becomes noise on a phone).

## 4. Colour

### 4.1 Value first

Every hero is built in three value bands: **dark** (60-70 % of the body: shells, cloth), **mid** (20-30 %: skin, leather, secondary cloth), **light/glow** (under 10 %: trims, seams, eyes, weapon edge). Glow is the smallest area, so it reads as power. A hero that is mostly mid-value disappears on grass and stone (audit C8).

### 4.2 Game palette

The VFX palette is Orel's: black, red, white, cyan, blue, purple (vfx-guard-attack-choice), attacks = black core in a coloured rim. Characters use the same hues.

| Class | Shell (dark) | Class cloth (mid) | Glow rim (light) | Small accent | Source of truth |
| --- | --- | --- | --- | --- | --- |
| Warrior | gunmetal / black #1A1D24 | storm navy (the Stormguard blue, darkened) | cyan #4DE8FF (`WarriorFXConfig.Colors.Edge`) | red #B0122A (`Colors.Body`), white core | WarriorFXConfig.Colors |
| Tank | void black | void purple | cyan + purple (void set) | blood red runes (TN1-8 C) | TankLookConfig, TankFXConfig, LOOK_SPEC.md |
| Archer | dark leather | sapphire blue, no green | sapphire #7FA6FF (picked set, Orel's default) | white | ArcherFXConfig |
| Mage | night navy | silver frost | frost white, colder and whiter, about #E7F4FF (picked set) | none (no gold: gold is reserved for the Legendary grade) | MageFXConfig |
| Assassin | black | crimson (picked set) | crimson solid, white glow edges; lifted for phones (Nir: too dark) | white | AssassinFXConfig |

Rules:
- Only white and cyan-family colours glow on characters (Neon / emissive). Red and black stay solid and unlit, as in `WarriorFXConfig.GlowColors` (red glow reads cream over grass, QUINN 3.12).
- Archer has no green: forest green sinks into town grass and reads as Nir's Uncommon grade colour (MAX/DANA 12-05). Mage glow stays whiter and colder (about #E7F4FF) so it never overlaps the Archer's sapphire #7FA6FF.
- At most 3 hues per hero plus white. The skin and hair are not counted.
- A set's accent and the class's attack colours must be the same family. A hero whose armour, tabard, weapon and VFX are four different hues fails (audit C4, today's Warrior).

### 4.3 Skin and hair

Skin: warm, slightly desaturated, not orange; one tone ramp per hero painted into the albedo with no baked shadows darker than 25 % below the base. Hair: dark value, one rim highlight band painted in, no strand noise.

## 5. Materials (Roblox)

Roblox renders here with `Lighting.Technology = Future`. Plastic with a flat colour reads as grey toy plastic under Future (audit C3).

| Surface | Roblox setup | Roughness | Metalness |
| --- | --- | --- | --- |
| Skin | SurfaceAppearance, ColorMap + RoughnessMap | 0.65 | 0 |
| Cloth, leather | same map set | 0.8-0.9 | 0 |
| Armour shell | same map set | 0.35-0.5 | 0.6-0.8 |
| Trim metal (steel, gold) | same map set | 0.25-0.35 | 1 |
| Glow seams | painted into the ColorMap in the class rim colour + `SurfaceAppearance.EmissiveMaskContent` (live since 2026-02-12); separate Neon MeshParts only where a piece has no SurfaceAppearance | 0.5 | 0 |
| Hair | same map set | 0.55 | 0 |

- Every hero body and every armour set uses a SurfaceAppearance (ColorMap, RoughnessMap, MetalnessMap; NormalMap only where it shows at phone distance, e.g. armour bevels). The Tank's `BodyLook` (assets/models/Tank/BodyLook.rbxmx) is the existing pattern.
- Albedo is de-lit: no baked light direction, no ambient occlusion darker than 25 %. Tripo albedos come lit and must be cleaned (audit C3).
- One 1024 texture set per body, one 512 (or 1024 shared atlas) per armour set. No 2048 on characters.
- No plain Plastic on a hero, ever. Palette-cell textures are fine for blockouts only.

## 6. Detail density

- Big, medium, small: 60 / 30 / 10 % of the surface. Big = plates and cloth panels, medium = straps, belts, bevelled edges, small = rivets and engraving, painted only, never modelled.
- Detail clusters at the face, chest and weapon hand. Legs and back stay calm.
- Edges get a painted light rim on the upper side and a dark line underneath (hand-painted bevel), so shapes read without normal maps.

## 7. Face and hair standard

- Faces are baked into the body (no face bones). Expression is fixed: determined, not angry, not smiling. Fine, given the camera.
- Eyes: clear white / iris / pupil contrast painted at least 6 px wide each on the 1024 map; brows dark and thick. This is what keeps a face readable at 150 px (the Tank eye fix, art/char/tank/renders/tank_eyefix_before_after.png, is the pattern).
- Hair: one solid sculpted mass with 3-6 large locks breaking the silhouette, dark value, one painted highlight band. No hair cards, no strand alpha (overdraw, sorting). Hair never covers the eyes.
- Hair animation: none (rigid with Head). Allowed later only as one extra bone, if a class needs it for identity.

## 8. Clothing, armour, accessories

- **Replace, don't stack.** An armour piece covers the body area it replaces, and the body texture under it is retinted to match. Never a second shoulder pad over a baked one (audit C2).
- Pieces are bevelled (2-segment bevel minimum) and hand-shaped, not extruded primitives. No flat single-plane capes: a cape has thickness, a lining colour, a shaped hem and at least two panels.
- Every accessory answers "what does it say about the class?" If nothing, it goes. Budget: at most 3 accessories per hero (e.g. Warrior: cape, belt medallion, bracer glow).
- Tiers (T1-T3) add coverage and the glow seams, never new colours.
- Rigid pieces follow one bone. Anything that crosses a joint (capes, tassets) is split per bone or pivots from the joint, and is checked in the most extreme clip pose of that class (spin, jump, lunge).

## 9. Lighting and presentation standard

- Technology Future, GlobalShadows on (default.project.json). Phones on low quality draw no shadows, so every hero has the blob shadow (`ModelSwapConfig.HeroShadow`).
- **Hero rim light:** the local hero gets two small rim SpotLights behind the shoulders in the class rim colour (generalising `TankLookConfig.Rims`), dropped to one light at low quality. This keeps the dark-value heroes readable on bright town grass and in dark arenas.
- **Arena grade:** ColorCorrection with a little contrast (+0.1) and saturation (+0.1); Bloom with a high threshold (0.95) so only Neon trims and VFX cores bloom. The Tank's arena preset is the template.
- **Town / open world:** no heavy grade; the rim light does the work.
- Camera: the default third-person camera at its default distance is the presentation camera. Nothing is tuned for screenshots only.
- VFX never hide the hero for longer than 0.15 s; a full-screen flash is under 0.1 s and at most once per attack.

## 10. Visual hierarchy (what the eye reads, in order)

1. Enemy telegraphs and danger (red ground decals, boss wind-ups).
2. The local hero's silhouette and its rim.
3. The active attack VFX core (white / cyan).
4. Other players' heroes.
5. Enemies' bodies.
6. Environment.

Characters must not beat 1, and the environment must never beat 2. If the environment is brighter or more saturated than the hero, the fix is the rim light and the hero's value bands, not darkening the world.

## 11. Phone budgets (per hero, everything visible)

| Item | Budget |
| --- | --- |
| Triangles: body | 8,000 (Tank 11,400 today, to come down) |
| Triangles: armour set T3 | 3,000 cumulative, 700 per piece |
| Triangles: weapon(s) | 1,500 total |
| Triangles: whole hero | 12,500 max |
| MeshParts per hero | 25 max (body + set + weapons + glow) |
| Textures | body 1024 set, armour 512-1024 set, weapon atlas 512 |
| Lights | 2 rim SpotLights on the LOCAL hero only, 1 at low quality, 0 on other players |
| Particles on a hero at rest | 0 (no idle sparkles except a set's T3 effect, max 8 particles/s, off at low quality) |
| RenderFidelity | Automatic on every part |

## 12. How a character change is accepted

1. Blender renders are only for the artist. Acceptance is a full, uncropped in-game Studio Play video of the real hero, rig, set, weapon, VFX and sound, before next to after (CLAUDE.md rule 14).
2. Phone check at quality 1-3 (no shadows, no lights) and at Automatic.
3. The budget table above is filled in for the piece.
4. The asset register row (docs/art/asset-register.md) is filled in.

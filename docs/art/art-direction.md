# Legends ON art direction: characters and VFX

Status: **LOCKED v2.1. Palette law = Dark Fire (Orel 2026-12-26); R5-R7 resolved below; one scope point OPEN (P1)** (LO-STAGE0 item 6, Orel's order 2026-12-25, DANA; branch, pending Orel's verdict). This document is the art direction. A config that disagrees with it is a bug to fix, except where section 0 names the config as the winner. Rules that depend on the palette law are marked **pending Orel's palette pick** (item 7) and stay as they are until he picks. Earlier status (kept for history): draft 1 (character thread, 2026-12-04), "where it disagrees with a config, the config wins until BOB changes it". Bar: `docs/art/quality-bar-b08.md`. Replaces `docs/concept/art-style.md` (SUPERSEDED).

Audit behind it: `docs/art/character-audit.md`. Benchmark that tests it: `docs/art/benchmark-a-warrior.md`.

## 0. Reconciliation with the configs (one winner per conflict)

Checked against main `7c729e86`. "Doc" = the line in this file is the law, and the config changes on a branch (BOB). "Config" = this file was changed to match the config. "Pending" = it waits for Orel.

| # | Conflict | Doc said | Config says (main 7c729e86) | Winner | Why |
|---|---|---|---|---|---|
| R1 | Who wins | config wins until BOB changes it | - | **Doc** | Orel's Stage 0 item 6: one locked direction |
| R2 | Arena bloom | Bloom threshold 0.95, from the Tank arena preset (section 9) | `PolishConfig.luau` L55: arena `Run = glow(0.35, 28, 1.5, 0, 0.5)`, i.e. threshold 1.5, because 0.9 made HP bars haze over the hero; `TankLookConfig.luau` L23 still says 0.95 | **Config (PostGlow Run)** | phone-checked; PostGlow is the one glow owner (item 3). Section 9 is updated. TankLook's own Bloom is a second owner, so BOB has to check it under item 3 |
| R3 | Hero rim numbers | 2 rim SpotLights in the class colour, 1 at low quality | `HeroRimConfig.luau` L5, L31-32: Warrior cyan 0.35 / 0.2 (lowered from 3 / 1.6 so the steel reads as steel); L35-36: Warrior rim only under BenchmarkLook | **Config numbers, doc rule** | the rule is the same, and the low numbers were Orel-reviewed passes. Item 1 makes the rim live |
| R4 | Red light on a hero | red and black stay solid, never lit (4.2) | `HeroRimConfig.luau` L25: Tank left rim `FF1A2E`, brightness 2 | **Config** (Orel's Tank pick, LOOK_SPEC "purple right, red left") | a pick is never changed by a doc. It is listed as an exception, and item 8 proposes moving the Tank's red off the telegraph hex |
| R5 | Telegraph red reused | danger red is priority 1 (section 10) | `AssassinFXConfig.luau` L20 crimson Main `FF1A2E`; `TankFXConfig.luau` L22 blood Main `FF1A2E`; `HeroRimConfig.luau` L25 | **Doc for NEW effects** (Dark Fire red is a deep crimson, never the telegraph's bright `FF1A2E`); **existing picks unchanged** (P1) | the law applies to new effects; Assassin/Tank are approved picks, recoloured only if Orel asks (item 8 proposal stays a proposal) |
| R6 | Game VFX palette | black, red, white, cyan, blue, purple (4.2) | Dark Fire (policy 05 L38-39): crimson + ember orange; B08: pale gold #F7D18A | **Dark Fire** (Orel 12-26). B08 pale gold is out as a colour | Orel's ruling 2026-12-26 18:46Z (relayed by MAX): **palette law = B, Dark Fire**. New effects: black/charcoal core, deep red + ember orange, no persistent white/cream flame bodies, no world darkening |
| R7 | Mage colours | frost white #E7F4FF glow, no gold | `MageSpellFXConfig.luau` L15 violet, L39 ice blue; `MageFXConfig.luau` L116 light `BFEAFF`; policy 05 L38 Dark Fire for the Fire Mage | **Dark Fire for every NEW Mage effect**; the existing Mage configs stay until Orel asks (P1) | the law; approved effects are not recoloured unless Orel asks |
| R8 | Whole-hero triangles | 12,500 max (section 11) | 49,861 tris (`docs/art/warrior-aaa/correction-pass-evidence.md` L109) = the "07 - Game v4" collection in warrior_v6.blend (ARI 12-25), not the shipped V6. V6 body + Stormforged6: NOT MEASURED | **Doc** as the phone target; the over-budget sets get logged in `docs/art/budgets.md` | a budget that is never kept is not a budget. **Open:** the V6 count (NOT MEASURED) |
| R9 | Hero outlines | not covered | `PolishConfig.luau` L70: Style "Off" (L63 Enabled true) | **Config** until Orel's item 2 verdict | the film decides |
| R10 | Highlight cap | not covered | `PolishConfig.luau` L89: `HighlightCap = 31, -- Roblox limit` | **Config value 31 kept as OUR cap**, not a Roblox limit | official Roblox limit = 255 per client (BOB, create.roblox.com/docs/effects/highlighting); the comment at L89 is stale |
| R11 | Warrior PBR body | every hero uses a SurfaceAppearance (5) | `HeroSurfaceConfig.luau` L27 `Enabled = false`; on only under BenchmarkLook (`BenchmarkLookConfig.luau` L2-7); NormalMap empty (L45) | **Doc** (item 1 graduates it on a branch) | Orel's Stage 0 item 1 |

Exceptions to the rules below: R4 (the Tank red rim) only.

**P1, OPEN scope point (not a decision):** the Dark Fire law applies to **new** effects. Approved class effects (e.g. the Warrior's cyan `WarriorFXConfig.luau` L79, the Archer's sapphire, the Tank's void) are **not** recoloured unless Orel asks. Still open: how a cyan or sapphire class accent sits inside a Dark Fire law (see `docs/concept/class-palette-proposal.md`), and whether `docs/production/nova/policies/05_Creative_Pipeline.md` L38 ("Fire Mage direction") is widened to the game (MAX's area).

**Known gap, one glow owner:** `src/shared/Config/TankLookConfig.luau` L23 still has its own arena `Bloom = { Intensity = 0.6, Size = 24, Threshold = 0.95 }`, alongside PostGlow. Until BOB moves it under PostGlow (Stage 0 item 3), the one-glow-owner rule is not met in the arena.

## 0b. Standing direction (Orel, 2026-12-26 20:40Z)
1. **Thick silhouettes with volume.** Flame bodies are layered and dense. No thin lines, no flat cone blasts.
2. **Realistic ground damage.** Real cracks with depth, broken and raised edges, and an ember glow from inside the crack, done in the material, not with extra lights. Scorch and soot around them, plus dust and debris. No flat lines, no stickers: the mochi `crack_radial` decal was rejected for this.

3. **Camera-facing parts look right from any camera, at any moment** (MAX 12-26, after the Dragon's Maw failure): scene cuts, a player turning the camera, a teammate watching from the side. A sprite or billboard never keeps the rotation it had at cast time. This is checked from a **live run** only (`docs/art/take-checklist.md` H8).
4. **No mochi VFX at all** (Orel, 2026-12-27 22:16 local; `/mnt/project-files/dragons-maw-final/WORK_ORDER.md`, last section). No mochi effect, texture, flipbook, mesh or emitter anywhere: not as a support layer (smoke, embers, hit accents, residue), and not recoloured. Everything is original work by the team. The mochi files and catalogue are kept, just unused. *Superseded:* the 12-26 rule "mochi = support layer only" (it was never written into this doc). The folder name `mochi-proof/` in the paths below is only where files live; it is not a source of VFX.
5. **How a new effect is made** (Orel's 12-27 order, `/mnt/project-files/dragons-maw-final/WORK_ORDER.md` "Order of work" 2-4 and "Added after reading the full order"): reference first, with 3 external reference frames, each broken down into core, tongues, rhythm and silhouette before building. One component alone before anything around it. The peak is measured first in the normal gameplay camera at phone size against B08. Before any measurement, the eye check: the peak reads as "fire" in one second, or it fails whatever the numbers say.

Items 1-2 are graded in `docs/art/take-checklist.md` rows S7 and S8. Ground damage is judged at the real scene and gameplay camera distances plus the phone frame. Close and low-angle stills are diagnostics only.

## 0c. Ultimate scenes (Orel, 2026-12-26 20:44Z)
An ULTIMATE gets a full attack scene: controlled darkening, a replaced sky, a choreographed camera, a short time slow-down (presentation only, on the caster's client) and synced sound. Dragon's Maw jet is the first proof. The caster gets the full scene. Everyone else gets a shortened version that never stops their game.

**Overrides, for ULTIMATE SCENES ONLY:**
- Dark Fire rule 7, "the world is never darkened" (`docs/production/nova/policies/05_Creative_Pipeline.md` L39 @ `7c729e86`): controlled darkening is allowed inside an ultimate scene.
- "No in-game camera move": the presentation camera is the default third-person camera (section 9 here), and the Archer's approved in-game differences include "no camera moves" (project memory, Orel 12-04). A choreographed camera is allowed inside an ultimate scene.

**Regular attacks keep both rules.** The Cutscene Designer row (policy 05 L16: hand-back, readability, reduced-motion path and skip, no cinematics on basic attacks) applies to every ultimate scene.

**Open design questions (listed, NOT decided):**
1. Can the caster be hit, or take damage, during the scene?
2. Two players firing an ultimate at once: whose scene plays, and do they overlap, queue, or does one play shortened?
3. Can the caster move or aim during the scene?
4. The reduced-motion / short / off path for the caster (policy 05 L16).
5. Photosensitivity limits on flashes and darkening ramps (flash rate, luminance step, ramp time). Note: section 9 says a full-screen flash lasts under 0.1 s, at most once per attack. Does that hold inside a scene?
6. Both players are casters (party): what each player sees of the other's scene.
7. Stage transitions: a scene running when a wave, room or stage changes, or when the boss dies.
8. (Added by DANA) Section 9's "VFX never hide the hero for longer than 0.15 s": does it apply to the caster's full scene?

### 0c-Q1. Recommendation (design only, not a decision): caster safety during the scene
Proof timing: the camera is away from normal play for **2.85 s** (0.40 announce + 1.20 at 0.4x slow motion on the caster's client only + 1.25 result with hand-back). The server keeps normal time, so the caster can be hit blind.

Existing mechanics on main `7c729e86`:
- `HealthService.luau` L22: an `invulnerable` flag ("debug god mode; later also i-frames"), checked at L189 and set at L302. It also makes the caster an invalid target (`AttackService.luau` L175-176), and the revive grace already uses it (`DownedService.luau` L159-162).
- Dodge i-frames as a **damage modifier**: `AttackService.luau` L916-929. Creature hits become 0 for 0.25 s (`CombatConfig.luau` L267-269). Hits with no creature attacker (environment) still land.
- Guard takes x0.5 (`CombatConfig.luau` L279).
- Modifiers run in registration order (`HealthService.luau` L62, L195, L310).
- Stagger respects `CanBeStaggered`. The stage 1 boss has it false (`WaveConfig.luau` L413).

| Option | Gameplay change | Risk | Server must enforce |
|---|---|---|---|
| A. No protection | none | the caster loses HP while unable to see. Feels unfair, and players would cast only when no enemy is near, which kills the "throw it into the crowd" fantasy | nothing new |
| B. Damage x0.5 during the 2.85 s | the caster still takes hits, at half | still blind damage. Stacked on guard it gives x0.25. Small abuse | a "scene" modifier in the dodge pattern; a server-side window keyed to the cast, never to the client's camera |
| C. Creature-hit immunity for the 2.85 s (**preferred**) | creature hits = 0 while the camera is away. Environmental damage still lands | **boss:** an ultimate can be timed over a slam (about once per stage, since the meter gates it). **Co-op:** only the caster is safe, and allies are not. **Stage 1:** the meter fills around once per stage, so the effect is small | the dodge-pattern modifier with a server window (cast start + 2.85 s), registered next to "dodge". **Not** the `invulnerable` flag: it also stops targeting, and the revive grace already uses it, so two owners of one flag could switch each other off. Ends early on death, leave or interrupt (H6) |
| D. Stagger enemies near the caster on cast | nearby regulars stagger, so fewer hits come in | bosses and `CanBeStaggered = false` creatures still hit. A ranged attacker still hits. Partial protection only | a radius and stagger on cast, respecting the flags. No new remote |

**Preferred: C**, plus D if Orel wants the cast to *feel* protective too. Why: the scene takes the caster's eyes away for 2.85 s, so the game takes the danger away for exactly that window, and no longer. It reuses the existing dodge modifier pattern, so it isn't a new defensive system. Open for Orel: whether a boss slam that is already telegraphed when the cast starts still lands (a strict variant of C).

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

The VFX palette is Orel's: black, red, white, cyan, blue, purple (vfx-guard-attack-choice), attacks = black core in a coloured rim. Characters use the same hues. **Palette law (Orel 2026-12-26): Dark Fire (R6).** New effects use a black/charcoal core, deep red and ember orange, a brief white-hot contact flash only, no persistent white/cream flame bodies, and never darken the world. Gold is not added. Approved class colours above stay (P1). **Reference colours, PENDING QUINN's next stills (not fixed):** deep red about RGB 140, 48, 36 and ember about RGB 245, 150, 90. Both pass the hot-pixel gate (`docs/art/take-checklist.md` 2a): deep red V 0.55 / S 0.74 and ember V 0.96 / S 0.63, both inside 0.45-0.75. The deep red sits near the top of the band. Proposal: `docs/concept/class-palette-proposal.md`.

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
- **Arena grade:** ColorCorrection with a little contrast (+0.1) and saturation (+0.1); Bloom from PostGlow `Run` (threshold 1.5, R2) so only Neon trims and VFX cores bloom and HP bars never haze. PostGlow is the one glow owner.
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
| Triangles: whole hero | 12,500 max (R8: shipped V6 NOT MEASURED; see `docs/art/budgets.md`) |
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

## Native Skill Preflight (Orel 2026-12-26 22:25Z rule; format `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`)
| Skill (name, version or SKILL.md hash) | Files and lines read | What it decided here | Status |
|---|---|---|---|
| VFX Designer 2.2 (`vfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\vfx-designer`, unreachable from the cloud) | should inform 0b/0c (flame volume, ground damage) and R6; pending a PC read | not opened |
| Rig Animator 1.0 (`rig-animator`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\rig-animator`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Blender 3D Modeler 1.4 (`blender-3d-modeler`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\blender-3d-modeler`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| SFX Designer 1.5.0 (`sfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\sfx-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Cutscene Designer 1.0 (`cutscene-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\cutscene-designer`, unreachable from the cloud) | policy 05 L16 row (hand-back, reduced motion, skip) cited for 0c, from the repo policy, not from the skill | not opened |
| UI Designer 1.0 (`ui-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\ui-designer`, unreachable from the cloud) | N/A: no UI rule here | not opened |
| Project skills brainstorming / plan-design-review / humanizer (`/mnt/project-files/skills/`) | not opened for this delivery (only their headers, on 12-19, for another task) | nothing | not opened |

1. **Skills read:** none of the six. They exist only on Orel's PC and cannot be opened from DANA's cloud session. Nothing here is taken from them, and nothing is marked from memory.
2. **Sources checked:** repo @ `7c729e86`: `docs/art/art-direction.md` (draft 1, whole file); configs cited in section 0 with path:line (PolishConfig L55/L63/L70/L89, TankLookConfig L23, HeroRimConfig L5/L25/L31-36, AssassinFXConfig L20, TankFXConfig L22/L438, MageSpellFXConfig L15/L39, MageFXConfig L116, HeroSurfaceConfig L27/L45, BenchmarkLookConfig L2-7, WarriorFXConfig L79-91); `05_Creative_Pipeline.md` L16, L38-39; `warrior-aaa/correction-pass-evidence.md` L27-29/L109; for 0c-Q1: HealthService L22/L62/L189/L195/L302/L310, AttackService L175-176/L916-929, CombatConfig L267-269/L279, DownedService L159-162, WaveConfig L413. Rulings relayed by MAX (Orel 12-26 18:46Z, 20:40Z, 20:44Z; MAX's camera-facing rule 12-26 23:00Z, footage not seen by DANA); Orel's 12-27 no-mochi ruling and order via `/mnt/project-files/dragons-maw-final/WORK_ORDER.md` (the coordinator's rendering; the full order on Orel's PC was not read by DANA) and ARI's 12-25 triangle note (via the coordinator). **Vault:** unavailable to DANA (no access from the cloud). **NOVA receipts:** none used.
3. **Deviations:** the order (policy 05 "Native Skill Preflight", `docs/production/nova/policies/05_Creative_Pipeline.md` @ `7c729e86`) says to inspect the original skill files before creative planning. Not done: they are PC-only. Rulings 0b/0c are written as MAX relayed them; the original wording from Orel was not seen by DANA.
4. **Status per item:** section 0 rows Inspected + Verified (self: path:line re-read on main); 0b, 0c Inspected (relayed rulings); 0c-Q1 Planned (recommendation only); reference colours Planned (pending QUINN stills).

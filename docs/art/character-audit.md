# Character visual audit (Part 1, character side)

Status: audit only, 2026-12-04 (character thread). Nothing in the game or in `assets/` was changed. The VFX, environment-presentation and VFX-pipeline side is audited by the VFX thread (`vfx-library/Documentation/AUDIT_AND_PLAN.md` on its branch).

Base inspected: integration branch PR 249 (`claude/project-thread-6ewvzp`, f955610) and main (9f6f31f).

## 1. What exists today

| Area | What the files say |
| --- | --- |
| Bodies | 5 Tripo AI bodies (one skinned MeshPart each), cleaned by `art/char/process_tripo_char.py`: welded, decimated to <= 8,000 tris, 5.5 studs, one embedded 1024 colour texture. Warrior/Archer/Assassin/Mage 7,759 tris; Tank 11,423 tris. |
| Rigs | `art/char/warrior/rig_r15.py`: 17 R15-named Bones from per-class height fractions, Blender bone-heat auto weights plus scripted fixes (skirt, robe, shoulders, armpits), max 4 influences. Templates `ServerStorage.Models.Characters.<Kit>Rig`. |
| Hosting | `ModelSwap` hangs the rig on the hidden R15 avatar with one weld (docs/tech/rigged-visuals.md). `HeroVisuals` and `RiggedVisuals` are on for all 5 on PR 249. Warrior shown at 1.25 scale. |
| Animation | `CharacterAnimator` mirrors the stock R15 movement tracks onto the rig; attack clips from `AnimationConfig` (ARI's KeyframeSequences, re-exported in visual-rig bone space; feet grounding in progress). |
| Armour sets | Procedural Blender shells (`art/char/<class>/armor_*/build_armor.py`), one 5-cell palette PNG per set, Plastic material, one MeshPart per piece riding one bone (`ArmorSetConfig`, `ArmorMount`, `ArmorCapFollow`). Stormguard 18 parts / 2,732 tris at T3; Wildwatch 1,768; Nightfang 1,808; Starmantle 1,316; Crown 1,240; Tank "Claude" 3,982. Only Stormguard has a model file in the repo (`assets/models/ArmorSets/Stormguard.rbxmx`). |
| Materials | Bodies: one TextureID colour map, no SurfaceAppearance, except the Tank (`assets/models/Tank/BodyLook.rbxmx`: Color, Metalness, Roughness maps). Armour: Plastic + palette; glow pieces turned Neon at runtime. |
| Weapons | Separate meshes on hand Bones through `RiggedGrip = "Constraint"`. Tank rods 2 x 292 tris + chain 960; Wyvern bow; Stormrend / picked weapon C. |
| Lighting | `Lighting.Technology = Future`, GlobalShadows on, Ambient black, Brightness 2 (default.project.json). Arena rooms set their own ambient (RoomLookConfig). Only the Tank has a hero look (`TankLookConfig`: purple/red rim SpotLights, arena grade, bloom). Blob shadow under every hero (`HeroShadow`). |

Evidence looked at: the static proofs (`art/char/<class>/renders/char_<class>_static_proof.png`), the armour sheets (`art/char/armor_style/renders/`, `art/char/warrior/armor_stormguard/renders/`), the extracted body textures, and in-game frames from QUINN's videos in the project files (`WB_ingame_fac6f71.mp4`, `Tank_6114319.mp4`, `feet_all_classes_fac6f71.png`).

## 2. Problems found

Effort: S = under a day, M = 1-3 days, L = a week or more (one artist session). Improvement: what a player would notice on a phone.

### C1. Two art styles on one hero (the biggest problem)

- **What is wrong:** the bodies are painted, organic, stylized-realistic. The armour sets on top are flat-coloured, hard-faceted extruded primitives (the Stormguard pauldrons and chest are bands of flat grey and blue; the cape is a single flat blue slab).
- **Why it looks unprofessional:** the eye reads two games glued together, the classic "marketplace kitbash" look. Primitive shells read as placeholder art next to a detailed body.
- **Cause:** the sets were built procedurally by script (`build_armor.py`) for speed and fit (0 % poke-through), with a 5-cell palette and no sculpting, bevels or painted texture. The style note itself calls them "simple shapes", approved as direction only.
- **Improve or replace:** replace the set geometry and texture; keep the pipeline parts that work (the mounts JSON, bone-per-piece rule, tier tables, `ArmorMount` code, the poke check).
- **Effort:** M per set (L for all 5). **Improvement:** very high; it is the first thing anyone sees.

### C2. The armour stacks on armour that is already baked into the body

- **What is wrong:** every Tripo body already wears clothes and armour (the Warrior has its own pauldron, bracers, tabard and boots). The sets sit on top, so the Warrior at T3 has two pauldrons, two bracers and two belts layered.
- **Why:** bulk without design, doubled shapes, the silhouette goes lumpy; each layer is a different colour family.
- **Cause:** the bodies were generated fully dressed; the sets were designed as overlays ("Orel 17.11: original body + reusable overlays").
- **Improve or replace:** keep the overlay system, but each set piece must REPLACE the baked piece under it: cover it fully and retint the body texture under it to the set colours, so nothing doubles.
- **Effort:** M (with C1). **Improvement:** high.

### C3. Materials: flat colour maps, mostly Plastic, no surface response

- **What is wrong:** 4 of 5 bodies have only a colour map; armour is Plastic with palette colours. Metal, leather, skin and cloth all respond to light the same way.
- **Why:** under Future lighting this reads as grey toy plastic; the steel never catches a highlight, skin looks waxy.
- **Cause:** the Tripo export path writes only a colour texture; the armour palette is colour only. The Tank's SurfaceAppearance proves the path works but was never applied to the others.
- **Improve:** yes, no replacement needed: a SurfaceAppearance per body and per set with a roughness and metalness map made from masks of the existing colour map.
- **Effort:** S-M per class. **Improvement:** medium-high, especially in the arena (dark rooms with coloured light).

### C4. Colour identity is noisy (worst on the Warrior)

- **What is wrong:** the Warrior shows four hue families at once: teal tabard (body), storm blue armour (Stormguard), red + cyan attacks (`WarriorFXConfig.Colors`), purple weapon glow. In game the cape even reads brown.
- **Why:** no single colour says "Warrior". Next to the Tank (black + purple, consistent body, set and VFX) it looks unplanned.
- **Cause:** body, set and VFX were coloured at different times by different people. The VFX moved from blue to red ("Body_legacy" blue kept in config) after the set was built blue.
- **Improve:** yes: retint body cloth and set accents to the art direction palette (gunmetal + storm navy + cyan glow + small red accent). No picked VFX or weapon changes.
- **Effort:** S (texture work) with C1. **Improvement:** high for class readability.

### C5. Fragmented texture layout (UVs)

- **What is wrong:** the Tripo UV atlas is hundreds of tiny islands (see the extracted 1024 maps): no island is bigger than a few percent of the texture, and the face shares space with everything else.
- **Why:** at phone mip levels the colours of neighbouring islands bleed into each other, so seams and edges go muddy; face, eyes and trims cannot be hand-painted cleanly; most texels are wasted.
- **Cause:** Tripo's automatic UV unwrap, kept through decimation.
- **Improve:** re-unwrap each body with clean islands (head and face get about 20 % of the texture), then bake the old colours onto the new layout in Blender. The mesh, weights and rig do not change, so animation compatibility is kept.
- **Effort:** M per class. **Improvement:** medium overall, high on faces and trims. It also unlocks C2, C4 and C6.

### C6. Faces and hair are soft and small on a phone

- **What is wrong:** faces are a few dozen texels with low eye contrast; hair is one baked lump with strand noise painted on. The Tank needed an eye fix already.
- **Why:** at 150 px tall, the face reads as a skin blob; heroes lack personality.
- **Cause:** texture resolution split across fragmented UVs (C5); Tripo's painted detail is too fine for the camera distance.
- **Improve:** after C5, repaint eyes and brows with stronger contrast and give hair a single highlight band and 3-6 bigger locks in the silhouette. No hair cards (overdraw).
- **Effort:** S-M per class after C5. **Improvement:** medium.

### C7. Topology and deformation

- **What is wrong:** decimated triangle soup (no edge loops at joints); bone-heat weights with scripted patches. Rigid armour pieces and the flat cape can clip in the big clips (spin, lunge, leap).
- **Why:** elbows, knees and shoulders pinch; capes cut through legs on the run.
- **Cause:** AI mesh + auto weights; the cape is one rigid panel on UpperTorso.
- **Improve:** keep the meshes (re-topology would break rigs and clips); fix by weight paint touch-ups at shoulders/elbows only where the clip strips show stretching, and by splitting/pivoting cape and tassets (art direction section 8).
- **Effort:** S-M. **Improvement:** medium, visible only in motion.

### C8. Readability against the world

- **What is wrong:** mid-value heroes on bright, saturated town grass and stone; no rim light except the Tank's local one; town lighting is default.
- **Why:** heroes sink into the background, especially at low quality where shadows are off.
- **Cause:** no character presentation standard; the Tank look was a one-class sample.
- **Improve:** generalise `TankLookConfig.Rims` into a per-class hero rim light (local hero only), plus the value bands in the art direction.
- **Effort:** S (BOB, config + one client module). **Improvement:** high, cheap.

### C9. Movement animation is stock Roblox

- **What is wrong:** idle, walk and run are the stock R15 tracks mirrored onto heroic bodies.
- **Why:** a broad armoured Warrior walks like a default avatar; first impression in town is generic.
- **Cause:** `CharacterAnimator` mirrors the default Animate script by design.
- **Improve:** per-class idle and run clips (Moon Animator 2, ARI); some exist (Warrior Idle/Run_Shoulder made for Nir). Mirroring stays as the fallback.
- **Effort:** M per class. **Improvement:** high in town, medium in combat.

### C10. Placeholder-looking weapon heads on the Tank

- **What is wrong:** the rod heads are faceted spheres with a checker of purple and black faces.
- **Why:** reads as low-poly test geometry next to the painted body.
- **Cause:** palette-baked low poly build (`build_tank_weapons.py`).
- **Improve:** keep the approved rods + chain design; smooth-shade/bevel the heads and give them painted metal + glowing rune seams. Not in the benchmark.
- **Effort:** S. **Improvement:** medium.

### C11. Missing model files for most sets

- **What is wrong:** only Stormguard and the Tank's rod/look have `.rbxmx` files in the repo; the other sets and rigs exist as Studio instances.
- **Why:** CLAUDE.md rule 13: art without a model file can vanish on a rebuild and fall back silently.
- **Improve:** every benchmark and production asset lands as `assets/models/<Folder>/<Name>.rbxmx`.
- **Effort:** S each. **Improvement:** none visible, prevents silent regressions.

## 3. What is good and stays

- The bodies' proportions, painted style and silhouettes are a sound base; no class needs a new body.
- The rig pipeline (one builder for all 5, studs export, bone space clips, feet grounding) and the single-weld hosting: keep, never change bone names or rest pose.
- The set system (pieces per bone, tiers, mounts JSON, poke check, budgets): keep; only the look of the pieces is replaced.
- The Tank: consistent body, set, weapon and VFX colours, SurfaceAppearance, rim light. It is the closest thing to the target and the pattern for the others.
- Budgets are already phone-safe (about 10.5k tris for a T3 Warrior).

## 4. Priority

1. C1 + C2 + C4 on the Warrior (Benchmark A).
2. C3 + C5 + C6 on the Warrior (Benchmark A).
3. C8 hero rim light (cheap, all classes at once after the benchmark).
4. After Orel approves the benchmark: the same recipe for Archer, Assassin, Mage, then the Tank's set rebake (approved earlier) and C10.
5. C9 per-class locomotion as its own track with ARI.

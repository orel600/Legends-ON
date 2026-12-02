# Progression art gap (stages 2-3): ARI, 2.12.2026

This inventory is for the Progression milestone (memo `docs/memos/first-outside-players.md`, due 2027-01-11).

Baseline: `integrate/unify-1202` @7f7b944. Everything here was read from files only. Nothing was uploaded and no Studio lock was used.

Sources checked:
- `models/*.rbxm`: Nir's five group files and our six `Orel_*` files.
- `assets/char`, `assets/creatures`.
- `WaveConfig`, `ModelSwapConfig`, `RoomLookConfig`, `ArenaConfig` and `GearConfig`.
- `docs/concept/stage2-v1.md` and `stage3-outline.md`.

`assets/models/` does not exist on this branch: route B wrote our models to `models/Orel_*.rbxm` instead.

## Phone budget used here (ARI's working numbers, not a Roblox limit)

| Kind | Triangles | Texture |
|---|---|---|
| Hero (on screen 2-4x) | ≤ 8k | 1024 |
| Regular creature (several on screen) | **≤ 3.5k** | 1024, 512 for small ones |
| Swarm creature (6-16 on screen) | ≤ 1k | 512 / palette |
| Boss (1-2 on screen) | ≤ 10k | 1024 |
| Prop / set dressing | ≤ 2k | palette or 512 |
| **Whole wave: heroes + creatures on screen** | **≤ 60k** | — |

Measured triangle counts, from `assets/` FBX binaries read with the stdlib parser:
- W1: 688. W8: 720.
- W2-W7, W9 and W10: 6,789-6,790 each.
- Heroes: about 7,760 each; the Tank is 11,423.

## Verdict in one line

**Stages 2-3 are already playable visually:**
- Every creature slot from W11 to W28 has a look, borrowed from a stage 1 cousin through `ModelSwapConfig.CreatureVisualOf` and scaled up.
- Every room has a procedural greybox floor and material.
- No art blocks the milestone.

**The real gap is triangles, not missing models:**
- Large stage 2-3 waves put 85-100k triangles on screen with 4 players.
- With the regular creatures decimated to ~3.4k, the worst wave drops to about 67k and most waves fall under 60k.

## Per-wave load (borrowed looks, peak if every group is on screen together)

Columns:
- **Creatures 2p / 4p:** creature triangles only, at 2 or 4 players.
- **+ heroes:** adds 7,760 triangles per hero.
- **After decimate:** 4 players, with the 6.8k creatures at 3.4k (W10's boss look kept at 6.8k).

| Wave | Creatures 2p | + heroes 2p | Creatures 4p | + heroes 4p | After decimate 4p |
|---|---|---|---|---|---|
| 11 | 6,880 | 22,400 | 11,008 | 42,048 | 42,048 |
| 12 | 37,390 | 52,910 | 53,034 | 84,074 | 60,344 |
| 13 | 40,740 | 56,260 | 61,110 | 92,150 | 61,640 |
| 14 | 43,492 | 59,012 | 58,448 | 89,488 | 62,368 |
| 15 | 33,950 | 49,470 | 54,320 | 85,360 | 58,240 |
| 16 | 21,244 | 36,764 | 31,506 | 62,546 | 52,376 |
| 17 | 40,740 | 56,260 | 61,110 | 92,150 | 61,640 |
| 18 | 10,918 | 26,438 | 20,460 | 51,500 | 44,720 |
| **19** | 48,970 | 64,490 | 70,060 | **101,100** | 67,200 |
| 20 (boss) | 6,790 | 22,310 | 6,790 | 37,830 | 37,830 |
| 21 | 8,256 | 23,776 | 12,384 | 43,424 | 43,424 |
| 22 | 27,160 | 42,680 | 40,740 | 71,780 | 51,440 |
| 23 | 29,912 | 45,432 | 44,868 | 75,908 | 55,568 |
| 24 | 6,288 | 21,808 | 9,760 | 40,800 | 40,800 |
| 25 | 21,810 | 37,330 | 36,110 | 67,150 | 50,200 |
| 26 | 20,370 | 35,890 | 33,950 | 64,990 | 48,040 |
| 27 | 35,390 | 50,910 | 49,690 | 80,730 | 57,000 |
| 28 | 23,122 | 38,642 | 31,288 | 62,328 | 48,768 |
| 29 | 25,250 | 40,770 | 34,824 | 65,864 | 52,304 |
| 30 (twins) | 13,580 | 29,100 | 13,580 | 44,620 | 41,230 |

Notes on the estimate:
- It is an upper bound: groups may arrive staggered.
- Brood mothers (W25) add broodlings (W26, W1 look, 688 each) over time.
- Stage 2+ needs at least 2 players, so the 2p columns are the common case.
- No new textures: every borrowed look reuses its cousin's mesh and texture, so stage 2-3 adds **zero** texture memory.

## Asset list

### Creatures

| Slot | Role | Look now | Triangles | Status |
|---|---|---|---|---|
| W11 ember swarm | swarm, up to 16 | W1 | 688 | **exists** (within swarm budget) |
| W12 shield spitter | regular | W2 | 6,790 | **needs work:** decimate W2 |
| W13 leaping charger | regular | W3 | 6,790 | **needs work:** decimate W3 |
| W14 storm flyer | regular, up to 8 | W4 | 6,790 | **needs work:** decimate W4 |
| W15 juggernaut | regular | W6 | 6,790 | **needs work:** decimate W6 |
| W16 warden | buffer | W8 | 720 | **exists** |
| W17 crusher | regular | W7 | 6,790 | **needs work:** decimate W7 |
| W18 champion | elite | W9 | 6,790 | **needs work:** decimate W9 |
| W19 stage 2 boss | boss | W10 | 6,790 | **exists** (within boss budget). Unique model optional |
| W20 ember bomb | swarm | W1 | 688 | **exists** |
| W21 mender | spitter | W2 | 6,790 | **needs work** (same W2 decimate) |
| W22 shade | regular, up to 6 | W5 | 6,790 | **needs work:** decimate W5 |
| W23 mortar | ranged | W8 | 720 | **exists** |
| W24 bulwark | guard | W6 | 6,790 | **needs work** (same W6 decimate) |
| W25 brood mother | big, slow | W9 | 6,790 | **needs work** (same W9 decimate) |
| W26 broodling | hatched | W1 | 688 | **exists** |
| W27 twin "Ashblade" | boss | W10 | 6,790 | **exists**. Unique model optional |
| W28 twin "Cinder Seer" | boss | W7 | 6,790 | **exists**. Unique model optional |
| W5Half (stage 1) | split half | none | — | **missing**, the only `[Models] MISSING` line. Could borrow W5 like the others (one `CreatureVisualOf` line, BOB's area) |

**Decimating seven meshes covers all 11 "needs work" rows:** W2, W3, W4, W5, W6, W7 and W9.

Visual sameness:
- The twins W27 (W10 look) and W19 (W10 look) share one body. So do W12 and W21 (both W2), and W15 and W24 (both W6).
- Players will notice this in stage 3. Unique looks are optional per both concept docs ("until they have their own models").
- If Orel wants them, the cheapest order is:
  1. **Twins W27 + W28.** Stage 3's finale, 2 models at ≤ 10k each.
  2. **W19.**
  3. Recolour-only variants: a new texture on the same mesh, for W12/W21 and W15/W24. This costs one image upload each, not a mesh.

### Characters and gear

| Asset | Where | Triangles | Status |
|---|---|---|---|
| 5 hero statics + 5 rigs | `assets/char`, `Orel_Characters.rbxm` | ~7.8k (Tank 11.4k / lite 7.1k) | **exists.** Tank is over 8k: use its 7.1k static_lite where the full model is not needed |
| Decimated warrior | tools-lab | — | **waiting on Orel's yes** (not imported) |
| Nir's weapons: EmberEdge, Frostbite, Bloodfang, Stormcaller, Dawnbreaker, CindermawJaw, 3 legendaries | `models/Gear.rbxm` | **not measurable offline** (meshes are referenced by id only) | **exists** |
| Nir's shields: OakBuckler, StoneWard, StormAegis | `models/Gear.rbxm` | same | **exists** |
| Worn sets: Gnarlhorn / Cindermaw / Rimeclaw / Warden helmet + chest + cape (12 pieces) | none in `models/` | — | **missing as files.** `GearConfig.WornLooks` names `CindermawHelm/Plate/Cape`, but `Gear.rbxm` has none of them; the game falls back to plain parts. They may exist only in Nir's place. **Ask Nir** before ARI builds anything: this is his line of art |
| Armor Leafguard / Hornplate / WardenPlate | none | — | plain-part look; no model planned in config |
| Skins (5 auras) | particles | — | **exists** (VFX, no mesh) |

Gear and level progress carrying across sessions is a code item; it needs no new art.

### Rooms and set dressing

| Asset | Status |
|---|---|
| Rooms 5-8 (stage 2) floors and blocks | **exists:** procedural greybox (`ArenaConfig`) with Cobblestone/Slate colours (`RoomLookConfig`, BOB placeholder) |
| Rooms 9-12 (stage 3, "sinking citadel") | **exists as greybox**, Basalt floors. **Set dressing missing:** broken pillars, a lava-rock chunk, a chain or brazier. Optional, low risk: 3-4 props at ≤ 2k each on one shared palette texture, one upload batch |
| Trees in rooms (`ExtraTrees`) | **exists:** DeadTree (`Orel_Props`) |
| Lava vents, fire lines, lava walls (stage 3 hazards) | code + VFX (parts, Neon, particles). **No model needed** |
| Nir's props: GnarlhornTrophy | exists, hub only |

### Stage 3 rewards (concept)

| Asset | Status |
|---|---|
| "Crown or aura for finishing stage 3" (look only) | **missing, and not in code yet** (no config entry). One crown mesh, ≤ 2k, could reuse the worn-helmet mount. Needs DANA/Orel to confirm first |
| Forge tier levels 6-8 | code; no art needed |

### Not measurable offline (Nir's models)

Nir's `.rbxm` files hold mesh ids, not meshes:
- Creatures: 6 skinned zone monsters.
- Keepers: 3.
- Pets: 4.
- Gear: 12.
- Props: 1.

Their triangle counts need either Studio, with the lock, reading `MeshPart` render data, or Nir's source FBX. None of them are on the stage 2-3 wave list, so they are not on the critical path.

### Open-world creatures from Nir's merge (added 2.12.2026, main @1755ae7)

QUINN's server start now warns: `ServerStorage.Models.Creatures.Gnarlhorn is missing: the placeholder look is used instead`. The warning comes from `ModelSwap.template`, through `ModelInventory.note`.

| | Gnarlhorn, "the Forest Tyrant" |
|---|---|
| **What it is** | The open-world mini-boss (`WildEliteConfig.Boss`, run by `WildEliteService`). It wakes at a random lair every few minutes, and it is the story's boss step, a Book entry and the "Defeat the Gnarlhorn" feat. **It is not on the stage 2-3 wave path.** |
| **Model the code wants** | `ServerStorage.Models.Creatures.Gnarlhorn` (`Visual.Template`), scaled to fit 14 × 11 × 8 studs. It is a rigged model with two clips, Walk and Roar. Attack and death are posed in code. |
| **Look today without it** | The W10 boss **greybox body**: `Type = "W10"` for the hit box and phases, dressed in the "Gnarlhorn skin" parts (`WildEliteConfig`, about line 43). It does **not** borrow the W10 brute mesh. |
| **Does a model exist?** | **Yes, Nir has one, and it is already in git.** `models/Creatures.rbxm` on main holds `Gnarlhorn`: a Model with 1 skinned MeshPart, an `InitialPoses` folder and an AnimationController, 113 instances. The same file also holds Rimeclaw, Cindermaw, ThornhideCharger, Bogspitter, MossbackBrute, Thornfang, BogToad, RotCrawler and RotSprout. |
| **Why it is "missing"** | `models/*.rbxm` reach a place only through Nir's CI (`merge-place --models models`) into **his** test place. `rojo serve` into Orel's dev place does not mount `models/`, so Orel's place has none of Nir's creatures. **This is not an art gap.** |
| **Second catch: the clips** | `GnarlhornWalk` 126029122216831 and `GnarlhornRoar` 115293784600710 were uploaded by Nir's account, RonRonNoa29. The config itself says "they play only in places owned by that account". In Orel's place the Gnarlhorn would stand without walk or roar, even with the model present. The mesh ids are also Nir's uploads, so whether they load in Orel's place has not been tested. |
| **Triangles** | Not measurable offline: the file holds mesh ids only. |

What fixes it, cheapest first (nothing here is ARI uploading):
1. **Bring Nir's `Creatures.rbxm` models into Orel's dev place.** The models are already in git, so this is an import of a repo file, not a new asset. Possible routes:
   - a `merge-place` run (needs Lune);
   - a Studio "Insert from File" of `models/Creatures.rbxm` into `ServerStorage.Models.Creatures`, keeping Orel's W models.
   This is MAX's or Orel's call: it changes Orel's place, and the meshes are assets on Nir's account.
2. **The clips in Orel's place:** either Orel's account re-uploads the two KeyframeSequences (2 uploads, Orel's yes, `AssetIds` changes), or the game is published from Nir's account. In Studio only, the `BossClips` KeyframeSequences play without any upload.
3. Only if Nir has no usable model: ARI builds one in Blender, rigged to the existing clip skeleton. That is days of work plus uploads. Not recommended while Nir's model exists.

## W16 / W18 / W25: placeholders QUINN saw in use (added 2.12.2026, integrate @345dacf)

**What they wear today:**

| Slot | Role | Borrowed model (`ModelSwapConfig.CreatureVisualOf`) | Code dressing (`CreatureDressingConfig`) | Why it still reads as a placeholder |
|---|---|---|---|---|
| W16 warden | buffer, shields every creature near it | W8 (720 tris) | a floating gold halo | the W8 core with a halo on top: the right job, but obviously a W8 |
| W18 champion | elite, stage 2 (guard, leap, charge from half health) | W9 (6.8k; 3.4k after the low-poly import) | a spiked crown and a red cape | a W9 wearing parts. It is the elite players fight alone, so the sameness shows most |
| W25 brood mother | elite, stage 3 (big, slow, hatches W26 broodlings) | W9, the same as W18 | egg sacs on the back | the second W9 elite; also shares the body with W18 and W9 |

**Nir's models: none fit.**
- His 10 open-world creatures (Rimeclaw, Cindermaw, Gnarlhorn, ThornhideCharger, Bogspitter, MossbackBrute, Thornfang, BogToad, RotCrawler, RotSprout) each already have their own identity in the world and the Book (`BookConfig`).
- Reusing one for a wave slot would show players the same creature with a different job. That's worse than a cousin with dressing.
- None was made for a buffer, a guarded champion or a spawner.

**Plan, cheapest first:**

| Step | What | Cost | Who | Fixes |
|---|---|---|---|---|
| 0 | Code dressing | free | BOB (done) | already live. Keeps the role readable, not the identity |
| 1 | **Recolour texture** on the same mesh: a hue and value shift of the cousin's 1024 texture (W18: iron and blood red; W25: pale, sickly green) | 1 image upload per slot, no credits | ARI (Blender / OpenCV, local) | W18 and W25 stop looking like W9 at a glance; the dressing stays on top |
| 2 | **Kitbash mesh** in Blender on the low-poly cousin (3.4k base, ≤ 4k result): W18 gets armour plates and horns fused into the body; W25 gets a swollen abdomen with egg growths; W16 gets shield rings around the W8 core (≤ 1k) | 1 mesh upload per slot (+ the step-1 texture), no credits | ARI | a real silhouette of their own; the matching dressing pieces can then be switched off (`Enabled = false`) |
| 3 | A new model (Tripo through Orel's account, or NOVA) | Tripo credits or NOVA time; the upload | NOVA / ARI clean-up | unique creatures. Only if Orel wants it after seeing step 2 |

**Recommended order:**
1. **W18** step 1 then step 2. It is the stage 2 elite and is seen alone.
2. **W25**, the same steps. Stage 3.
3. **W16** step 2 only. The halo already gives the warden its identity, and the W8 body is tiny.

**Cost:** steps 1-2 for all three = 3 images + 3 meshes to upload, no credits, about one ARI session.

## Questions for Nir (art), for MAX's list

1. **Gnarlhorn and the other creatures in `models/Creatures.rbxm`:** are their meshes public, or at least loadable in a place Orel owns? May we import the file into Orel's dev place?
2. **Gnarlhorn clips:** can the walk and roar KeyframeSequences, or their source FBX, go into the repo, so that Orel's account can upload them for Orel's place?
3. **Legend worn sets** (Cindermaw, Gnarlhorn, Rimeclaw and Warden helmets, chests and capes, 12 pieces): do the models exist in his place? Can they be exported to `models/Gear.rbxm`?
4. **Triangle counts** of his creatures, especially Thornfang (4 meshes, 232 instances) and BogToad (4 meshes). They are wanted for the phone budget; his source FBX files would let ARI measure them.

## Plan (ARI, no uploads)

1. **Decimate W2, W3, W4, W5, W6, W7 and W9 to ~3.4k** with the tools-lab toolchain: Decimate, OpenCV silhouette score against the 6.8k original, and an FBX with the embedded texture. Work goes in `C:\Orel claude\tools-lab`, with results and scores in `art/progression/`.
   - Pass bar: silhouette IoU ≥ 0.97 from 8 angles, same texture, same pivot and scale.
   - Effect: it fixes 11 slots and also lightens stage 1.
   - **Import:** 7 mesh uploads, Orel's yes per asset; the existing textures are reused.
2. Optional, by Orel's choice:
   - unique twins W27/W28, then W19
   - stage 3 props
   - the stage 3 crown
3. To Nir, through MAX/Orel: are the 12 worn-set models (Cindermaw/Gnarlhorn/Rimeclaw/Warden) in his place, and can they be exported to `models/Gear.rbxm`?

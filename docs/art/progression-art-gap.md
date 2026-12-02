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

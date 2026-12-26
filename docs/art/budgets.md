# Budgets per asset type (set before production)

**Status:** LO-STAGE0 item 10 (Orel's order 2026-12-25), DANA, branch only. English (internal).
**Rule:** an asset or effect states its budget row before it is built, and the take's manifest reports its peak against that row. Over budget = FAIL on "Integration and mobile" (`docs/production/nova/policies/07_Quality_Gates.md` L11 @ `7c729e86`) until it is cut or Orel signs an exception.
**Sources:** main `7c729e86`. **CONFIG** = enforced by code today. **DOC** = a written rule that code doesn't enforce. **PROPOSAL** = new, DANA, for Orel/MAX. **HELD** = not verified.

## 1. VFX (all library effects together)
| Item | Phone | PC | Label | Source |
|---|---|---|---|---|
| Particles in flight | **220** | 700 | CONFIG (over it, new effects drop their Tier 2+ layers) | `src/shared/Config/VFXLibraryConfig.luau` L43 |
| Effects alive at once | 4 | 10 | CONFIG (a new one evicts the oldest of lower priority) | same file L40 |
| Moving parts per effect | 24 | 48 | CONFIG | L42 |
| PointLights alive (VFX) | 2 | 2 | CONFIG | L41 |
| Invert flashes | 2 per second | 2 per second | CONFIG | L47 |
| Screen layers (grade, invert, shake) | within 70 studs of the camera | same | CONFIG | L46 |
| Tier on a phone / low quality | Tier 1, counts x0.5 | - | CONFIG | L28-31 |
| Emitters with live particles, per effect | **6** (working limit) | 12 | PROPOSAL. **Reported, not a config cap:** there is no emitter cap in code | - |
| GUI sheets (SurfaceGui / BillboardGui images) | see section 1a, counted by cost, not by object type | - | PROPOSAL | - |
| Additive overdraw at the peak | **2.0 screens** | 3.0 screens | PROPOSAL (method in section 5; QUINN calibrates it on B08 first) | - |

- **Correction (MAX 12-26):** `MaxActive = { Phone = 4, PC = 10 }` (`VFXLibraryConfig.luau` L40 @ `7c729e86`) counts **effects alive at once**, not emitters. "4 active emitters" as a cap is wrong anywhere it appears. It appears in `/mnt/project-files/MANIFEST_take2.md` "Budget" ("Active emitters ... cap 4 FAIL"), not in these docs. The config caps are only: 220 particles in flight (L43), 24 parts per effect (L42), 2 lights (L41), 4 effects at once (L40).
- **The binding number is LIVE particles in flight**, measured, bursts included, against 220 on a phone. Emitters that have live particles get reported against the 6-per-effect working limit above (proposal).
- **Phone tier:** phones on Automatic run at quality 3 (`TankFXConfig.luau` L438, used by `VFXLibraryConfig.luau` L27), which is Tier 1 at Scale 0.5 (`VFXLibraryConfig.luau` L29). A look counts as phone-proven only after it is checked at Tier 1.

### 1a. GUI sheets: counted by what costs on a phone (PROPOSAL, revised 12-26)
The first version (6 SurfaceGuis / 4 BillboardGuis / 12 ImageLabels per effect) counted object types. It is **withdrawn**. The Dragon's Maw fix shows why: so the maw, lip and splash turn correctly every frame, they moved from particles to **14 BillboardGuis with 14 images, about 8 visible at once, each rotation written every frame**. That is "over the proposal" by the old count, and it is reported to Orel that way. Phone limits, per effect:

| What costs | Phone limit (proposal) | How it is counted |
|---|---|---|
| **Objects whose properties are written every frame** (rotation, size, transparency, position) | **4** | one per GUI or Frame that a script updates each frame. Images inside one rotated parent count as 1 |
| **Visible sheets at once** (images on screen in the same frame) | **12** | counted on the live-run peak frame (`take-checklist.md` H8) |
| **Overdraw from large stacked sheets** | inside the effect's overdraw budget (section 1, 2.0 screens on a phone) | each visible sheet's on-screen area x its overlap, added to the particle overdraw (section 5) |

**Grouping changes the count.** 12 splash sheets that share one anchor and one angle can be held as images inside a single BillboardGui, with one Frame rotated per frame. That is **1** per-frame write instead of 12, the same 12 visible sheets, and the same overdraw. Sheets that need their own angle or anchor can't be grouped, and each counts as its own per-frame write. Dragon's Maw today by this count: up to 14 per-frame writes (over 4), about 8 visible sheets (inside 12), overdraw not measured.

**Unverified (not from Roblox docs or our repo):** that per-frame property writes cost more on a phone than a static GUI does; that a BillboardGui sheet costs about the same to draw as a particle of the same size; and how large semi-transparent images rank as a cost. Only the counts above are facts about the proof (MAX relay 12-26 23:38Z). QUINN measures the frame time on a phone before any limit becomes binding.
- These limits cover the **library** only. "The class kits keep their own" (`VFXLibraryConfig.luau` L38): a class kit effect has to state its own row and count against the same 220 until the kits share one manager. **HELD:** no shared kit plus library counter on main.
- **Number conflict:** the Dark Fire study report used "the 60-particle mobile budget" (`/mnt/project-files/dark-fire-study/REPORT.md` section 6). The config says 220. **Winner: 220 (config, and Orel's order says 220).** The 60 is retired.

## 2. Lights
| Item | Budget | Label | Source |
|---|---|---|---|
| Hero rim SpotLights | 2 on the LOCAL hero, 1 at low quality, 0 on other players | CONFIG | `src/shared/Config/HeroRimConfig.luau` L2-5, L18 |
| VFX PointLights | 2 at once | CONFIG | `VFXLibraryConfig.luau` L41 |
| Whole screen, phone | at most **4** dynamic lights (2 rim + 2 VFX) plus the world's fixed lamps | PROPOSAL | - |
| Light brightness in an effect | 0.4 or below, unless the art review signs off on more | PROPOSAL (Black Heart take 2 ran at 0.4: `MANIFEST_take2.md`) | - |

## 3. Textures
No texture size is set in code (BOB, Item 10). The DOC rows are written rules in art-direction; the rest are proposals.

| Asset | Budget | Label | Source |
|---|---|---|---|
| Hero body | one 1024 set (Color, Roughness, Metalness; Normal where it shows; EmissiveMask) | DOC | `docs/art/art-direction.md` section 5 |
| Armour set | 512, or a shared 1024 atlas | DOC | same |
| Weapon | 512 atlas | DOC | `art-direction.md` section 11 |
| Characters | **no 2048** | DOC | `art-direction.md` section 5 |
| Monsters | one 1024 set per base mesh | DOC (branch) | `docs/concept/arena-monsters-brief.md` (this branch, not on main) |
| VFX flipbook sheet | 1024 max per sheet; reuse the library sheet before adding one | PROPOSAL | - |

## 4. Mesh triangles
No triangle budget is set in code (BOB, Item 10). The DOC rows are written rules, not enforced. `src/shared/Config/ArmorSetConfig.luau` L529 notes a benchmark set at 2,988 tris (verified on main 7c729e86), which is inside the 3,000 armour-set row.

| Asset | Budget | Label | Source | Today |
|---|---|---|---|---|
| Hero body | 8,000 | DOC | `art-direction.md` section 11 | Tank 11,400 (same section) |
| Armour set (T3, cumulative) | 3,000, at most 700 per piece | DOC | same | **Warrior AAA set 39,112** (`docs/art/warrior-aaa/correction-pass-evidence.md` L27) |
| Weapons | 1,500 total | DOC | same | AAA greatsword 3,911 (same file L29). **Stormrend source 5,478** (ARI 12-25, file named "SOURCE-EXPORT-UNVERIFIED": unverified export) |
| Whole hero | 12,500 | DOC | same | 49,861 (same file L109) = the "07 - Game v4" collection in warrior_v6.blend, 18 meshes (ARI 12-25). It is **not** the shipped V6 hero. **V6 body + Stormforged6 armour: NOT MEASURED** (the V6 collections in that file are empty) |
| MeshParts per hero | 25 | DOC | same | - |
| Monster: swarm / broodling | about 2,000 | DOC (branch) | `arena-monsters-brief.md` | - |
| Monster: regular | under 4,000 | DOC (branch) | same | - |
| Monster: boss | under 8,000 | DOC (branch) | same | - |

The 49,861 Game v4 collection is 4x the whole-hero budget, but it is not what ships. The shipped V6 hero (body + Stormforged6 + Stormrend) is **NOT MEASURED** and stays an open item, not a pass. Stage 0 item 1 graduates V6, so V6's real count decides whether the budget moves (Orel's call, with a phone measurement) or the Warrior is cut.

## 4b. Sound
| Item | Budget | Label | Source |
|---|---|---|---|
| Combat sounds at once | 12 per client | CONFIG | `src/shared/Config/SoundConfig.luau` L78 (verified on main 7c729e86) |

## 5. Overdraw audit for additive particles (method)
Additive particles (LightEmission > 0) stack light, so many large, overlapping ones cost a lot on phones even under 220.
1. **At the peak frame** (the B08-metric peak of the take), list every live ParticleEmitter with LightEmission > 0. Studio Play, Studio command bar, with a read-only script that writes nothing.
2. For each one: live particles ≈ Rate x Lifetime (or the burst count), times the tier Scale. On screen size: project the particle Size at its distance from the camera onto the 934x556 view.
3. **Overdraw = the sum of (live particles x on-screen area) divided by the screen area.** 1.0 = one full screen of additive pixels.
4. Write the overdraw next to the frame's coverage in the manifest. Budget: section 1 (PROPOSAL 2.0 screens on a phone).
5. Cross-check on a real phone: the frame time at the peak against the same take with FX off. A phone that wasn't tested is written NOT TESTED (`07_Quality_Gates.md` L2).
6. Fixes, in order: shorter Lifetime on the biggest emitters, smaller Size, a lower Rate on tier 1, fewer overlapping layers. Last: switch a layer from additive to alpha (LightEmission 0).

## 6. Highlights and other notes
- **Highlights at once: resolved (BOB, `/mnt/project-files/stage0/BOB_STAGE0_REPORT.md` "Item 10").** The official Roblox limit is **255** Highlights per client, and any past that are silently ignored. A disabled Highlight still takes a slot (https://create.roblox.com/docs/effects/highlighting). `src/shared/Config/PolishConfig.luau` L89 `HighlightCap = 31, -- Roblox limit` is **our own cap**, and the "Roblox limit" comment is stale. The value stays 31 (BOB didn't change it). Cost: the first Highlight on screen costs up to 1 ms of GPU time on mobile, more Highlights add little, and large screen coverage costs more. **HELD:** BOB's inference that creature rims already pay that first cost in fights is not measured on a phone (QUINN).
- Real-phone frame time for any row: NOT TESTED.

**Sources (preflight):** repo @ `7c729e86`: `VFXLibraryConfig.luau` L27-31, L38-47; `HeroRimConfig.luau` L2-5, L18; `PolishConfig.luau` L89; `SoundConfig.luau` L78; `ArmorSetConfig.luau` L529; `TankFXConfig.luau` L438; `07_Quality_Gates.md` L2, L11; `docs/art/art-direction.md` sections 5 and 11; `docs/art/warrior-aaa/correction-pass-evidence.md` L27-29, L109. Project files: `/mnt/project-files/stage0/BOB_STAGE0_REPORT.md` (Item 10), the Dragon's Maw GUI counts (MAX relay 12-26 23:38Z, not seen by DANA), `MANIFEST_take2.md`, `dark-fire-study/REPORT.md` section 6. The six skills: not opened, PC-only. Vault: unavailable.

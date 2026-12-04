# Asset register

One register for every visual asset we bring in or make (VFX and characters). Owner of this file: the VFX library thread (one writer). The character thread sends its rows to be added.

Status: `in repo` (source committed), `uploaded` (LegendsOn group id exists), `in game` (used by a merged system), `candidate` (not bought / not taken yet).

## VFX

| Asset | Category | Source | Licence | Price | Original location | Modifications | Status |
|---|---|---|---|---|---|---|---|
| T_EnergyBurst_4x4 | Energy | made by us, `tools/vfx-library/make_energy_textures.py` | ours | 0 | `vfx-library/SharedTextures/` | v2: alpha kept off the cell edges (seam fix) | uploaded v1 107030584808628; v2 re-upload pending |
| T_ToonSmoke_4x4 | Shared | made by us (same script) | ours | 0 | `vfx-library/SharedTextures/` | none | uploaded 139681146865872 |
| T_ImpactLines | Shared | made by us (same script) | ours | 0 | `vfx-library/SharedTextures/` | none | uploaded 84251055797697 |
| T_ToonRing | Shared | made by us (same script) | ours | 0 | `vfx-library/SharedTextures/` | none | uploaded 119687238440152 |
| Warrior textures (Spark, Shard, Glow, Ring, StarBurst, Smoke, SlashGradient, CrackDecal, FB_ImpactFlash, FB_SlashSmear, FB_ParryX, FB_GuardRipple) | Shared | made by ARI (procedural) | ours | 0 | `assets/vfx/warrior/textures` | library reuses them through `VFXLibraryConfig` | uploaded, in game |
| LightningFork 4x4, HexShell | Energy | ARI (bac512e) | ours | 0 | Warrior textures | none | uploaded, in game |
| Tank textures (glow, runecircle, runes 4x4, smoke 4x4) | Shared | made by us, `art/vfx/tank-c/textures/make_textures.py` | ours | 0 | `art/vfx/tank-c/textures` | none | uploaded, in game |
| Meshes v2 (ShockRing, GroundCrack, ImpactCrescent, SlashCrescent, ParryStarRing) | Shared | ARI, Blender | ours | 0 | `assets/vfx/warrior/meshes` | none | uploaded, in game |
| Class flipbook sheets (WN, WB, TN, TN_floor, MG, MG10, assassin) | Combat | recorded from our own approved samples (`tools/class-fx-render`) | ours | 0 | `assets/fx/` | none | uploaded, in game |
| Tank Mantaflow flipbooks | Fire / smoke | ARI, Blender Mantaflow | ours | 0 | `art/tank-flipbooks` @ 53d6dde | none | in repo |
| Attack sounds (Warrior, Tank, picked attacks) | Audio | ElevenLabs SFX v2 via Creative Claw | ours, in-game use, no resale as a pack | credits (logged in AUDIO_SOURCES.md) | `art/audio/*` | peak-normalized | uploaded, in game |
| Cartoon Coffee "Cartoon VFX Essentials" | Combat / Energy / Fire | itch.io (Cartoon Coffee) | commercial use in games, no redistribution of files | $59.99 (about 220 ILS) | - | repack to 1024 4x4 | **candidate: needs Orel's yes** |
| Cartoon Coffee "Ultimate Cartoon VFX MEGA PACK" | 6 categories | itch.io | same | $98 on sale (about 360 ILS) | - | same | candidate, alternative to Essentials |
| Kenney Particle Pack | Shared | kenney.nl | CC0 | 0 | - | tint, repack | candidate (free) |
| Unity Labs Houdini flipbooks | Fire / smoke | Unity | CC0 | 0 | - | repack | candidate (free) |

## Characters

Rows from the character thread (art direction: docs/art/art-direction.md, PR 256).

| Asset | Category | Source | Licence | Price | Original location | Modifications | Status |
|---|---|---|---|---|---|---|---|
| Warrior body (SwordFighterRig) | Body | Tripo AI d58966a8, rigged by ARI | Tripo output, ours | 0 | assets/char/warrior/ | 7,759 tris, R15 bones; Benchmark A: re-UV, repaint, SurfaceAppearance | In game; benchmark in progress |
| Tank body (TankRig) | Body | Tripo AI 10f15662 | Tripo, ours | 0 | assets/char/tank/ | 11,423 tris, SurfaceAppearance BodyLook | In game |
| Archer body (ArcherRig) | Body | Tripo AI e706cfbd | Tripo, ours | 0 | assets/char/archer/ | 7,759 tris | In game |
| Mage body (MageRig) | Body | Tripo AI | Tripo, ours | 0 | assets/char/mage/ | robe weight blend | In game |
| Assassin body (AssassinRig) | Body | Tripo AI | Tripo, ours | 0 | assets/char/assassin/ | | In game |
| Stormguard set v1 | Armour | Own, procedural Blender (ARI) | Own | 0 | assets/models/ArmorSets/Stormguard.rbxmx | 18 parts, 2,732 tris, palette | In game; v2 planned (Benchmark A) |
| Claude set (Tank) | Armour | Own | Own | 0 | ServerStorage.Models.ArmorSets.Claude | 3,982 tris | In game; rebake approved |
| Wildwatch, Nightfang, Starmantle, Crown | Armour | Own | Own | 0 | assets/char/*/armor_*, assets/char/crown | procedural, palette | Built; no .rbxmx in repo |
| Tank rods + chain | Weapon | Own | Own | 0 | assets/models/Tank/Rod.rbxmx | 2x292 + 960 tris | In game |
| Wyvern bow (picked C) | Weapon | Own | Own | 0 | assets/models/Archer/Bow.rbxmx | | In game |

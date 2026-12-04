# EnergyImpact (Benchmark B)

Anime energy impact / explosion. Data: `src/shared/VFXLibrary/Energy/EnergyImpact.luau`. Bound to the Warrior's Skyfall landing (Benchmark A hero: Warrior in Stormguard with Stormrend), palette Storm, through `VFXLibraryConfig.Bindings`.

## Before / after

- **Before (`EnergyImpact_Raw`):** the raw asset FB_ImpactFlash (our 4x4 placeholder flash sheet), one particle, no tint.
- **After (`EnergyImpact`):** 23 layers on one 1.4 s clock. Scale and brightness target: Orel's 12-04 reference (a frame-filling icy-cyan lightning burst with white-hot cores and a snow/dust spray).

| t (s) | Layer | System | Tier |
|---|---|---|---|
| 0 | grade pulse + 1 invert frame (near only) | 5 post | 1 |
| 0 | PointLight pulse, rim colour | 5 light | 2 on phones |
| 0 | sound (Warrior hit_finisher) | sound | 1 |
| 0 | camera shake (respects the shake setting) | camera | 1 |
| 0 | white-hot glow, then a spinning hard star (core flash) | 2 billboard particle | 1 |
| 0 | anime impact lines | 2 billboard particle | 2 |
| 0 | main burst: black core collapsing inside a neon rim shell, white heart | 4 meshes (Ball volumes) | 1 |
| 0 | EnergyBurst 4x4 sheet (toon spike burst) | 1+2 particle flipbook | 1 |
| 0 | 6 jagged lightning bolts crackling along the floor (2 climb), cyan with a white core, re-jagged every 45 ms | 3 beams | 1 (3 bolts on phones) |
| 0 | lightning fork sheets | 1+2 particle flipbook | 2 |
| 0 | 10 3D spike spindles shoot out and snap back (black inner core on tier 2+) | 4 meshes | 1 |
| 0 | air shockwave ring facing the camera | 4 plate + ToonRing | 1 |
| 0.02 / 0.06 | floor shockwave (ShockRing mesh), then its black wake | 4 mesh + tween | 1 / 2 |
| 0 | 26 velocity-stretched sparks, white -> rim | 1 particles | 1 |
| 0 | 10 black shards falling | 1 particles | 2 |
| 0.02 | 8 energy motes on arcs pulling trails | 3 trails | 2 |
| 0.02 | dust / snow wall in the floor's own colour blown outward | 1 particle flipbook | 1 |
| 0.03 | fine dust / snow specks | 1 particles | 2 |
| 0.03 | 8 floor chunks (floor colour), ballistic, land, sink | 4 parts | 1 |
| 0.06 | toon smoke | 1 particle flipbook | 2 |
| 0.02 | floor crack (GroundCrack mesh) glows, cools, fades | 4 mesh | 1 |

## Assets

| Asset | Reused / new | Source | Licence |
|---|---|---|---|
| Glow, StarBurst, Spark, Shard, ImpactFlash | reused | Warrior textures (ours, `assets/vfx/warrior/textures`) | ours |
| ShockRing, GroundCrack meshes | reused | ARI v2 Blender set | ours |
| hit_finisher sound | reused | ElevenLabs via Creative Claw (art/audio) | ours, in-game use |
| T_EnergyBurst_4x4, T_ToonSmoke_4x4, T_ImpactLines, T_ToonRing | **new** | `tools/vfx-library/make_energy_textures.py` | ours (procedural) |

The 4 new textures need the group upload (`vfx-library/SharedTextures/upload-list.json`). Until then each falls back to the old texture (ImpactFlash, Tank smoke, StarBurst, Ring), so the effect already plays.

## Performance (budget, to confirm with the QA log line)

- PC tier 3: about 45 moving parts at peak (shell 3, spikes 20, streaks 8, debris 8, rings 3, crack 1), 84 beams (6 bolts x 7 x 2), about 100 particles, 1 light, 1-2 screen effects. Everything gone after 1.4 s.
- Phone tier 1: about 15 parts (no spike cores, no streaks, 4 debris), 42 beams (3 bolts), about 30 particles, no light, no shards / dark smoke / specks / impact lines / fork sheets / second ring.
- Cost: 0 ILS.

## QA status

- [x] textures uploaded to LegendsOn, ids in `VFXLibraryConfig.Textures` (EnergyBurst v2 with the seam fix)
- [ ] QUINN, in-game Studio Play on the Warrior in Stormguard: `compare:EnergyImpact_Raw,EnergyImpact`, `EnergyImpact` alone, Skyfall on a dummy, tier 3 and `VfxLibTier = 1`; full uncropped video with sound; the `[VfxLibTest]` log lines
- [ ] Orel accepts the benchmark (then the standard is set and batch 1 starts)

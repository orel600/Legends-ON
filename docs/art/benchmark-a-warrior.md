# Benchmark A: the Warrior (one character to target quality)

Status: plan + first cloud prototype, 2026-12-04 (character thread). Orel's process: audit, ONE sample character to target quality, ONE high-quality VFX attached to that same character, and only after Orel is happy, replicate across the game. Benchmark B (the VFX thread's "EnergyImpact") is bound to this Warrior's Skyfall landing.

## 1. Why the Warrior

- It is the quality bar (WN1-WN6 approved) and the class most players start with.
- It shows the most audit problems at once (C1 two styles, C2 stacked armour, C4 four hue families, C5/C6 texture and face), so the fix recipe covers every other class.
- Everything around it is final: picked weapon (C), WB B, WN layers B, Stormguard set, clips in bone space, feet grounding.

## 2. Original quality assessment

| Area | Today | Score /5 |
| --- | --- | --- |
| Silhouette | broad, heroic, readable; lumpy at T3 from doubled armour | 3 |
| Proportions | good (about 7 heads, broad shoulders) | 4 |
| Face / hair | soft, low-contrast eyes, hair lump | 2 |
| Clothing / armour | two styles: painted body + flat primitive shells, flat slab cape | 1 |
| Materials | colour map only, armour Plastic | 1 |
| Colour identity | teal + storm blue + red/cyan FX + purple weapon | 2 |
| In-game presentation | no rim light, sinks into bright town grass | 2 |
| Deformation | fine in idle/run; cape and pauldron clip in spin/lunge | 3 |

## 3. Target (art-direction.md applied)

- Orel's target picture (12-04): dark armour, glowing seams in the class colour, rich materials, max 3 colours.
- Palette: black gunmetal shell, navy-black cloth, cyan #4DE8FF glow seams (emissive mask), small red #B0122A accent (gems, cape lining), white only in the weapon edge and VFX core.
- Shape: squares on a triangle. One big right pauldron is the silhouette anchor; the left shoulder stays light.
- Stormguard v2 replaces the baked body armour instead of stacking on it.
- SurfaceAppearance on body and set (skin 0.65 rough, cloth 0.85, armour metal 0.7 / 0.4, trim metal 1 / 0.3).
- Face: clear eyes, dark brows, hair with one highlight band.
- Presentation: cyan rim light on the local Warrior (TankLook pattern), blob shadow, arena grade.

## 4. Work, owners and what is reused

| # | Step | Owner | Reuses | Replaces |
| --- | --- | --- | --- | --- |
| 1 | Re-unwrap the Warrior body (clean islands, face about 20 %), bake today's colours onto it | Claude (cloud bpy) then ARI checks | mesh, weights, bones, rest pose, all clips | the UV layout and the 1024 colour map |
| 2 | Repaint: retint teal cloth to storm navy, paint the areas under the set to match it, sharpen eyes/brows, hair band | Claude (cloud) then ARI | Tripo painting | colours in the masked areas |
| 3 | Roughness + metalness maps from material masks of the new map | Claude (cloud) | | Plastic look |
| 4 | Stormguard v2 geometry: fewer, bevelled, hand-shaped pieces that cover the baked armour (pauldron R big, pauldron L small, chest, bracers, belt + tassets, boots, two-panel cape with lining) and cyan Neon seams; same mounts JSON format and bone-per-piece rule | ARI (Blender on Orel's PC), cloud prototype first | `ArmorSetConfig`, `ArmorMount`, `ArmorCapFollow`, tiers, poke check | the v1 shells and palette texture |
| 5 | Set texture 1024 (painted bevels, wear, trims) + SurfaceAppearance | ARI | | palette PNG |
| 6 | Upload meshes and maps to LegendsOn, update `assets/models/ArmorSets/Stormguard.rbxmx` and the rig template; model files in the repo | PC operator, ARI | group upload path | |
| 7 | Hero rim light per class (generalise TankLookConfig.Rims; Warrior first) | BOB | TankLook module | |
| 8 | Full in-game video: before / after, same moves (idle, run, WB chain, Skyfall with Benchmark B), town and arena, phone quality 1-3 | QUINN | | |

Steps 1-3 can run in the cloud now with Blender's Python module, on this branch, without touching production assets. Steps 4-8 go through the coordinator to ARI, the PC operator, BOB and QUINN.

## 5. Budget (must hold)

| Item | Today | Target |
| --- | --- | --- |
| Body tris | 7,759 | 7,759 (unchanged mesh) |
| Stormguard T3 tris | 2,732 / 18 parts | <= 3,000 / <= 14 parts |
| Textures | 1 x 1024 body, 1 tiny palette | body 1024 set (colour, roughness, metalness) + set 1024 set |
| Lights | 0 | 2 rim SpotLights, local hero only, 1 at low quality |
| Cost | | 0 ILS: Blender, existing assets and our own tools only. No purchase or credits planned. |

## 6. Done when

- Orel sees the before/after in-game video and says the Warrior is at the target quality.
- The recipe (sections 3-4) is written as a checklist for the other 4 classes.
- No change to rigs, bone names, clip ids, hit boxes or picks.

## 7. Log

- 2026-12-05: body pass prototype done in the cloud (re-UV, recolour, emissive seams, PBR maps): art/char/warrior/benchmark_a/ (renders + README), files in assets/char/warrior/benchmark_a/. Next: ARI rig re-run, uploads, BOB SurfaceAppearance, QUINN video.
- 2026-12-04: audit and art direction written; benchmark hero agreed with the VFX thread (EnergyImpact on Skyfall landing, palette from `WarriorFXConfig.Colors`).

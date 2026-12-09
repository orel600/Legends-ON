# Warrior "Stormforged" set: Phase 1 of the Warrior AAA overhaul (12-10)

Built with the blender-3d-modeler skill. The lead and worker waves ran in one Blender session.

- **Waves:** 1 blockout, 2 refit to the blueprint widths, then 3 to 5 for the upper-arm plates and the back and shoulder plates. Waves 3 to 5 were added after the first in-game check showed gaps.
- **Game-ready steps:** G1 lows, G2 decimate, G3 UV atlases, G4 bake, then export.
- **Source:** the .blend, the bridge call scripts (lead_*.py, arms_*.py and the other workers') and the build log stay outside the repo, under `creative-work/warrior-aaa/3d/` on Orel's PC (skill guardrail).

## What ships

| Item | Files | Notes |
|---|---|---|
| Armour, 14 rigid pieces | `assets/char/warrior/armor_stormforged/WAR_*.fbx` | One piece per bone. The pauldrons follow the arm (CAP_SCALE). |
| Body | `WAR_Body_rig.fbx` | The benchA body with the faces under the armour removed. UVs are unchanged, so the WarriorBenchA maps still fit. |
| Greatsword | `WAR_Sword.fbx` | 4.56 studs long, the same as the old Stormrend. The pivot is the grip centre and the mesh centre sits 1.595 above it. |
| Textures | `textures/WAR_{A,B,C}_{ColorMap,emit,metal,rough}.png` | 1024 px each. Atlas A: torso and pauldrons. Atlas B: limbs. Atlas C: sword. |
| Mounts | `WAR_Stormforged_mounts.json` | Size, Position, bone and follow per piece, in Roblox rig space. |
| Upload ids | `asset_ids.json` | All uploaded to LegendsOn 1009357979. Earlier rounds are in `checks/asset_ids_v1.json` and `checks/asset_ids_v2.json`. |
| Surfaces | `assets/models/Surfaces/Stormforged{A,B,C}.rbxmx` | One SurfaceAppearance per atlas: colour, metalness, roughness, emissive. |

The look is faceted and flat-shaded, with no normal map. AO is multiplied into the ColorMap.

## Wiring (Warrior only)

- `ArmorSetConfig.Sets.Stormforged` is a Build set, with each piece's `Surface` naming its atlas template. This needed a new optional `Surface` field. ArmorMount falls back to the shared template, so the other sets behave exactly as before.
- `ArmorSetConfig.BenchmarkWorn.Warrior` is now "Stormforged".
- `ModelSwapConfig.BenchmarkRigs.Warrior` is now SwordFighterRigStormforged (asset in `asset_ids.json`).
- `HeroSurfaceConfig.Warrior.Rig` follows that change.
- `StormrendConfig.Forged`: StormrendBuilder welds the Greatsword mesh to the Handle and hides the built parts. The lights, emitters, attachments and trail stay where they are.
- **Scope:** the new look shows under the benchmark look, which is on by default in the group test place. Outside it the Warrior keeps "Stormguard" on the old rig. The sword applies everywhere.

## Rollback

| Change | Undo |
|---|---|
| Armour set | `BenchmarkWorn.Warrior = "StormguardV2"` |
| Body | `BenchmarkRigs.Warrior = { Name = "SwordFighterRigBenchA", Asset = 89193685781668 }`, and HeroSurfaceConfig `Rig = "SwordFighterRigBenchA"` |
| Sword | `StormrendConfig.Forged.Enabled = false` |

None of the old assets were overwritten. Every id is new.

## Checks

- `tools/visual/texcheck.py`: 12 of 12 PASS (`checks/texcheck.txt`, `texcheck.json`).
- `tools/visual/blender_check.py`: 15 PASS and 2 WARN (`checks/blender_check.txt`). UpperTorso has 4,764 tris and LowerTorso 4,438, both over the 4,000 soft limit. The UpperTorso count includes the back and front shoulder plates.
- Craft gate (`qa --craft hard`): PASS on every wave, worst soft ratio 27.9 % against a 30 % limit.
- **In-game, Studio Play, branch build:**
  - The real Warrior on the Stormforged body wears all 14 pieces with their atlas surfaces, holding the Greatsword.
  - Combo 1 plays and the armour follows the bones.
  - PC holds 60 fps (5 % low 55).
  - Shots are in `checks/ingame_*_v2.jpg`.
  - The v1 shots show the back gaps that waves 4 and 5 closed.
- **Known:**
  - The old red WarriorRestLight on the sword tints the armour at rest. That is a Phase 3 VFX item.
  - A small strip of bare neck shows at the back, above the gorget.
  - Not yet tested on a real phone (Phase 8).

## Performance

| Look | Body | Armour | Sword | Total |
|---|---|---|---|---|
| StormguardV2 | ~5,500 tris | 2,956 tris | part-built | — |
| Stormforged | 5,086 tris | 21,786 tris | 2,178 tris | about 29,000 tris |

- Stormforged draw cost: 16 MeshParts and 3 texture sets of 4 maps each, at 1024 px.
- **Phase 8:** measure it on a phone. If needed, decimate the torso further or drop the maps to 512 px.

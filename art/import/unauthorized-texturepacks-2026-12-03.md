# The 16 "not authorized" ids are SurfaceAppearance texture packs (ARI, 3.12.2026)

QUINN's 2.12 report (`tests/studio/asset-permissions/unauthorized-2026-12-02.md`) listed these 16 ids as "unmapped, probably audio". They are not audio. Each one is the `TexturePackContent` of a SurfaceAppearance in `models/Gear.rbxm` or `models/Pets.rbxm`.

**How I mapped them:** `rojo build` of a throwaway project mounting the four model files to `.rbxlx`, then an XML scan. Read-only, nothing in the repo changed.

| Asset id | Model | Slot |
|---|---|---|
| 121798896723770 | Pets.Mossling | Mesh_Node.Mesh.SurfaceAppearance.TexturePackContent |
| 127335175852230 | Pets.Cinderkit | 〃 |
| 133895126011974 | Pets.Rimepup | 〃 |
| 135985194924233 | Pets.Gnarlet | 〃 |
| 121996180224286 | Gear.L_Titan_Legendary | 〃 |
| 133394274000120 | Gear.L_Frost_Legendary | 〃 |
| 96612690166858 | Gear.L_Fang_Legendary | 〃 |
| 122304760901968 | Gear.Dawnbreaker | 〃 |
| 132082837905149 | Gear.EmberEdge | 〃 |
| 70884952127857 | Gear.Stormcaller | 〃 |
| 71544869709761 | Gear.Frostbite | 〃 |
| 71856779595094 | Gear.CindermawJaw | 〃 |
| 73589235944429 | Gear.StoneWard | 〃 |
| 81479467055543 | Gear.StormAegis | 〃 |
| 86335058838738 | Gear.OakBuckler | 〃 |
| 93059665944535 | Gear.Bloodfang | 〃 |

## Why re-uploading isn't the easy fix

- **Not plain images.** A texture pack bundles the colour, normal, roughness and metalness maps. It is a separate asset type, so it can't be swapped for one image id.
- **No source files.** We have none on this PC: I searched for the gear names and found nothing. We also can't download the packs, which fail with the same "not authorized" error.

## The fix

The owner (Nir, per QUINN's report) grants Use on these 16 packs to the LegendsOn group or to universe 10776313596 in the Creator Dashboard. The ids in the models stay the same.

The alternative needs Nir to send the source maps (or the original FBX with its textures). Each model would then be re-imported to the group and `Gear.rbxm` and `Pets.rbxm` re-exported.

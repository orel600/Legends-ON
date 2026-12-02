# Unauthorized asset IDs in Orel's dev place (2.12.2026)

QUINN. Boot of main @00fc759 as published to Orel's dev place (placeId 108001518232213, universe 10776313596;
Updated 2026-12-02T18:23:45Z), with Nir's 30 models in ServerStorage.Models (sorted by ARI).
Source: every "User is not authorized to access Asset" / "doesn't have access permission" line in the server log
of a Studio test session. Each ID is mapped by scanning ServerStorage, Workspace and ReplicatedStorage for a
MeshPart (MeshId / TextureID), SurfaceAppearance (Color/Normal/Roughness/Metalness map), Decal/Texture,
SpecialMesh or Sound that uses it.

**36 distinct IDs: 20 mapped to a model slot, 16 unmapped (probably audio).** Owner per MAX: Nir. Fix: Nir grants
universe 10776313596 use of these assets (Creator Hub), or they are re-uploaded under Orel's account.

## Mapped (20)

| Asset ID | Log lines | Model | Slot |
|---|---|---|---|
| 102739776001466 | 4 | ServerStorage.Models.Gear.StormAegis.Mesh_Node.Mesh | MeshPart |
| 103801284722402 | 3 | ServerStorage.Models.Gear.Dawnbreaker.Mesh_Node.Mesh | MeshPart |
| 117065869807653 | 4 | ServerStorage.Models.Gear.EmberEdge.Mesh_Node.Mesh | MeshPart |
| 134969064484790 | 4 | ServerStorage.Models.Gear.CindermawJaw.Mesh_Node.Mesh | MeshPart |
| 136963935456471 | 4 | ServerStorage.Models.Gear.Stormcaller.Mesh_Node.Mesh | MeshPart |
| 138309550399135 | 4 | ServerStorage.Models.Gear.StoneWard.Mesh_Node.Mesh | MeshPart |
| 72584464197836 | 4 | ServerStorage.Models.Gear.Frostbite.Mesh_Node.Mesh | MeshPart |
| 86117105690995 | 3 | ServerStorage.Models.Gear.OakBuckler.Mesh_Node.Mesh | MeshPart |
| 90434143571264 | 4 | ServerStorage.Models.Gear.Bloodfang.Mesh_Node.Mesh | MeshPart |
| 137947727664421 | 2 | ServerStorage.Models.Keepers.Hilda.char1 | MeshPart |
| 79724151212572 | 4 | ServerStorage.Models.Keepers.Hilda.char1 | MeshPart |
| 134329688176900 | 2 | ServerStorage.Models.Keepers.Orrin.char1 | MeshPart |
| 84740940158336 | 3 | ServerStorage.Models.Keepers.Orrin.char1 | MeshPart |
| 91949547803275 | 3 | ServerStorage.Models.Keepers.Ida.char1 | MeshPart |
| 99616554699998 | 2 | ServerStorage.Models.Keepers.Ida.char1 | MeshPart |
| 116800433356458 | 2 | ServerStorage.Models.Props.GnarlhornTrophy | MeshPart |
| 72087968717872 | 3 | ServerStorage.Models.Props.GnarlhornTrophy.SurfaceAppearance | SurfaceAppearance (RoughnessMap) |
| 86709520800512 | 2 | ServerStorage.Models.Props.GnarlhornTrophy.SurfaceAppearance | SurfaceAppearance (NormalMap) |
| 91729626246607 | 3 | ServerStorage.Models.Props.GnarlhornTrophy.SurfaceAppearance | SurfaceAppearance (MetalnessMap) |
| 94295855129218 | 2 | ServerStorage.Models.Props.GnarlhornTrophy.SurfaceAppearance | SurfaceAppearance (likely ColorMap) |

(The table lists 20 rows. The Keepers each have 2 IDs on their char1 MeshPart, presumably mesh + texture. Gear rows are one ID per mesh; the gear's TextureIDs may be among the unmapped IDs below if they live in a slot the scan did not read.)

In the world these appear as Workspace.Town.People."Alchemist Orrin".KeeperVisual, Workspace.Town.People."Barkeep Hilda".KeeperVisual and
Workspace.Town.MarketDressing.Trophies.GnarlhornTrophy. ServerStorage.Models.Creatures.Gnarlhorn itself (mesh 128766262102729, texture 84416657368695) is NOT in the failing list.

## Unmapped (16), probably audio (the known unshared audio set)

121798896723770, 121996180224286, 122304760901968, 127335175852230, 132082837905149, 133394274000120,
133895126011974, 135985194924233, 70884952127857, 71544869709761, 71856779595094, 73589235944429,
81479467055543, 86335058838738, 93059665944535, 96612690166858

(16 listed: the scan reported 36 distinct IDs with 20 mapped rows above; the remainder are listed here. A visual capture of the affected models was not taken: the screen capture hung on the title screen.)

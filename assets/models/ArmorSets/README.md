# Armour set models

Stormguard.rbxmx (PC operator, 2026-12-04): the Warrior's Stormguard set as a Model of 18 MeshParts, one per
piece in assets/char/warrior/armor_stormguard/Set_Stormguard_mounts.json (Bracer_L, Pauldron_R, ChestGlow, ...).
Meant to sit at ServerStorage.Models.ArmorSets.Stormguard.<piece>.

- Meshes: the LegendsOn group copies uploaded 2026-12-03 from the same FBX (unchanged since), ids from
  art/import/group-asset-ids.json (branch art/group-model-ids). Each fetches in Studio and its MeshSize matched the manifest.
- Texture: Set_Stormguard_palette.png as the LegendsOn image id 120662686962216.
- Placement: each part at its manifest rig-space centre with identity rotation (the template rest pose ArmorMount
  reads); Anchored, no collide/touch/query, Massless. Glow pieces stay Plastic here; Neon is applied at runtime.
- Not mounted in default.project.json: a Rojo $path under ServerStorage.Models replaces Studio-only models there
  (art/models/EXPORT_PLAN.md), so wiring this file in is the code owner's call.

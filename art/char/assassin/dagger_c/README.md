# Assassin Dagger C "Reaper hook" (game mesh)

Built 1:1 from the picks sample (`dagger.js`, `buildDagger` variant C): same outlines, depths, grip, pommel spike,
finger ring, guard, hooked blade, crimson edge glow, inner spike, 4 back teeth and glow line.
Rebuild: `blender -b --factory-startup -P build_dagger_c.py -- <out_dir>`.

- `export/Dagger_C_R.fbx` (right hand) and `export/Dagger_C_L.fbx` (mirrored, left hand): 756 tris each, one mesh, one material.
- Frame (studs): grip at the origin, blade along +Y (tip y ~1.98, pommel spike y ~-0.81), cutting edge toward +X, 0.17 thick.
- `export/Dagger_C_palette.png`: 24x8 palette, cells core #2a2531-black / trim steel / glow crimson #ff1a2e.
  Every face samples one cell centre, so no colour bleed.
- `export/Dagger_C_emissive_mask.png`: white on the glow cell only (edge glow and glow line).
- `renders/check_front.png`, `renders/check_back.png`: Workbench with backface culling ON, both faces of both daggers solid.

Upload (PC operator, Creator = LegendsOn group): the mesh(es) plus the palette as ColorMap and the mask as EmissiveMaskContent
(SurfaceAppearance, like the Wyvern bow), then record the ids in `art/import/assassin-dagger-c-ids.json`.

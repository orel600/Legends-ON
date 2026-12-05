# ClaudeV2, 8-cell layout with thin Legendary gold lines (ARI 12-05, prepared for upload)

QUINN's AFTER take: the v1 gold (separate trim meshes + a gold gunmetal cell) made thick bright bands. DANA/MAX:
no gold meshes, thin #B8862E edge lines only on the forearm rims, the chest-plate edge and the helmet band, under 3 %
of the front, nothing on boots / knees / shoulders.

The uploaded 7-cell layout has no cell that only those thin faces use, so a palette swap alone can't draw lines
(a swap of the gunmetal cell lights every trim band). This folder is the same 20 pieces (same objects, pivots,
sizes) with an 8th palette cell 'gold' on long narrow outward-facing trim faces of the forearms and chest, and on
the helmet rim: gunmetal in Set_ClaudeV2_palette.png, #B8862E in Set_ClaudeV2_palette_gold.png. Measured on a
flat-lit front render: gold 0.49 % of the hero (`art/char/tank/armor_claude_v2/renders/legendary_thin_gold_front.png`).

Every piece's UVs changed (the cell width), so this is a FULL re-upload: the 12 FBX here (18 pieces + Helmet +
Cloak) and the 64x8 maps (palette, palette_gold, Mask_Seams, Mask_Full, emissive_mask, metalness, metalness_gold,
roughness). New: metalness / roughness strips (shell 0.7 / 0.4, gold 1.0 / 0.35 in metalness_gold). Built with
`GOLD_CELL=1` (claude_v2.py, grade_maps.py, helmet_cloak.py). Mounts: positions and sizes as before, MeshIds to be
refilled after the upload (fill_mounts.py). Checks: art/char/tank/armor_claude_v2/checks/*_gold_set.*

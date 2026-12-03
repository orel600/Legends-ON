# Claude tank armour: 4k rebake (ARI, 2.12.2026; approved by MAX for Orel; local only, not uploaded)

**Why:** the armour style note (`docs/art/armor-sets-style-note.md`) puts the Tank at about 25k tris: an 11.4k body plus a 13.9k set. The new sets cap at 3k, so this rebake brings the Claude set down to about 4k with the same look.

**Result:** 13,894 → **3,982 tris**. Same 10 FBX names, same object names, same pivots (origins at the joints) and the same palette UVs, so ArmorSetConfig, the cap follow and the mounts are unchanged.

| Piece | D5 | 4k |
|---|---|---|
| Chest | 4,320 | 1,029 |
| Back | about 1,160 | 310 |
| Shoulder L / R | 1,088 each | 294 each |
| everything else | | 126-173 each |

The full per-piece table is in `Set_Claude_mounts.json`.

## Method (`claude_rebake.py`, headless through tools-lab)

1. **Weld.** The D3 export split vertices at every normal and UV seam: the Chest was 12,222 vertices for 4.3k tris. As a triangle soup, a collapse destroys its thin panels and trims, which was the first try's failure.
   - Merging by distance (0.0005) restores connectivity. The Chest drops to 2,232 vertices.
   - The UVs (palette cells) are per corner, so they survive the merge.
2. **Collapse-decimate each piece.** Every piece keeps at least 60 tris, and the rest of the 4k target is shared in proportion to size.
3. **Shading.** Smooth shading, with sharp edges over 48°. The D5 baked weighted normals don't survive a decimation.
4. **Export.** The same FBX settings as `export_armor.py` (REV D3).

## Checks (same cameras before and after)

- **Silhouette IoU at 8 yaws:** minimum **0.982**, mean 0.986.
- **Textured front / 3/4 / back:** mean absolute pixel difference 3.6 / 3.2 / 3.7 (0-255).
- **Side-by-side:** `claude_compare.jpg`. The top row is D5, the bottom row the 4k rebake.
- **Re-import:** the Chest and Shoulder FBX re-import with the same object names and origins, and the bounding boxes are within 0.02 studs.
- **Visible loss:** a few faceted patches on the forearm and shoulder shells, and a thinner thigh stripe. The panels, glow trims and banding all stay.

## Kept

The D5 files are kept as `Set_Claude_<Region>_D5.fbx` and `Set_Claude_mounts_D5.json` (nothing deleted).

The live game still uses the D5 set already imported (`models/Orel_ArmorSets.rbxm`). The 4k set needs a re-import into Orel's place (Orel's yes, done by MAX), and then a QUINN look.

# Warrior Benchmark A: body pass (cloud prototype, 2026-12-05)

The body half of Benchmark A (docs/art/benchmark-a-warrior.md), made in a cloud thread with Blender's Python module (bpy 5.0.1, headless). Nothing in production was changed: the files are new, next to the originals.

Target: Orel's 12-04 reference (`/mnt/project-files/visual-overhaul/refs/orel_targets_warrior_skyfall.jpeg`, item 1): dark armour, glowing seams in the class colour, rich materials, at most 3 colours. Warrior colours come from `WarriorFXConfig.Colors`: black, cyan Edge #4DE8FF, red Body #B0122A.

## Output (assets/char/warrior/benchmark_a/)

| File | What |
| --- | --- |
| `char_warrior_static_benchA.fbx` | The ORIGINAL static body (same 3,882 verts in the same order, max position diff 1e-5, same export settings as `process_tripo_char.py`, paths cleaned), with the clean UVs as its only UV map and `warrior_color_v2.png` embedded. Input for `art/char/rig_run.py` (bones and weights are rebuilt the same way, so clips stay compatible). |
| `warrior_color_v2.png` | ColorMap 1024: navy-black cloth, black gunmetal plates, steel trims with a cyan core line, red gems, face sharpened. |
| `warrior_roughness.png`, `warrior_metalness.png` | RoughnessMap / MetalnessMap 1024 (skin 0.62/0, cloth 0.85/0, plates 0.35/0.8, trim steel 0.3/0.9, glow lines 0.5/0, gems 0.25/0.2). |
| `warrior_emissive_mask.png` | `SurfaceAppearance.EmissiveMaskContent` (live for published games since 2026-02-12). Glow colour comes from the ColorMap (cyan). Start with `EmissiveStrength` about 2-4, `EmissiveTint` white; tune in Studio. About 3 % of the used texture glows. |
| `warrior_color_clean.png` | The old colours baked onto the new UVs with no repaint (for comparison / a fallback). |

## What was done

1. `reuv2.py`: faces grouped by body part (from the rig's bone weights) x 6 projection axes, smoothed, small fragments merged, planar projection, head/face x2.2 texel density, packed. About 160 islands instead of hundreds of slivers; the face went from scattered fragments to one island about 180 px wide. Old colours baked across (Cycles EMIT bake).
2. `export_uvregions.py` + `paint.py`: material classes from colour + body region + shape (skin and bronze trims share a hue, so trims are found as thin bands, skin as broad areas, hands/head always skin), then the recolour, the glow lines (ridge of each trim band) and the roughness/metal/emissive maps.
3. `render_ba.py`: Blender before/after renders (`renders/`). These are artist previews only; acceptance is the in-game video.
4. `export_static.py` + `verify_static.py`: the deliverable FBX and its check against the original.

Run (cloud): `uv venv -p 3.11 venv && uv pip install -p venv bpy scipy pillow`, then each script with `venv/bin/python -I <script> <args>` (args at the top of each script).

## Known limits (for ARI)

- Eyes: the Tripo face has shadow slits, not painted eyes. Sharpening helps a little; real eyes (white, iris, pupil, at least 6 px each) need a hand paint pass on the new face island.
- A few glow lines on the left pauldron are speckled and some grazing faces show projection stretch (neck side, hair ends). A short hand clean-up in Blender texture paint fixes both.
- The body's own pauldron/bracers stay. Stormguard v2 must cover or replace them (art-direction.md section 8), with the same palette: black shells, cyan seam lines, red accent.

## Next (in-game)

1. ARI: run `rig_run.py` with this static, export `char_warrior_rig.fbx` (benchmark copy), check clips and feet in Studio.
2. PC operator: upload the mesh and the 4 maps to LegendsOn.
3. BOB: SwordFighterRig body gets a SurfaceAppearance (ColorMap, RoughnessMap, MetalnessMap, EmissiveMaskContent, EmissiveStrength, EmissiveTint) behind a config flag, plus the Warrior cyan rim light.
4. QUINN: full in-game before/after video (idle, run, WB chain, Skyfall with the VFX benchmark), town and arena, quality 1-3 and Automatic.

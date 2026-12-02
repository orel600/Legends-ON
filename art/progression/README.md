# Creature decimation for stages 2-3 (ARI, 2.12.2026)

This is step 2 of `docs/art/progression-art-gap.md`.

What was done:
- Seven stage 1 creature meshes were cut from 6,790 to about 3,400 triangles. They are also worn by 11 stage 2-3 slots.
- The tool was the tools-lab toolchain (`docs/blender-codegen-toolchain.md`): headless djeada MCP, Blender Decimate (collapse, flat faces) and OpenCV scoring.
- Inputs were **copies** of `assets/creatures/*.fbx` in `C:\Orel claude\tools-lab\ref\creatures\`. The originals are unchanged.

**Nothing was uploaded or imported.** Each mesh is an upload, which is Orel's call per asset.

## Results

Each line was checked as follows:
- **Silhouette IoU:** at 8 yaw angles against the original, with the camera fitted to each creature. The pass bar is a minimum of 0.97.
- **Texture difference:** the mean pixel difference (0-255) of the textured front and 3/4 renders.
- **Texture embedding:** the same texture is embedded (1024²; W2 uses a palette), and the bounding size is unchanged.

| Mesh | Worn by | Tris after | IoU min / mean | Tex diff front / 3/4 | Verdict |
|---|---|---|---|---|---|
| W2 serpent | W2, W12, W21 | 3,400 | 0.9969 / 0.9974 | 0.58 / 0.75 | PASS |
| W3 charger | W3, W13 | 3,399 | 0.9970 / 0.9973 | 0.35 / 0.48 | PASS |
| W4 siren | W4, W14 | 3,398 | 0.9461 / 0.9530 | 2.30 / 1.86 | **below bar**: thin feather tips |
| W4 siren at 4,200 | | 4,200 | 0.9616 / 0.9667 | 1.83 / 1.43 | below bar |
| W4 siren at 5,000 | | 5,000 | 0.9714 / 0.9760 | 1.22 / 0.97 | PASS |
| W5 quill | W5, W22 | 3,399 | 0.9926 / 0.9934 | 0.24 / 0.39 | PASS |
| W6 armored | W6, W15, W24 | 3,398 | 0.9974 / 0.9977 | 0.22 / 0.29 | PASS |
| W7 root | W7, W17, W28 | 3,399 | 0.9880 / 0.9895 | 2.09 / 1.71 | PASS |
| W9 jaw | W9, W18, W25 | 3,398 | 0.9961 / 0.9975 | 0.20 / 0.20 | PASS |

## The W4 choice

- At 3.4k, the siren still reads the same in the textured renders (`compare/w4_compare.jpg`). The loss is in the feather tips, which are thin, so the outline score drops.
- 5k passes the bar. But wave 14 has up to 8 storm flyers with 4 players, so it then reaches about 75k on screen instead of about 62k.
- ARI recommends 3.4k for wave load, or 5k if Orel wants the bar kept strictly.

## Files

- `creature_decimate.py`: the Blender-side script, run in tools-lab via `mcp_call.py blender_python_exec`. It takes `lab`, `fbx`, `tag` and `target` as args.
- `creature_score.py`: the scorer, run with the tools-lab venv.
- `creature_scores.csv`: the scores above.
- `compare/<tag>_compare.jpg`, 512². The top row is the original and the bottom row is the decimated mesh; the left column is the front view and the right column is the 3/4 view.
- The full-size sheets and the decimated FBX files (about 1.5 MB each, with the texture embedded) stay in `C:\Orel claude\tools-lab\out\creatures\`, outside git. They will be copied to `assets/creatures/` only with MAX's OK for large binaries.

## Import note (for later, Orel's yes)

- Import one mesh first, per `roblox-importer-units-facing`. Then replace the `MeshContent` of `ServerStorage.Models.Creatures.<W>` and keep the existing texture id: the texture is unchanged.
- Re-run `art/models/dump_model.luau` and the route B export afterwards, so that `models/Orel_Creatures.rbxm` follows.

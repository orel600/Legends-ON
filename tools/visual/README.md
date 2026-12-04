# Visual production tools (character + VFX pipeline)

Set up and verified on Orel's PC on 2026-12-05 by the PC operator. These are small, generic helpers. They
do **not** replace ARI's per-kit Blender scripts (`art/char/**`, `art/vfx/**`, `assets_src/warrior/tools`)
or the per-job packers (`tools/wn-render`). Use them for new assets and quick checks.

## Where things live (the existing layout, no duplicate folders)

| Pipeline step | Folder | Owner |
|---|---|---|
| Character sources (.blend, build scripts, rigs, clips) | `art/char/<class>/...` | ARI |
| VFX sources (generators, renders, previews) | `art/vfx/<kit>/`, `assets_src/<kit>/` | ARI |
| Exports for Studio (FBX/GLB, final PNGs, flipbooks) | `assets/char/...`, `assets/vfx/<kit>/`, `assets/fx/` | ARI |
| Roblox model files that recreate Studio instances | `assets/models/<Folder>/<Name>.rbxmx` | ARI |
| Uploaded ids (one json per batch) | `art/import/*.json`, `art/char/sample_moves/anim-ids.json` | ARI / PC operator |
| Shared generic tools | `tools/visual/` (this folder) | QUINN |
| QA results (character, VFX, mobile) | `tests/studio/<topic>/` | QUINN |
| Uncommitted deliveries | `art-inbox/` (git-ignored) | NOVA |

## Tools

All run with the system Python 3.12 (Pillow and numpy are installed there), or with Blender 5.3 in the background.

| Tool | What it does |
|---|---|
| `sheet.py <frames> <out.png> [--grid N] [--size S] [--trim]` | PNG sequence to a square flipbook sheet, row-major (ParticleEmitter Grid2x2/4x4/8x8 order), max 1024 px. Prints the FlipbookLayout to use. |
| `texcheck.py <files/dirs> [--json r.json]` | PASS/WARN/FAIL per texture: 1024 px cap, power of two, real alpha, file size, and for `_NxN` sheets any cell whose alpha touches its edge (seams). Exit code 1 on FAIL. |
| `texcheck.py --resize <in> <out> [--max 1024]` | Downscale copy. It never overwrites the input. |
| `inventory.py [root] [--json out] [--names]` | Counts and sizes of meshes, textures, rigs and audio under `art/`, `assets/`, `assets_src/`, plus a snake_case naming report. Read-only. |
| `blender_check.py -- smoke <dir>` | Blender smoke test: makes a mesh with UVs, a generated texture and a material, and exports FBX with the `art/WORKFLOW.md` settings. |
| `blender_check.py -- check <files>` | Imports FBX/GLB and reports per mesh: triangles (warn over 4000), size, UV maps, materials, unapplied scale, `.001` names. |
| `preview.project.json` | `rojo build tools/visual/preview.project.json -o visual_preview.rbxl`: a bare preview place (baseplate, 5-stud scale reference, Future lighting). |
| `preview_build.luau` | Builds a `VisualPreview` folder with pads for a mesh + texture, a flipbook ParticleEmitter, a Beam, a Trail and a character. It goes into Workspace in the preview place, and into ServerStorage (inert) in the game place. It prints counts for the mobile check. |

Blender: `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup -P tools/visual/blender_check.py -- smoke <dir>`

## Getting an asset into Roblox (the conventions already in use)

1. Export: FBX (Forward -Z, Up Y, FBX Units Scale, Face smoothing). Textures are separate PNGs, at most 1024 px.
2. Check: run `blender_check.py -- check` and `texcheck.py`.
3. Upload to the LegendsOn group (1009357979) with Open Cloud: `tools-lab/scripts/legendson_upload.py`
   (fbx to Model, rbxmx KeyframeSequence to Animation, mp3/ogg to Audio). For PNGs, upload as assetType **Image**:
   the returned id is the texture id, so Studio isn't needed. Record the ids in a json on the asset's branch.
4. Mesh ids: in Studio (Edit), `InsertService:LoadAsset(modelId)` and read `MeshPart.MeshId`. Then apply them with
   `MeshPart:ApplyMesh` or write them into the kit's `assets/models/**.rbxmx` (sizes and centres come from the FBX
   bounding box: Roblox (x, y, z) = Blender (-x, z, y)).
5. Wire the ids into the kit's config module (`src/shared/Config/*FXConfig.luau`, `AnimationConfig.AssetIds`,
   `*FlipbookConfig`). BOB owns `src/`.
6. Preview with `preview_build.luau`, check on the Device emulator (phone), then QUINN runs the in-game check (CLAUDE.md rule 14).

Assets owned by one account don't load in another account's place: upload to the group.

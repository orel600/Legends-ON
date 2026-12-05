# Production guide: characters and VFX (short)

Tools are in `tools/visual/` (see README.md). Python = `C:\Users\orel6\AppData\Local\Programs\Python\Python312\python.exe`.
Blender = `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`.

## Make a custom character
1. Model in Blender at about 5 studs tall (1 unit = 1 stud in our FBX). Keep the 17-bone R15 armature
   (`assets/char/warrior/char_warrior_rig.fbx` is the reference rig). Shared parts go in `art/char/_shared/<hair|clothing|accessories>/`.
2. Body up to about 10k triangles (a phone limit), one UV map, textures at most 1024 px, material names `M_<Name>`.
3. Export the FBX (Forward -Z, Up Y, FBX Units Scale) to `assets/char/<class>/`.
4. Check: `blender -b --factory-startup -P tools/visual/blender_check.py -- check <file.fbx>` (it checks R15 bones, height and tris).

## Make a VFX asset
1. Sources in `art/vfx/_library/<fire|explosions|energy|magic|combat|portals|auras|environment|ui>/` (or a kit folder).
2. Render a frame sequence (16, 36 or 64 PNGs with transparent edges), then:
   `python tools/visual/sheet.py <frames_dir> <name>_4x4.png --trim` (it prints the FlipbookLayout).
3. Check by eye: `python tools/visual/sheet_preview.py <name>_4x4.png preview.gif`.
4. Package: `python tools/visual/pack_vfx.py <src_dir> <out_dir> --name <Effect> --blender "<blender.exe>"`
   (it checks every texture and mesh and writes upload-list.json).

## Export and import to Roblox
1. Upload to the LegendsOn group: `python "C:\Orel claude\tools-lab\scripts\legendson_upload.py" out.json <files>`
   (FBX becomes Model, KFS .rbxmx becomes Animation). For PNGs, use the Image route (`PNG_TYPE=Image` with upload_img.py).
2. Mesh ids: Studio Edit, `InsertService:LoadAsset(<modelId>)`, read `MeshPart.MeshId`.
3. Put the ids into the kit config (BOB) or the `assets/models/**.rbxmx` file (ARI). Never into Studio only.

## Preview and test on phone
1. `rojo build tools/visual/preview.project.json -o visual_preview.rbxl`, open it, and run `tools/visual/preview_build.luau`
   in the command bar with the ids filled in. It builds pads for mesh, flipbook, beam, trail and character, and prints emitter counts.
2. Studio: Test > Device > a phone (for example iPhone), and Graphics quality 1-3 to see the low tier.
3. Phone budget per effect (docs/tech/ai-weapon-vfx-workflow.md): 2-3 emitters, low Rate, short Lifetime, at most 1 light.
4. Then QUINN checks it in the real game, on the real hero (CLAUDE.md rule 14).

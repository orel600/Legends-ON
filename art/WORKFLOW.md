# Art workflow: Blender to Roblox

Owner: ARI. Status: draft v1 (14.11.2026). There is no art direction yet, so nothing here is final art.
Items marked **OPEN (Orel)** are for Orel (and Nir) to decide. Items marked **VERIFY** get checked during the first test import.

## 1. Folder layout

```
art/                      Blender sources (tracked, ARI's area)
  WORKFLOW.md             this file
  _reference/             scale references (char_scale_ref.blend: a 5-stud box), not game assets
  style/                  style references and palette swatches (after Orel approves the style note)
  <category>/<asset>/     one folder per asset
    <asset>.blend         working source; packed textures OFF
    textures/             source textures (.png), 1024 px max
    renders/              viewport renders used for review
assets/                   exports ready for Studio (tracked, ARI's area)
  <category>/<asset>.fbx  (or .glb, see section 4)
  <category>/<asset>_<map>.png   final textures for SurfaceAppearance
art-inbox/                NOVA deliveries, untracked (.gitignore), never committed
```

Categories: `env` (terrain pieces, buildings), `prop`, `char` (characters, rigs), `fx` (meshes for effects), `ui` (3D icons only).
`assets/test_cube.glb` is the setup test file and stays where it is.

**OPEN (MAX/Orel):** .blend files and textures are large binaries. Commit them normally, use Git LFS, or keep .blend files local and commit only the exports? Nothing large gets committed until this is decided.

## 2. Naming

- Files and folders: `snake_case`, with the category first: `prop_crate_a.blend`, `prop_crate_a.fbx`.
- Variants get a letter suffix (`_a`, `_b`). Levels of detail get `_lod0`, `_lod1` if we ever need them.
- Blender object names in PascalCase, because they become the Roblox instance names: `CrateA`, `CrateA_Lid`.
- Texture maps: `<asset>_color.png`, `_normal.png`, `_roughness.png`, `_metalness.png` (these match SurfaceAppearance's ColorMap, NormalMap, RoughnessMap and MetalnessMap).
- Materials: `M_<Name>`. No leftover `Material.001`, `Cube.003` or similar names at export time.

## 3. Units and scale

- Roblox: 1 stud is about 0.28 m. A default R15 character is about 5 studs (about 1.4 m) tall for physics, though it looks taller.
- Blender: Metric scene, Unit Scale 1.0. Model at a size that looks right next to a 5-stud reference character. Keep `art/_reference/char_scale_ref.blend` (a 5-stud box), to be made with the first task.
- Conversion: studs = metres / 0.28. A 1 m crate becomes about 3.6 studs.
- **VERIFY:** the Roblox 3D Importer has a scale-unit option. The plan is to export in metres and import with the unit set to metres, then compare the size against the reference box. If they don't match, fix it here, not per asset.

## 4. Export settings

Roblox's 3D Importer accepts .fbx, .obj and .gltf/.glb.
- **Default: FBX.** It's the most widely used route for rigs and animations.
- **glTF/.glb:** fine for static props. Plain export only: **no Draco and no meshopt compression**, because Roblox rejects them.
- **OBJ:** only for simple static meshes. It has no rigs and only weak material support.

Before export (every asset):
1. Apply all transforms (Ctrl+A > All Transforms): scale 1, rotation 0.
2. Put the origin (pivot) at the base centre of the object, and put the object at the world origin.
3. Apply modifiers (or tick "Apply Modifiers" in the exporter). Triangulate if shading looks wrong after import.
4. Check normals (no flipped faces) and merge duplicate vertices.
5. One UV map. Textures are external .png files, not packed.

FBX exporter (Blender 5.x):
- Selected Objects only. Object types: Mesh (plus Armature for rigs).
- Scale 1.0, Apply Scalings: "FBX Units Scale". Forward: -Z, Up: Y. Apply Unit on, Apply Transform on.
- Geometry: Smoothing "Face", Apply Modifiers on.
- Armature: Add Leaf Bones **off**, Primary Bone Axis Y.
- Animation: Bake Animation on, only when the file holds a rig.
- Path mode: Copy, Embed Textures off (textures ship as separate .png files in `assets/`).

glTF exporter: Format .glb, Selected Objects, +Y Up on, Apply Modifiers on, Compression **off**.

## 5. Budgets (multiplayer, mobile-friendly)

| Kind | Triangles per mesh | Textures |
|---|---|---|
| Small prop | 300 to 1,500 | 256 to 512 px, or a shared atlas |
| Large prop / building piece | 1,500 to 5,000 | 512 to 1024 px |
| Hero asset (one per scene) | up to 10,000 | 1024 px |
| Character (whole rig) | up to 10,000 total | 1024 px |
| Hard Roblox limit | 20,000 per MeshPart | Roblox scales images above 1024 px down to 1024 |

- Fewer unique meshes and materials beats fewer triangles. Reuse meshes, and share textures through atlases.
- Collision: Box or Hull for props; PreciseConvexDecomposition only when gameplay needs it (it's BOB's call in code).
- **DECIDED (Orel/Nir):** the visual style is set in [docs/concept/art-style.md](../docs/concept/art-style.md): "stylized low-poly 3D: visible geometric facets, clean colours, clear silhouettes". It decides most of this. A low-poly flat-colour style needs no textures at all, while a realistic or PBR style needs SurfaceAppearance maps.

## 6. Characters, rigs, animations

- R15-compatible rig: 15 parts with standard R15 names, so Roblox animations and avatars work.
- Scale: use the same check as the **VERIFY** step in section 3. Roblox's avatar docs (character and rig import) set the Blender scene to Unit Scale 0.01, so 1 Blender unit = 1 stud, which differs from the metres setup for props. The first character test settles which one we use for rigs; until then the R15 template rig sets the size.
- Export the animation together with its rig (FBX, baked). One action per file, named `char_<name>_<anim>.fbx`.
- **OPEN (Orel):** do players use their own Roblox avatars, or our own characters? This changes the character work a lot.

## 7. NOVA deliveries

1. NOVA sends to MAX, and MAX passes the files to ARI. ARI never takes deliveries directly.
2. They go into `art-inbox/<date>_<name>/`, untracked, private and untrusted. They're never committed raw and never opened outside the project folder.
3. ARI inspects them in Blender: size, triangle count, UVs, textures, scale. For .glb files, `npx @gltf-transform/cli@4.5.1 inspect` and `validate` (both only read the file; exact version pinned). **First use needs Orel's approval** (it downloads a package; Orel: not before the art phase).
4. ARI refines: retopology or decimation to budget, rescale, re-pivot, rename to section 2, rebake textures to 1024 px or less.
5. The cleaned source goes to `art/<category>/<asset>/` and the export to `assets/`, using the same steps as ARI's own work. ARI reports to MAX what changed.
6. A late delivery never blocks ARI's own work.

## 8. Hand-off to BOB

1. ARI commits the export and textures in `assets/<category>/` on an `art/<topic>` branch, together with a viewport render. MAX merges after QUINN.
2. ARI tells BOB through MAX: the file path, the instance names inside it, its size in studs, the pivot, which parts need collision, and any attachment points (as named empty objects, for example `Att_Hand`).
3. **Import into Studio uploads the mesh to Orel's Roblox account.** It happens only after MAX confirms Orel's yes for that asset. After import, the asset id(s) get written down for BOB.
4. BOB keeps the asset ids and placement in code or in a data module (BOB's area, in `src/`). ARI never edits `src/`.
5. QUINN takes a capture in Studio, and ARI compares it with the Blender render.

**OPEN (MAX/BOB):** Rojo doesn't turn .fbx or .glb files into meshes. After import, do we keep the imported Model as an `.rbxm` in the repo (currently gitignored), or only the asset ids in a data module?

## 9. Open questions (summary)

1. **Orel/Nir:** visual style: **DONE**, see [docs/concept/art-style.md](../docs/concept/art-style.md) ("stylized low-poly 3D: visible geometric facets, clean colours, clear silhouettes"). The colour palette is still open.
2. **Orel/Nir:** Roblox avatars or our own characters.
3. **MAX/Orel:** how to store large binaries (.blend files, textures): plain git, Git LFS, or exports only.
4. **MAX/BOB:** after import, keep `.rbxm` files in the repo or only asset ids.
5. **Orel:** first test import (uploads one small test mesh) to verify scale and orientation.

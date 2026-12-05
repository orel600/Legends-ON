"""Blender headless checks (Blender 5.x). Two modes:

1) Smoke test: builds a small test mesh with a UV map and a generated texture, and exports it with the
   art/WORKFLOW.md FBX settings (Forward -Z, Up Y, FBX Units Scale, apply transforms, Face smoothing).
     blender -b --factory-startup -P tools/visual/blender_check.py -- smoke <out_dir>
2) Asset check: imports FBX/GLB files and reports per mesh: triangles, size in studs (1 unit = 1 stud in
   our FBX convention), UV maps, materials, unapplied transforms, and name problems.
     blender -b --factory-startup -P tools/visual/blender_check.py -- check <file.fbx> [...]
Each result is printed as one "RESULT {json}" line.
"""

import json
import os
import sys

import bpy

TRI_WARN = 4000  # props / effect meshes (ari.md: "a few thousand per prop")
TRI_WARN_HERO = 10000  # a skinned hero body (heroes may be approved higher; phones are the limit)


def args() -> list[str]:
    return sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []


def smoke(out_dir: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=(0, 1.0, 0))
    ob = bpy.context.active_object
    ob.name = "VfxTestOrb"
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.smart_project()
    bpy.ops.object.mode_set(mode="OBJECT")
    # generated 256 px gradient texture, saved next to the export
    img = bpy.data.images.new("vfx_test_orb_color", 256, 256, alpha=True)
    px = []
    for y in range(256):
        for x in range(256):
            px += [x / 255, 0.3, y / 255, 1.0]
    img.pixels[:] = px
    tex_path = os.path.join(out_dir, "vfx_test_orb_color.png")
    img.filepath_raw = tex_path
    img.file_format = "PNG"
    img.save()
    mat = bpy.data.materials.new("M_VfxTestOrb")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    ob.data.materials.append(mat)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    fbx = os.path.join(out_dir, "vfx_test_orb.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx,
        use_selection=True,
        object_types={"MESH"},
        apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        bake_space_transform=True,
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        path_mode="STRIP",
    )
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print("RESULT " + json.dumps({"mode": "smoke", "fbx": fbx, "texture": tex_path, "tris": tris,
                                  "fbx_bytes": os.path.getsize(fbx), "blender": bpy.app.version_string}))


R15 = (
    "HumanoidRootPart LowerTorso UpperTorso Head LeftUpperArm LeftLowerArm LeftHand RightUpperArm "
    "RightLowerArm RightHand LeftUpperLeg LeftLowerLeg LeftFoot RightUpperLeg RightLowerLeg RightFoot"
).split()


def rig_report(f: str) -> None:
    """Character export check: the armature's bones against the R15 names Roblox's avatar importer and our
    clips (art/char/**/kfs) expect, height in studs, and skinned meshes."""
    for ob in bpy.context.scene.objects:
        if ob.type != "ARMATURE":
            continue
        bones = [b.name for b in ob.data.bones]
        missing = [n for n in R15 if n not in bones and n != "HumanoidRootPart"]
        meshes = [m for m in bpy.context.scene.objects if m.type == "MESH" and m.find_armature() == ob]
        zs = [(m.matrix_world @ v.co).z for m in meshes for v in m.data.vertices] or [0.0]
        height = round(max(zs) - min(zs), 3)
        notes = []
        if missing:
            notes.append(f"missing R15 bones {missing}")
        if not meshes:
            notes.append("no mesh skinned to this armature")
        if height and not 3.0 <= height <= 9.0:
            notes.append(f"height {height} studs (R15 heroes are about 5)")
        print("RESULT " + json.dumps({"mode": "rig", "file": os.path.basename(f), "armature": ob.name,
                                      "bones": len(bones), "skinned_meshes": len(meshes), "height": height,
                                      "status": "WARN" if notes else "PASS", "notes": notes}))


def check(files: list[str]) -> None:
    for f in files:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if f.lower().endswith((".glb", ".gltf")):
            bpy.ops.import_scene.gltf(filepath=f)
        else:
            bpy.ops.import_scene.fbx(filepath=f)
        rig_report(f)
        for ob in bpy.context.scene.objects:
            if ob.type != "MESH" or ob.name.endswith("_Att"):
                continue  # *_Att: Roblox attachment markers in rig FBX files, not render meshes
            me = ob.data
            tris = sum(len(p.vertices) - 2 for p in me.polygons)
            dims = [round(v, 3) for v in ob.dimensions]
            notes = []
            cap = TRI_WARN_HERO if ob.find_armature() else TRI_WARN
            if tris > cap:
                notes.append(f"{tris} tris over {cap}")
            if len(me.uv_layers) != 1:
                notes.append(f"{len(me.uv_layers)} UV maps (want 1)")
            if any(abs(s - 1) > 1e-4 for s in ob.scale):
                notes.append(f"scale not applied {tuple(round(s, 3) for s in ob.scale)}")
            bad = [m.name for m in me.materials if m and (m.name.startswith("Material") or "." in m.name)]
            if bad:
                notes.append(f"default material names {bad}")
            if "." in ob.name:
                notes.append(f"object name {ob.name!r} has a Blender suffix")
            print("RESULT " + json.dumps({"mode": "check", "file": os.path.basename(f), "object": ob.name,
                                          "tris": tris, "dims": dims, "uv_maps": len(me.uv_layers),
                                          "materials": [m.name for m in me.materials if m],
                                          "status": "WARN" if notes else "PASS", "notes": notes}))


a = args()
if not a or a[0] not in ("smoke", "check"):
    sys.exit("usage: -- smoke <out_dir> | -- check <files...>")
if a[0] == "smoke":
    smoke(a[1])
else:
    check(a[1:])

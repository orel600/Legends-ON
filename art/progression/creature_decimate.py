"""ARI, progression art gap (2.12.2026): reduce one stage 1 creature (a COPY in ref/creatures/) to a target triangle
count with Blender's Decimate (collapse, flat faces), render silhouettes from 8 yaw angles and textured front / 3/4
views BEFORE and AFTER with the same camera, export the reduced FBX with its texture embedded.
args: lab, fbx (copy in ref/creatures), tag, target (triangles)
Outputs: out/creatures/<tag>_{ref,cand}_sil_<deg>.png, <tag>_{ref,cand}_tex_{front,34}.png, <tag>_lowpoly.fbx"""
import bpy

LAB, FBX, TAG, TARGET = args["lab"], args["fbx"], args["tag"], int(args["target"])
exec(open(LAB + "/scripts/common.py", encoding="utf-8").read())
OUT = LAB + "/out/creatures/"
ANGLES = (0, 45, 90, 135, 180, 225, 270, 315)

reset()
bpy.ops.import_scene.fbx(filepath=FBX)
objs = mesh_objects()
lo, hi = world_bbox(objs)
size = hi - lo
piv = bpy.data.objects.new("Pivot", None)
bpy.context.scene.collection.objects.link(piv)
piv.location = ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0)
bpy.context.view_layer.update()
for o in objs:
    if o.parent is None:
        mw = o.matrix_world.copy()
        o.parent = piv
        o.matrix_world = mw
# camera fits the model from any yaw: horizontal diagonal and height
span = max((size.x ** 2 + size.y ** 2) ** 0.5, size.z) * 1.1
cam = {"cx": piv.location.x, "cz": (lo.z + hi.z) / 2, "y": piv.location.y - span * 10, "scale": span}
imgs = [i.name + " %dx%d" % (i.size[0], i.size[1]) for i in bpy.data.images if i.size[0] > 0]


def shoot(kind):
    sc = bpy.context.scene
    for deg in ANGLES:
        piv.rotation_euler = (0, 0, math.radians(deg))
        bpy.context.view_layer.update()
        silhouette_render(cam, OUT + "%s_%s_sil_%03d.png" % (TAG, kind, deg))
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.background_color = (0.18, 0.2, 0.24)
    for name, deg in (("front", 0), ("34", -35)):
        piv.rotation_euler = (0, 0, math.radians(deg))
        bpy.context.view_layer.update()
        sc.render.filepath = OUT + "%s_%s_tex_%s.png" % (TAG, kind, name)
        bpy.ops.render.render(write_still=True)
    piv.rotation_euler = (0, 0, 0)
    bpy.context.view_layer.update()


before = tri_count(objs)
shoot("ref")
ratio = min(1.0, TARGET / before)
for o in objs:
    mod = o.modifiers.new("LowPolyDecimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    for f in o.data.polygons:
        f.use_smooth = False
after = tri_count(objs)
shoot("cand")
lo2, hi2 = world_bbox(objs)
# export without the helper pivot: unparent keeping transforms, so the FBX matches the original placement
for o in objs:
    mw = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = mw
bpy.data.objects.remove(piv, do_unlink=True)
out = OUT + "%s_lowpoly.fbx" % TAG
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, object_types={"MESH"},
                         apply_scale_options="FBX_SCALE_NONE", mesh_smooth_type="FACE", add_leaf_bones=False,
                         path_mode="COPY", embed_textures=True)
__result__ = {"tag": TAG, "tris_before": before, "tris_after": after, "ratio": round(ratio, 4), "images": imgs,
              "size_before": [round(v, 4) for v in size], "size_after": [round(v, 4) for v in (hi2 - lo2)],
              "fbx": out}

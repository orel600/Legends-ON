"""ARI: look at a low-poly creature before a kitbash: textured renders (front 3/4, side, top), save its texture,
UV occupancy mask, bbox. args: fbx, out, tag"""
import bpy, traceback
G = {"bpy": bpy, "args": args}
BODY = r'''
import os, math
from mathutils import Vector
import numpy as np
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
OUT, TAG = args["out"], args["tag"]; os.makedirs(OUT, exist_ok=True)
reset(); bpy.ops.import_scene.fbx(filepath=args["fbx"])
objs = mesh_objects(); o = objs[0]
lo, hi = world_bbox(objs)
img = [i for i in bpy.data.images if i.size[0] > 0 and i.name != "Viewer Node"][0]
w, h = img.size; px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
img.filepath_raw = OUT + "/%s_tex.png" % TAG; img.file_format = "PNG"; img.save()
# UV occupancy at 64x64
occ = np.zeros((64, 64), bool); me = o.data; uv = me.uv_layers.active.data
for poly in me.polygons:
    us = [uv[li].uv for li in poly.loop_indices]
    for a in us:
        occ[min(63, int(a.y * 64)), min(63, int(a.x * 64))] = True
    c = sum(us, Vector((0, 0))) / len(us); occ[min(63, int(c.y * 64)), min(63, int(c.x * 64))] = True
free = [(r, cc) for r in range(0, 64, 8) for cc in range(0, 64, 8) if not occ[r:r + 8, cc:cc + 8].any()]
sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"; sc.display.shading.background_type = "VIEWPORT"
sc.display.shading.background_color = (0.55, 0.57, 0.62); sc.render.resolution_x = sc.render.resolution_y = 400
camd = bpy.data.cameras.new("C"); camd.lens = 50; c = bpy.data.objects.new("C", camd); sc.collection.objects.link(c); sc.camera = c
tgt = (lo + hi) / 2; d = (hi - lo).length * 1.6; paths = []
for tag, v in (("f34", Vector((-0.6, -1, 0.4))), ("side", Vector((-1, 0, 0.1))), ("top", Vector((0.01, -0.3, 1))), ("back", Vector((0.5, 1, 0.4)))):
    c.location = tgt + v.normalized() * d; c.rotation_euler = (tgt - c.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = OUT + "/%s_%s.png" % (TAG, tag); bpy.ops.render.render(write_still=True); paths.append(sc.render.filepath)
RESULT = {"obj": o.name, "tris": tri_count(objs), "bbox_lo": [round(v, 3) for v in lo], "bbox_hi": [round(v, 3) for v in hi],
          "tex": [img.name, w, h], "free_8x8_cells_of_64": free[:20], "n_free": len(free), "renders": paths,
          "origin": [round(v, 3) for v in o.matrix_world.translation], "scale": [round(v, 3) for v in o.scale]}
'''
try:
    exec(BODY, G); __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-2500:]}

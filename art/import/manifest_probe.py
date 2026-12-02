"""ARI (2.12.2026): import each FBX fresh and report what an importer sees per mesh object: name, triangles,
bounding size and centre in ROBLOX axes (x = -bx, y = bz, z = by; studs, as the 3D Importer reads our exports),
materials, embedded images. Read-only on the inputs. args: files (list of absolute paths)"""
import bpy
import traceback
G = {"bpy": bpy, "args": args}
BODY = r'''
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
out = {}
for f in args["files"]:
    reset()
    bpy.ops.import_scene.fbx(filepath=f)
    objs = {}
    for o in mesh_objects():
        lo, hi = world_bbox([o]); c = (lo + hi) / 2; s = hi - lo
        objs[o.name] = {"tris": tri_count([o]), "size": [round(s.x, 3), round(s.z, 3), round(s.y, 3)],
                        "centre": [round(-c.x, 3), round(c.z, 3), round(c.y, 3)],
                        "mats": [m.name for m in o.data.materials]}
    out[f.replace("\\", "/").split("/")[-1]] = {"objects": objs, "images": [i.name for i in bpy.data.images if i.size[0] > 0]}
RESULT = out
'''
try:
    exec(BODY, G); __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-2500:]}

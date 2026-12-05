"""UV polygons of the faces inside a 3D box (ARI 5.12, for local texture clean-ups).
blender -b --factory-startup -P uv_region.py -- <static.fbx> <out.json> xmin xmax ymin ymax zmin zmax
(Blender frame: front -Y, the character's LEFT = +X, feet at z 0)"""
import json
import sys

import bpy

a = sys.argv[sys.argv.index('--') + 1:]
fbx, out = a[:2]; box = [float(v) for v in a[2:8]]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.fbx(filepath=fbx)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]; me = ob.data; M = ob.matrix_world
uvl = me.uv_layers.active.data; polys = []
for f in me.polygons:
    c = M @ f.center
    if box[0] <= c.x <= box[1] and box[2] <= c.y <= box[3] and box[4] <= c.z <= box[5]:
        polys.append([[round(uvl[li].uv.x, 5), round(uvl[li].uv.y, 5)] for li in f.loop_indices])
json.dump(polys, open(out, 'w'))
print('POLYS', len(polys))

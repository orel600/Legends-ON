"""Find the face island of the Benchmark A body in UV space (ARI 5.12), for the hand-painted eyes.
blender -b --factory-startup -P face_island.py -- <static.fbx> <out.json>
Writes the UV bounds of the head's front-facing faces, and per face: centre (x, y, z in Blender, front -Y) + UV centre,
so the eye points (3D) can be mapped to texture pixels."""
import json
import sys

import bpy

fbx, out = sys.argv[sys.argv.index('--') + 1:][:2]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.fbx(filepath=fbx)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
me = ob.data; M = ob.matrix_world
H = max((M @ v.co).z for v in me.vertices)
uvl = me.uv_layers.active.data
faces = []
for f in me.polygons:
    c = M @ f.center; n = (M.to_3x3() @ f.normal).normalized()
    if c.z > 0.86 * H and n.y < -0.35:
        us = [uvl[li].uv for li in f.loop_indices]
        faces.append(dict(c=[round(c.x, 4), round(c.y, 4), round(c.z, 4)], n=[round(n.x, 3), round(n.y, 3), round(n.z, 3)],
                          uv=[round(sum(u.x for u in us) / len(us), 5), round(sum(u.y for u in us) / len(us), 5)]))
json.dump(dict(H=H, faces=faces), open(out, 'w'))
print('FACES', len(faces), 'H', round(H, 3))

import bpy, sys
a, b = sys.argv[-2:]
def load(p):
    bpy.ops.wm.read_homefile(use_empty=True); bpy.ops.import_scene.fbx(filepath=p)
    o = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    return [tuple(round(x, 5) for x in (o.matrix_world @ v.co)) for v in o.data.vertices], len(o.data.polygons), [u.name for u in o.data.uv_layers], [i.size[:] for i in bpy.data.images]
va, fa, ua, ia = load(a); vb, fb, ub, ib = load(b)
print('faces', fa, fb, 'verts', len(va), len(vb), 'uvs', ua, ub, 'imgs', ia, ib)
print('max vertex diff', max(max(abs(p - q) for p, q in zip(x, y)) for x, y in zip(va, vb)))

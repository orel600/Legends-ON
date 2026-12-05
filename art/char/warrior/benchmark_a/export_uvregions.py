import bpy, sys, json, bmesh
from mathutils import Vector, kdtree
blend, rig_fbx, out = sys.argv[-3], sys.argv[-2], sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=blend)
st = bpy.data.objects['WarriorBody']
before = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=rig_fbx)
rg = [o for o in bpy.data.objects if o not in before and o.type == 'MESH' and len(o.data.polygons) > 1000][0]
def wco(o): M = o.matrix_world; return [M @ v.co for v in o.data.vertices]
sv, rv = wco(st), wco(rg)
bb = lambda vs: (Vector([min(v[i] for v in vs) for i in range(3)]), Vector([max(v[i] for v in vs) for i in range(3)]))
slo, shi = bb(sv); rlo, rhi = bb(rv)
norm = lambda v, lo, hi: Vector([(v[i]-lo[i])/max(hi[i]-lo[i],1e-9) for i in range(3)])
kd = kdtree.KDTree(len(rv))
for i, v in enumerate(rv): kd.insert(norm(v, rlo, rhi), i)
kd.balance(); gn = {g.index: g.name for g in rg.vertex_groups}
def dom(i):
    gs = rg.data.vertices[i].groups; return gn[max(gs, key=lambda g: g.weight).group] if gs else 'UpperTorso'
vreg = [dom(kd.find(norm(v, slo, shi))[1]) for v in sv]
me = st.data; uv = me.uv_layers['UVClean'].data; res = []
from collections import Counter
for p in me.polygons:
    r = Counter(vreg[v] for v in p.vertices).most_common(1)[0][0]
    h = sum(((st.matrix_world @ me.vertices[v].co).z - slo.z) / (shi.z - slo.z) for v in p.vertices) / len(p.vertices)
    res.append([r, round(h, 4), [list(uv[li].uv) for li in p.loop_indices]])
json.dump(res, open(out, 'w')); print('faces', len(res))

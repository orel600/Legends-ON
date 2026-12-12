# Wave 2 (forms + fissures). Lead integration: fuse the 13 nodules into ONE mass (voxel remesh keeps a crease where
# two boulders meet), then cut the magma fissures INTO the valleys between nodules (ref 060: glowing veins run in the
# seams between rounded chunks), plus a finer secondary crack web across the boulder faces. Attributes for the bake:
#   crack (0..1, main fissures in the valleys), fine (0..1, thin secondary cracks), bleed (glow spilling onto the rock).
import mathutils.noise as N
from mathutils.bvhtree import BVHTree
col = D.collections["03 - Body"]
nods = sorted([o for o in col.objects if o.name.startswith("Nod_")], key=lambda o: o.name)
old = D.objects.get("Meteor_Hi")
if old: D.objects.remove(old)
dg = C.evaluated_depsgraph_get()
trees = []
for o in nods:
    bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world); trees.append(BVHTree.FromBMesh(bm)); bm.free()
src = []
for o in nods:
    d = o.copy(); d.data = o.data.copy(); col.objects.link(d); src.append(d)
hi = join(src, "Meteor_Hi")
remesh(hi, 0.0135)
me = hi.data
bm = bmesh.new(); bm.from_mesh(me); bm.transform(hi.matrix_world); hi.matrix_world = Matrix.Identity(4)
bm.verts.ensure_lookup_table(); bm.normal_update()
SEED = Vector((4.2, -1.7, 9.3))
# medium + small form (round 2): craggy sub-chunks on every boulder face (ref 060 boulders are lumpy coal, not soap)
for v in bm.verts:
    p = v.co
    F, _ = N.voronoi(p * 4.2 + SEED, distance_metric='DISTANCE')
    crag = -0.045 * F[0] + 0.022 * N.ridged_multi_fractal(p * 7.0 - SEED, 1.0, 2.0, 3, 0.8, 2.0) + 0.008 * N.noise(p * 22.0)
    v.co += v.normal * crag
bm.normal_update()
crack, fine = [], []
for v in bm.verts:
    p = v.co
    ds = sorted((t.find_nearest(p)[3] for t in trees))
    d2 = ds[1]                                           # distance to the 2nd-nearest boulder: ~0 on a seam
    w = 0.028 + 0.045 * max(0.0, N.noise(p * 1.6 + SEED)) ** 1.5  # fissure width varies: thin veins, wider molten pockets
    c = max(0.0, 1.0 - d2 / w); c = c * c * (3 - 2 * c)
    crack.append(c)
    fine.append(max(0.0, 1.0 - d2 / 0.40))   # "near": the secondary crack web (drawn in the shader, crisp) lives near seams
for v, c, f in zip(bm.verts, crack, fine):
    v.co -= v.normal * (0.08 * c)                     # fissures are recessed (real valleys)
bm.to_mesh(me); bm.free()
for name, vals in (("crack", crack), ("near", fine)):
    a = me.attributes.get(name) or me.attributes.new(name, 'FLOAT', 'POINT')
    a.data.foreach_set("value", vals)
# bleed: the glow spilling out of the fissures onto adjacent rock (graph diffusion of the crack mask)
adj = [[] for _ in me.vertices]
for e in me.edges:
    a_, b_ = e.vertices; adj[a_].append(b_); adj[b_].append(a_)
bl = list(crack)
for _ in range(9):
    bl = [max(bl[i], 0.86 * sum(bl[j] for j in adj[i]) / max(1, len(adj[i]))) for i in range(len(bl))]
a = me.attributes.get("bleed") or me.attributes.new("bleed", 'FLOAT', 'POINT'); a.data.foreach_set("value", bl)
me.shade_smooth(); hi.hide_render = False; hi.hide_set(False)
for o in nods: o.hide_set(True); o.hide_render = True
print("Meteor_Hi verts", len(me.vertices), "crack>0.5", sum(c > 0.5 for c in crack), "near>0.5", sum(f > 0.5 for f in fine))

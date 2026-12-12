# Wave 4 (small level): chips and spalling flakes. Small angular rock flakes sit in the cracks and on the plate rims,
# and three break away behind the trailing face (+X: shed by the heat, ref 059 / 061), so the outline is broken.
col = D.collections["03 - Body.001"]
for o in [o for o in D.objects if o.name.startswith("FM_MeteorChip")]:
    D.objects.remove(o)
hi = D.objects.get("FM_Meteor_Hi")
if hi:
    D.objects.remove(hi)
rng = random.Random(41)
slabs = [o for o in D.objects if o.name.startswith("FM_MeteorSlab")]
for o in slabs:
    o["asymmetric_ok"] = True  # a meteor has no mirror plane
D.objects["FM_MeteorCore"]["asymmetric_ok"] = True
crust = D.materials["FM_MeteorCrust"]
def chip(name, center, size):
    bm = bmesh.new()
    for i in range(9):
        bm.verts.new(center + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * size)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    me = D.meshes.new(name); bm.to_mesh(me); bm.free()
    w = me.attributes.new("wall", 'FLOAT', 'POINT')
    for v in me.vertices:
        w.data[v.index].value = 0.0
    for p in me.polygons:
        p.use_smooth = False
    ob = D.objects.new(name, me); col.objects.link(ob); me.materials.append(crust)
    ob["asymmetric_ok"] = True
    return ob
# 14 flakes on the surface (rays from the centre to the outer crust)
from mathutils.bvhtree import BVHTree
dg = C.evaluated_depsgraph_get()
k = 0
for i in range(40):
    if k >= 14:
        break
    d = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized()
    best = None
    for o in slabs:
        ok, loc, nor, idx = o.ray_cast(d * 4.0, -d)
        if ok and (best is None or loc.length > best.length):
            best = loc
    if best is None:
        continue
    chip(f"FM_MeteorChip_{k:02d}", best - d * 0.03, rng.uniform(0.05, 0.11)); k += 1
# 3 spalled fragments leaving the trailing face
for j, off in enumerate(((1.75, 0.35, 0.25), (2.05, -0.3, 0.05), (2.4, 0.1, -0.3))):
    o = chip(f"FM_MeteorChip_trail{j}", Vector(off), rng.uniform(0.07, 0.13)); o["floating_ok"] = True
print("chips", k + 3)

# Wave 1+2 (lead, one region: the whole rock). High-poly source for the bake.
# Big: an irregular lobed boulder, longer than wide (travels along -X; the leading face is -X).
# Medium: fractured crust plates (Voronoi cells), plates proud of the cracks, faceted planes per plate.
# Small: vesicles and chips; molten fissures as a mask (attribute "heat").
import mathutils.noise as N
rng = random.Random(11)
col = D.collections["03 - Body.001"]
old = D.objects.get("FM_Meteor_Hi")
if old: D.objects.remove(old)
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=7, radius=1.0)
heat = bm.verts.layers.float.new("heat")
crk = bm.verts.layers.float.new("crack")
SEED = Vector((3.1, -7.4, 5.2))
def fbm(p, o=4):
    return N.fractal(p, 0.5, 2.0, o, noise_basis='PERLIN_ORIGINAL')
for v in bm.verts:
    d = v.co.normalized()
    p = d * 1.0 + SEED
    # big: lobes and a long axis
    big = 0.30 * N.noise(d * 0.9 + SEED, noise_basis='PERLIN_ORIGINAL') + 0.14 * N.noise(d * 1.8 + SEED * 2, noise_basis='PERLIN_ORIGINAL')
    # medium: crust plates (cell id) and the cracks between them
    dist, pts = N.voronoi(d * 2.35 + SEED, distance_metric='DISTANCE', exponent=2.5)
    edge = dist[1] - dist[0]
    crack = min(1.0, edge / 0.075)          # 0 in the crack, 1 on the plate
    crack = crack * crack * (3 - 2 * crack)
    cell = Vector(pts[0])
    cd = (cell - SEED).normalized()
    # a plate is a flat slab: every point of the cell lies on the cell's own tilted plane (angular chunks, ref 060/061)
    tilt = Vector((N.noise(cell * 7.1), N.noise(cell * 5.3 + SEED), N.noise(cell * 3.7 - SEED)))
    nc = (cd + 0.28 * tilt).normalized()
    hc = 0.16 * (0.5 + 0.5 * N.noise(cell * 4.3 - SEED))  # slabs stand at different heights: a broken crust
    bigc = 0.30 * N.noise(cd * 0.9 + SEED, noise_basis='PERLIN_ORIGINAL') + 0.14 * N.noise(cd * 1.8 + SEED * 2, noise_basis='PERLIN_ORIGINAL')
    k = 1.0 + bigc + hc
    plane_r = k / max(0.82, nc.dot(d))
    plane_r = min(plane_r, k + 0.12)
    # second, finer crack network inside plates (shallower)
    dist2, _ = N.voronoi(d * 5.2 - SEED, distance_metric='DISTANCE')
    fine = min(1.0, (dist2[1] - dist2[0]) / 0.04)
    small = 0.007 * fbm(p * 7.0) + 0.004 * fbm(p * 21.0)
    base = 1.0 + big + 0.04
    r = base + (plane_r - base) * crack + small
    r -= 0.14 * (1 - crack) + 0.012 * (1 - fine) * crack
    # stretch: long along X, flatter in Z
    v.co = Vector((d.x * r * 1.22, d.y * r * 0.95, d.z * r * 0.88))
    # heat: the cracks glow, hotter on the leading face (-X), with molten seepage spreading from wide cracks
    lead = max(0.0, min(1.0, 0.5 - 0.6 * d.x))
    v[crk] = 1 - crack
    v[heat] = max((1 - crack) * (0.45 + 0.55 * lead), 0.35 * (1 - fine) * crack * lead)
bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
me = D.meshes.new("FM_Meteor_Hi")
bm.to_mesh(me); bm.free()
for poly in me.polygons:
    poly.use_smooth = False
ob = D.objects.new("FM_Meteor_Hi", me); col.objects.link(ob)
print(len(me.vertices), "verts", [round(x, 2) for x in ob.dimensions])

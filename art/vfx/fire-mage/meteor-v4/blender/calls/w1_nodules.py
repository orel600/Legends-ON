# Wave 1 (blockout, big shapes): the meteor as an aggregate of rounded boulder nodules (ref 060), NOT a fractured sphere.
# Candidate given by NOD_SEED / NOD_N / NOD_COL. Each nodule: an icosphere with big lumps + craggy medium relief.
import mathutils.noise as N
NOD_SEED = globals().get("NOD_SEED", 7); NOD_N = globals().get("NOD_N", 12); NOD_COL = globals().get("NOD_COL", "03 - Body")
rng = random.Random(NOD_SEED)
CEN = Vector((0, 0, globals().get("CEN_Z", 1.18)))
col = D.collections[NOD_COL]
for o in [o for o in col.objects]:
    D.objects.remove(o)
# nodule centres: fibonacci directions with jitter, varied size; one large central mass fills the core
dirs = []
ga = math.pi * (3 - math.sqrt(5))
for i in range(NOD_N):
    z = 1 - 2 * (i + 0.5) / NOD_N
    r = math.sqrt(1 - z * z); th = ga * i + rng.uniform(-0.35, 0.35)
    d = Vector((r * math.cos(th), r * math.sin(th), z)) + Vector((rng.uniform(-.18,.18), rng.uniform(-.18,.18), rng.uniform(-.18,.18)))
    dirs.append(d.normalized())
specs = [(CEN, 0.98, 0, None)]
for i, d in enumerate(dirs):
    rad = rng.uniform(0.52, 0.70)          # tangent half-size: big plates of rock, 8-14 of them over the ball
    outer = rng.uniform(1.10, 1.22)        # how far the nodule's top stands out (lumpy, never a balloon)
    off = outer - rad * 0.55
    specs.append((CEN + Vector((d.x * off * 1.03, d.y * off, d.z * off * 0.97)), rad, i + 1, d))
def nodule(c, rad, k, nd):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    S = Vector((rng.uniform(-50, 50), rng.uniform(-50, 50), rng.uniform(-50, 50)))
    flat = 0.55 if nd is not None else 1.0       # a crust nodule is a squashed boulder lying on the mass
    sq = Vector((rng.uniform(0.85, 1.15), rng.uniform(0.85, 1.15), flat * rng.uniform(0.9, 1.1)))
    for v in bm.verts:
        d = v.co.normalized()
        big = 0.14 * N.noise(d * 1.2 + S)                            # lumpy outline
        F, _ = N.voronoi(d * 3.2 + S, distance_metric='DISTANCE')    # cobbled knobs: domes per cell, creases between (coal lump)
        med = -0.10 * F[0] + 0.03
        med2 = 0.03 * N.noise(d * 6.0 - S)
        r = 1.0 + big + med + med2
        v.co = Vector((d.x * sq.x, d.y * sq.y, d.z * sq.z)) * r * rad
    me = D.meshes.new(f"Nod_{k:02d}"); bm.to_mesh(me); bm.free()
    o = D.objects.new(me.name, me); col.objects.link(o); o.location = c
    if nd is None:
        o.rotation_euler = (rng.uniform(0, 6.3), rng.uniform(0, 6.3), rng.uniform(0, 6.3))
    else:                                     # local Z (the squashed axis) points out of the mass
        q = nd.to_track_quat('Z', 'Y') @ Quaternion((0, 0, 1), rng.uniform(0, 6.3)); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = q
    me.shade_smooth()
    return o
objs = [nodule(c, r, k, nd) for c, r, k, nd in specs]
print("nodules", len(objs), "bounds", [tuple(round(x, 2) for x in v) for v in bounds(objs)])

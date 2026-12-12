# Wave 5 (refinement vs ref 060): a violently fractured volcanic asteroid, not a lava ball.
# Two fracture levels: ~15 PRIMARY formations (irregular sizes, each lifted/sunk/tilted as one block, wide deep seams
# between them) split into 1-4 SECONDARY plates (thin hairline seams), so fissure width and depth vary.
# Silhouette: strong asymmetric lobes + one sheared broken face; per-plate heat varies the seam glow.
import mathutils.noise as N
col = D.collections["03 - Body.001"]
for o in [o for o in D.objects if o.name.startswith(("FM_MeteorSlab", "FM_MeteorCore", "FM_MeteorChip"))]:
    D.objects.remove(o)
rng = random.Random(71)
SEED = Vector((-4.3, 2.2, 6.9))
STRETCH = Vector((1.32, 0.94, 0.84))
CUT_N = Vector((0.35, 0.62, 0.7)).normalized()  # one sheared, broken-off face


def big(d):
    return (0.34 * N.noise(d * 0.8 + SEED, noise_basis='PERLIN_ORIGINAL')
            + 0.16 * N.noise(d * 1.7 + SEED * 2, noise_basis='PERLIN_ORIGINAL')
            + 0.06 * N.noise(d * 3.4 + SEED * 3, noise_basis='PERLIN_ORIGINAL'))


def shear(d, r):
    k = d.dot(CUT_N)
    return min(r, 0.78 / max(0.3, k)) if k > 0.55 else r


def S(v):
    return Vector((v.x * STRETCH.x, v.y * STRETCH.y, v.z * STRETCH.z))


def rdir():
    return Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()


# primary seeds: random, not a lattice, so formations differ a lot in size
prim = []
while len(prim) < 15:
    d = rdir()
    if all(d.dot(p) < 0.82 for p in prim):
        prim.append(d)
M = 3000
samples = []
for i in range(M):
    y = 1 - 2 * (i + 0.5) / M; r = math.sqrt(1 - y * y); a = i * 2.39996
    samples.append(Vector((math.cos(a) * r, y, math.sin(a) * r)))
pcell = [[] for _ in prim]
for d in samples:
    pcell[max(range(len(prim)), key=lambda k: d.dot(prim[k]))].append(d)
# core: lumpy molten interior
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
for v in bm.verts:
    d = v.co.normalized()
    v.co = S(d * shear(d, 0.86 + big(d) + 0.04 * N.noise(d * 6 + SEED)))
me = D.meshes.new("FM_MeteorCore"); bm.to_mesh(me); bm.free()
core = D.objects.new("FM_MeteorCore", me); col.objects.link(core)
core["round_ok"] = True; core["asymmetric_ok"] = True
made = 0
for pk, (ps, pts) in enumerate(zip(prim, pcell)):
    if len(pts) < 30:
        continue
    # the formation as one block: its own lift (proud or sunken), tilt and heat
    plift = rng.choice([-0.06, 0.0, 0.05, 0.1, 0.18, 0.26])
    ptilt = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.35
    pgap = rng.uniform(0.915, 0.955)          # wide primary seams
    heat = rng.uniform(0.35, 1.0)
    # secondary seeds inside the formation
    nsec = 1 if len(pts) < 120 else rng.randint(2, 4)
    secs = [pts[rng.randrange(len(pts))] for _ in range(nsec)]
    sub = [[] for _ in secs]
    for d in pts:
        sub[max(range(nsec), key=lambda k: d.dot(secs[k]))].append(d)
    for sk, (ss, spts) in enumerate(zip(secs, sub)):
        if len(spts) < 10:
            continue
        sgap = rng.uniform(0.95, 0.975)      # thin secondary seams
        nc = (ps + ptilt + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.12).normalized()
        h = 1.0 + big(ps) + rng.uniform(0.0, 0.08)
        bm = bmesh.new()
        for d in spts:
            dd = (ps + (d - ps) * pgap).normalized()
            dd = (ss + (dd - ss) * sgap).normalized()
            outer = h / max(0.8, nc.dot(dd))
            outer = min(outer, h + 0.16) + 0.03 * N.noise(dd * 9 + SEED)
            outer = shear(dd, outer)
            inner = 0.8 + big(dd)
            bm.verts.new(S(dd * (outer + plift)))
            bm.verts.new(S(dd * (inner + max(0, plift * 0.5))))
        bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
        ctr = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
        out_n = S(ps).normalized()
        for c in range(rng.randint(4, 7)):     # chipped, broken edges
            side = (out_n * rng.uniform(0.2, 1.0) + rdir() * 0.95).normalized()
            far = max((v.co - ctr).dot(side) for v in bm.verts)
            co = ctr + side * far * rng.uniform(0.5, 0.88)
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            r_ = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=side, clear_outer=True)
            edges = [e for e in r_["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            if edges:
                bmesh.ops.holes_fill(bm, edges=edges, sides=0)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(6), verts=bm.verts, edges=bm.edges)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = D.meshes.new(f"FM_MeteorSlab_{pk:02d}_{sk}"); bm.to_mesh(me); bm.free()
        wall = me.attributes.new("wall", 'FLOAT', 'POINT')
        rs = [v.co.length for v in me.vertices]
        r0, r1 = min(rs), max(rs)
        for v in me.vertices:
            t = (r1 - v.co.length) / max(1e-4, r1 - r0)
            t = max(0.0, (t - 0.3) / 0.7)
            wall.data[v.index].value = (t ** 1.5) * heat
        for p in me.polygons:
            p.use_smooth = False
        ob = D.objects.new(me.name, me); col.objects.link(ob)
        ob["lead"] = max(0.0, -ps.x); ob["asymmetric_ok"] = True
        if plift > 0.15:
            ob["floating_ok"] = True
        made += 1
crust = D.materials.get("FM_MeteorCrust"); coremat = D.materials.get("FM_MeteorCore")
for o in D.objects:
    if o.name.startswith("FM_MeteorSlab"):
        o.data.materials.clear(); o.data.materials.append(crust)
core.data.materials.append(coremat)
tris = sum(len(o.data.polygons) for o in D.objects if o.name.startswith("FM_MeteorSlab"))
print("plates", made, "slab tris", tris, "core tris", len(core.data.polygons))
# core look: mostly deep red-orange magma with brighter streaks, not a flat white-yellow fill (varied seam brightness)
nt = coremat.node_tree
rp = [n for n in nt.nodes if n.type == 'VALTORGB'][0].color_ramp.elements
rp[0].position, rp[0].color = 0.38, (0.35, 0.025, 0.004, 1)
rp[-1].position, rp[-1].color = 0.78, (1.0, 0.75, 0.3, 1)
for e in rp:
    if 0.4 < e.position < 0.7:
        e.position, e.color = 0.6, (0.95, 0.22, 0.02, 1)
[n for n in nt.nodes if n.type == 'EMISSION'][0].inputs["Strength"].default_value = 3.2

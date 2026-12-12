# Wave 3: layers, not skins (craft-hard-surface rule 3). A molten core plus ~30 separate faceted crust slabs
# (convex hulls of each Voronoi cell, flat shaded) with real gaps between them, so the molten core shows through the
# cracks (ref 060) and a few slabs stand proud or lift off (ref 059), breaking the egg silhouette.
import mathutils.noise as N
col = D.collections["03 - Body.001"]
for o in [o for o in D.objects if o.name.startswith(("FM_MeteorSlab", "FM_MeteorCore"))]:
    D.objects.remove(o)
rng = random.Random(23)
SEED = Vector((3.1, -7.4, 5.2))
STRETCH = Vector((1.22, 0.95, 0.88))
def big(d):
    return 0.30 * N.noise(d * 0.9 + SEED, noise_basis='PERLIN_ORIGINAL') + 0.14 * N.noise(d * 1.8 + SEED * 2, noise_basis='PERLIN_ORIGINAL')
def S(v):
    return Vector((v.x * STRETCH.x, v.y * STRETCH.y, v.z * STRETCH.z))
# cell seeds: jittered fibonacci, denser on the leading face (-X) where the crust breaks up most
seeds = []
n = 34
for i in range(n):
    y = 1 - 2 * (i + 0.5) / n; r = math.sqrt(1 - y * y); a = i * 2.39996
    d = Vector((math.cos(a) * r, y, math.sin(a) * r))
    d = (d + Vector((rng.uniform(-.18, .18), rng.uniform(-.18, .18), rng.uniform(-.18, .18)))).normalized()
    seeds.append(d)
for i in range(8):
    seeds.append((Vector((-1, rng.uniform(-.7, .7), rng.uniform(-.6, .6)))).normalized())
# sample directions and assign each to its nearest seed (angular Voronoi)
M = 2400
samples = []
for i in range(M):
    y = 1 - 2 * (i + 0.5) / M; r = math.sqrt(1 - y * y); a = i * 2.39996
    samples.append(Vector((math.cos(a) * r, y, math.sin(a) * r)))
cells = [[] for _ in seeds]
for d in samples:
    best = max(range(len(seeds)), key=lambda k: d.dot(seeds[k]))
    cells[best].append(d)
# core: lumpy molten interior, smooth-ish, below the slabs
bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
for v in bm.verts:
    d = v.co.normalized()
    v.co = S(d * (0.9 + big(d) + 0.03 * N.noise(d * 6 + SEED)))
me = D.meshes.new("FM_MeteorCore"); bm.to_mesh(me); bm.free()
core = D.objects.new("FM_MeteorCore", me); col.objects.link(core)
core["round_ok"] = True
made = 0
for k, (sd, pts) in enumerate(zip(seeds, cells)):
    if len(pts) < 12:
        continue
    lead = max(0.0, -sd.x)
    gap = 0.93 - 0.06 * lead          # wider cracks on the hot leading face
    tilt = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.25
    nc = (sd + tilt).normalized()
    h = 1.0 + big(sd) + rng.uniform(0.04, 0.2)
    lift = rng.uniform(0.08, 0.22) if rng.random() < 0.14 else 0.0   # a few plates breaking away
    bm = bmesh.new()
    for d in pts:
        dd = (sd + (d - sd) * gap).normalized()          # shrink the cell toward its seed: the crack gap
        outer = h / max(0.85, nc.dot(dd))
        outer = min(outer, h + 0.1) + 0.02 * N.noise(dd * 11 + SEED)
        inner = 0.86 + big(dd)
        bm.verts.new(S(dd * (outer + lift)))
        bm.verts.new(S(dd * (inner + lift)))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    # chips: 3-5 planar cuts through the outer face and rim, so every slab is an angular broken chunk, not a pillow
    ctr = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    out_n = S(sd).normalized()
    for c in range(rng.randint(3, 5)):
        side = (out_n * rng.uniform(0.3, 1.0) + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.9).normalized()
        far = max((v.co - ctr).dot(side) for v in bm.verts)
        co = ctr + side * far * rng.uniform(0.55, 0.85)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r_ = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=side, clear_outer=True)
        edges = [e for e in r_["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if edges:
            bmesh.ops.holes_fill(bm, edges=edges, sides=0)
    # keep it light: collapse the hull's tiny facets, keep the big planes
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(7), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    me = D.meshes.new(f"FM_MeteorSlab_{k:02d}"); bm.to_mesh(me); bm.free()
    # "wall": glow by depth (point domain): a vertex down at the core's radius is molten-hot, the outer crust is cold,
    # so crack walls carry a gradient from the seam up, never a flat lit facet
    wall = me.attributes.new("wall", 'FLOAT', 'POINT')
    rs = [v.co.length for v in me.vertices]
    r0, r1 = min(rs), max(rs)
    for v in me.vertices:
        t = (r1 - v.co.length) / max(1e-4, r1 - r0)
        t = max(0.0, (t - 0.35) / 0.65)
        wall.data[v.index].value = (t ** 1.6) * (0.55 + 0.45 * lead)
    for p in me.polygons:
        p.use_smooth = False
    ob = D.objects.new(me.name, me); col.objects.link(ob)
    ob["lead"] = lead
    if lift:
        ob["floating_ok"] = True
    made += 1
D.objects["FM_Meteor_Hi"].hide_viewport = True
D.objects["FM_Meteor_Hi"].hide_render = True
tris = sum(len(o.data.polygons) for o in D.objects if o.name.startswith("FM_MeteorSlab"))
print("slabs", made, "slab tris", tris, "core tris", len(core.data.polygons))

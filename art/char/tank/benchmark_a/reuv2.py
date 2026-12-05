# Clean re-unwrap of the Tank static body: faces grouped by body part (from the rig's bone weights) x 6 projection axes,
# majority-smoothed, planar-projected, head/face x2.2 texel density, packed. Then the old colours are baked onto it.
import bpy, bmesh, sys, os
from mathutils import Vector, kdtree
static_fbx, rig_fbx, outdir = sys.argv[-3], sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_homefile(use_empty=True)
def imp(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=p)
    new = [o for o in bpy.data.objects if o not in before]
    return [o for o in new if o.type == 'MESH' and len(o.data.polygons) > 1000][0], new
st, _ = imp(static_fbx); rg, rnew = imp(rig_fbx)
def wco(o): 
    M = o.matrix_world; return [M @ v.co for v in o.data.vertices]
sv, rv = wco(st), wco(rg)
def bb(vs): 
    lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)]); return lo, hi
slo, shi = bb(sv); rlo, rhi = bb(rv); print('static', shi - slo, 'rig', rhi - rlo)
norm = lambda v, lo, hi: Vector([(v[i] - lo[i]) / max(hi[i] - lo[i], 1e-9) for i in range(3)])
kd = kdtree.KDTree(len(rv))
for i, v in enumerate(rv): kd.insert(norm(v, rlo, rhi), i)
kd.balance()
gnames = {g.index: g.name for g in rg.vertex_groups}
def dom(i):
    gs = rg.data.vertices[i].groups
    return gnames[max(gs, key=lambda g: g.weight).group] if gs else 'UpperTorso'
vreg = []
for v in sv:
    _, i, _ = kd.find(norm(v, slo, shi)); vreg.append(dom(i))
for o in rnew: bpy.data.objects.remove(o)
# merge small parts into readable regions
MAP = {'LeftHand': 'LeftLowerArm', 'RightHand': 'RightLowerArm', 'LeftFoot': 'LeftLowerLeg', 'RightFoot': 'RightLowerLeg'}
vreg = [MAP.get(r, r) for r in vreg]
me = st.data; Mw = st.matrix_world.to_3x3()
bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
from collections import Counter
# Tank (ARI 12-05): the Tripo static is split at every old UV seam (a triangle soup: ~2,500 islands of a few faces).
# Weld by distance so faces connect (islands can then be real regions); each face remembers its original index and
# region, and export_static.py copies the UVs back per (face, corner) onto the unchanged original mesh.
FREG = {f.index: Counter(vreg[v.index] for v in f.verts).most_common(1)[0][0] for f in bm.faces}
fid = bm.faces.layers.int.new('orig_face')
for f in bm.faces:
    f[fid] = f.index
nv0 = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
print('weld', nv0, '->', len(bm.verts), 'verts,', len(bm.faces), 'faces')
AX = [Vector(a) for a in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))]
lab = {}
for f in bm.faces:
    r = FREG[f[fid]]
    n = (Mw @ f.normal).normalized(); a = max(range(6), key=lambda k: n.dot(AX[k]))
    lab[f.index] = (r, a)
for it in range(4):  # majority smoothing over edge neighbours (triangle soup has noisy normals)
    new = {}
    for f in bm.faces:
        c = Counter(lab[g.index] for e in f.edges for g in e.link_faces if g is not f); c[lab[f.index]] += 1
        best, cnt = c.most_common(1)[0]
        n = (Mw @ f.normal).normalized()
        # only accept a neighbour axis the face really faces (no back projection)
        new[f.index] = best if (best[0] == lab[f.index][0] and n.dot(AX[best[1]]) > 0.2) else lab[f.index]
    lab = new
# absorb small fragments into the neighbouring label they touch most
def comps():
    seen = set(); out = []
    for f in bm.faces:
        if f.index in seen: continue
        L = lab[f.index]; st_ = [f]; seen.add(f.index); c = []
        while st_:
            g = st_.pop(); c.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen and lab[h.index] == L: seen.add(h.index); st_.append(h)
        out.append(c)
    return out
for rnd in range(6):
    changed = 0
    for c in comps():
        if len(c) >= 60: continue
        ids = set(g.index for g in c); cnt = Counter()
        for g in c:
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in ids: cnt[lab[h.index]] += 1
        for L, _ in cnt.most_common():
            if all((Mw @ g.normal).normalized().dot(AX[L[1]]) > -0.25 for g in c):
                for g in c: lab[g.index] = L
                changed += 1; break
    print('round', rnd, 'merged', changed, 'components', len(comps()))
uvl = bm.loops.layers.uv.new('UVClean')
H = shi[2] - slo[2] if (shi - slo)[2] > (shi - slo)[1] else shi[1] - slo[1]
for f in bm.faces:
    r, a = lab[f.index]; s = 2.2 if r == 'Head' else 1.0
    for l in f.loops:
        p = st.matrix_world @ l.vert.co
        if a in (0, 1): u, v = (p.y if a == 0 else -p.y), p.z
        elif a in (2, 3): u, v = (-p.x if a == 2 else p.x), p.z
        else: u, v = p.x, (p.y if a == 4 else -p.y)
        l[uvl].uv = (u * s, v * s)
# split islands at label borders so packing separates them
seam_edges = [e for e in bm.edges if len(e.link_faces) == 2 and lab[e.link_faces[0].index] != lab[e.link_faces[1].index]]
for e in seam_edges: e.seam = True
bm.to_mesh(me); bm.free()
me.uv_layers.active = me.uv_layers['UVClean']
print('labels', len(set(lab.values())), 'regions', sorted(set(r for r, a in lab.values())))
bpy.context.view_layer.objects.active = st; st.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.select_all(action='SELECT')
bpy.ops.uv.pack_islands(rotate=True, margin=0.004, scale=True)
bpy.ops.object.mode_set(mode='OBJECT')
# bake old colours (old uv) -> new uv
mat = me.materials[0]; nt = mat.node_tree
old_name = [n for n in nt.nodes if n.type == 'TEX_IMAGE'][0].name
for n in list(nt.nodes):
    if n.name != old_name: nt.nodes.remove(n)
old_tex = nt.nodes[old_name]; img_old = old_tex.image
uvn = nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map = me.uv_layers[0].name
em = nt.nodes.new('ShaderNodeEmission'); out = nt.nodes.new('ShaderNodeOutputMaterial')
nt.links.new(uvn.outputs[0], old_tex.inputs[0]); nt.links.new(old_tex.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
tgt = bpy.data.images.new('tank_color_clean', 1024, 1024, alpha=False)
tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = tgt; nt.nodes.active = tn
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 4; sc.render.bake.margin = 8; sc.render.bake.use_clear = True
bpy.ops.object.bake(type='EMIT')
tgt.filepath_raw = os.path.join(outdir, 'tank_color_clean.png'); tgt.file_format = 'PNG'; tgt.save()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outdir, 'tank_reuv.blend'))
print('islands-ish', len(set(lab.values())), 'done')

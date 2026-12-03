"""Warrior FX (ARI, 3.12.2026): Blender builds every Warrior VFX mesh and renders every texture/flipbook frame.
Run headless:  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P assets_src/warrior/tools/build_fx_blender.py
Outputs (paths relative to the repo root):
  assets_src/warrior/blender/warrior_fx.blend          the source scene (all meshes + the render rig)
  assets/vfx/warrior/meshes/<Name>.fbx                 meshes, <= 300 tris each, flat in Roblox XZ (Y up), radius 1 stud
  (FBX global_scale 10: x1 came in at cm scale, x100 overshot and clamped at 2048, MAX 3.12; size is set in code anyway)
  assets_src/warrior/renders/<Name>/frame_XX.png       EEVEE, transparent film, white/grey (Roblox tints by Color)
Then assets_src/warrior/tools/pack_textures.py packs the 4x4 sheets (512) and singles (256) into assets/vfx/warrior/textures.
Everything is procedural (no AI, no downloads). Textures are greyscale + alpha so one texture serves every palette."""
import bpy, bmesh, math, os, random
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
REND = os.path.join(ROOT, 'assets_src', 'warrior', 'renders')
MESH = os.path.join(ROOT, 'assets', 'vfx', 'warrior', 'meshes')
os.makedirs(REND, exist_ok=True); os.makedirs(MESH, exist_ok=True)
random.seed(7)

# ---------- scene ----------
bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
for eng in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
    try:
        scn.render.engine = eng; break
    except TypeError:
        pass
scn.render.film_transparent = True
scn.render.image_settings.file_format = 'PNG'
scn.render.image_settings.color_mode = 'RGBA'
scn.view_settings.view_transform = 'Standard'
scn.world = bpy.data.worlds.new('W'); scn.world.color = (0, 0, 0)
cam_data = bpy.data.cameras.new('Cam'); cam_data.type = 'ORTHO'; cam_data.ortho_scale = 2.0
cam = bpy.data.objects.new('Cam', cam_data); scn.collection.objects.link(cam)
cam.location = (0, 0, 5); scn.camera = cam

def material():
    m = bpy.data.materials.new('FX'); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    attr = nt.nodes.new('ShaderNodeVertexColor'); attr.layer_name = 'Col'
    em = nt.nodes.new('ShaderNodeEmission'); em.inputs['Strength'].default_value = 1.0
    tr = nt.nodes.new('ShaderNodeBsdfTransparent')
    mix = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(attr.outputs['Color'], em.inputs['Color'])
    nt.links.new(attr.outputs['Alpha'], mix.inputs['Fac'])
    nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs['Surface'])
    for attrname, val in (('blend_method', 'BLEND'), ('surface_render_method', 'BLENDED')):
        try: setattr(m, attrname, val)
        except (AttributeError, TypeError): pass
    return m
MAT = material()

def poly_obj(name, tris):
    """tris: list of ((x,y,r,g,b,a) x3) in the camera plane."""
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    col = bm.loops.layers.color.new('Col')
    for tri in tris:
        vs = [bm.verts.new((p[0], p[1], 0)) for p in tri]
        f = bm.faces.new(vs)
        for loop, p in zip(f.loops, tri):
            loop[col] = (p[2], p[3], p[4], p[5])
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); ob.data.materials.append(MAT)
    scn.collection.objects.link(ob); return ob

def fan(cx, cy, pts, cin, cout):
    """triangle fan: centre colour cin, rim colour cout; pts = rim points (closed)."""
    tris = []
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        tris.append(((cx, cy) + cin, (a[0], a[1]) + cout, (b[0], b[1]) + cout))
    return tris

def band(path_in, path_out, cin, cout):
    """quad strip between two polylines; cin/cout: per-point colour lists."""
    tris = []
    for i in range(len(path_in) - 1):
        a, b, c, d = path_in[i], path_in[i + 1], path_out[i + 1], path_out[i]
        tris.append(((a[0], a[1]) + cin[i], (b[0], b[1]) + cin[i + 1], (c[0], c[1]) + cout[i + 1]))
        tris.append(((a[0], a[1]) + cin[i], (c[0], c[1]) + cout[i + 1], (d[0], d[1]) + cout[i]))
    return tris

def clear():
    for ob in list(scn.collection.objects):
        if ob.type == 'MESH': bpy.data.objects.remove(ob, do_unlink=True)

def render(name, idx, px):
    scn.render.resolution_x = scn.render.resolution_y = px
    d = os.path.join(REND, name); os.makedirs(d, exist_ok=True)
    scn.render.filepath = os.path.join(d, f'frame_{idx:02d}.png')
    bpy.ops.render.render(write_still=True)

W = lambda a: (1.0, 1.0, 1.0, a)
G = lambda v, a: (v, v, v, a)

def star(n, r_out, r_in, rot=0.0):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        ang = rot + i * math.pi / n
        pts.append((math.cos(ang) * r, math.sin(ang) * r))
    return pts

def circle(r, n=40, jitter=0.0):
    return [(math.cos(i / n * math.tau) * r * (1 + random.uniform(-jitter, jitter)),
             math.sin(i / n * math.tau) * r * (1 + random.uniform(-jitter, jitter))) for i in range(n)]

def ring(r_in, r_out, a_in, a_mid, a_out, n=64, v=1.0):
    mid = (r_in + r_out) / 2
    p_in = [(math.cos(i / n * math.tau) * r_in, math.sin(i / n * math.tau) * r_in) for i in range(n + 1)]
    p_mid = [(math.cos(i / n * math.tau) * mid, math.sin(i / n * math.tau) * mid) for i in range(n + 1)]
    p_out = [(math.cos(i / n * math.tau) * r_out, math.sin(i / n * math.tau) * r_out) for i in range(n + 1)]
    return (band(p_in, p_mid, [G(v, a_in)] * (n + 1), [G(v, a_mid)] * (n + 1)) +
            band(p_mid, p_out, [G(v, a_mid)] * (n + 1), [G(v, a_out)] * (n + 1)))

# ---------- single textures (256) ----------
def single(name, tris):
    clear(); poly_obj(name, tris); render(name, 0, 256)

single('T_Glow', fan(0, 0, circle(0.95, 48), W(1.0), W(0.0)))
single('T_Spark', fan(0, 0, [(0.95, 0), (0, 0.09), (-0.95, 0), (0, -0.09)], W(1.0), W(0.0)) +
       fan(0, 0, [(0.6, 0), (0, 0.035), (-0.6, 0), (0, -0.035)], W(1.0), W(1.0)))
single('T_Shard', [((-0.15, 0.9) + W(1)), ((0.45, -0.2) + W(1)), ((-0.05, -0.85) + W(1))] and
       [((-0.15, 0.9) + W(1), (0.45, -0.2) + W(1), (-0.05, -0.85) + W(1)),
        ((-0.15, 0.9) + W(1), (-0.05, -0.85) + W(1), (-0.42, 0.05) + W(1))])
single('T_Smoke', fan(0, 0, circle(0.9, 9, 0.18), G(1.0, 0.85), G(1.0, 0.0)) +
       fan(0.15, 0.1, circle(0.45, 7, 0.2), G(1.0, 0.35), G(1.0, 0.0)))
single('T_Ring', ring(0.70, 0.95, 0.0, 1.0, 0.0))
single('T_StarBurst', fan(0, 0, star(8, 0.95, 0.34, math.pi / 8), W(1.0), W(1.0)))
single('T_SlashGradient',  # for the slash mesh: U = 0 tail .. 1 head (left->right), V = across (bottom->top)
       band([(-1 + 2 * i / 32, -1) for i in range(33)], [(-1 + 2 * i / 32, 1) for i in range(33)],
            [G(1.0, (i / 32) ** 1.6) for i in range(33)], [G(1.0, (i / 32) ** 1.6 * 0.15) for i in range(33)]) )
# white-hot core line along the gradient's lower edge (the blade side)
clear(); poly_obj('grad', band([(-1 + 2 * i / 32, -1) for i in range(33)], [(-1 + 2 * i / 32, 1) for i in range(33)],
                               [G(1.0, (i / 32) ** 1.6) for i in range(33)], [G(1.0, (i / 32) ** 1.6 * 0.15) for i in range(33)]))
poly_obj('core', band([(-1 + 2 * i / 32, -0.82) for i in range(33)], [(-1 + 2 * i / 32, -0.62) for i in range(33)],
                      [W((i / 32) ** 1.2) for i in range(33)], [W(0.0) for i in range(33)]))
render('T_SlashGradient', 0, 256)

# ---------- flipbooks (16 frames, 128 px each -> 512 sheet) ----------
def ease_out(t): return 1 - (1 - t) ** 3

for f in range(16):  # slash smear: an arc sweeping 150 deg, the tail fading behind the head
    t = f / 16; clear()
    head = math.radians(-110 + 200 * ease_out(min(1, t * 1.6)))
    length = math.radians(30 + 150 * min(1, t * 2.2)) * (1 - max(0, t - 0.55) / 0.45 * 0.6)
    fade = 1 - max(0, (t - 0.45) / 0.55)
    n = 24; r_in, r_out = 0.5, 0.95
    angs = [head - length + length * i / n for i in range(n + 1)]
    thick = [math.sin(math.pi * (0.15 + 0.85 * i / n)) for i in range(n + 1)]
    p_in = [(math.cos(a) * r_in, math.sin(a) * r_in) for a in angs]
    p_out = [(math.cos(a) * (r_in + (r_out - r_in) * k), math.sin(a) * (r_in + (r_out - r_in) * k)) for a, k in zip(angs, thick)]
    al = [fade * (i / n) ** 1.3 for i in range(n + 1)]
    poly_obj('smear', band(p_in, p_out, [G(1.0, a) for a in al], [G(0.6, a * 0.2) for a in al]))
    core_out = [(math.cos(a) * (r_in + 0.05), math.sin(a) * (r_in + 0.05)) for a in angs]
    poly_obj('core', band(p_in, core_out, [W(a) for a in al], [W(a * 0.6) for a in al]))
    render('FB_SlashSmear', f, 128)

for f in range(16):  # impact flash: 4+4 point star bursting out, a soft core, fast fade
    t = f / 16; clear()
    s = 0.35 + 0.65 * ease_out(min(1, t * 2.5)); a = 1 - t ** 1.4
    poly_obj('glow', fan(0, 0, circle(0.75 * s, 32), W(a * 0.9), W(0)))
    poly_obj('star', fan(0, 0, star(4, 0.98 * s, 0.13 * s, 0), W(a), W(a * 0.5)))
    poly_obj('star2', fan(0, 0, star(4, 0.55 * s, 0.08 * s, math.pi / 4), W(a * 0.8), W(a * 0.3)))
    render('FB_ImpactFlash', f, 128)

for f in range(16):  # parry X-clash: two blades of light crossing, a starburst ring snapping outward
    t = f / 16; clear()
    s = 0.4 + 0.6 * ease_out(min(1, t * 3)); a = 1 - t ** 1.2
    for rot in (math.pi / 4, -math.pi / 4):
        c, si = math.cos(rot), math.sin(rot)
        pts = [(0.98 * s, 0), (0, 0.07 * s), (-0.98 * s, 0), (0, -0.07 * s)]
        pts = [(x * c - y * si, x * si + y * c) for x, y in pts]
        poly_obj('x', fan(0, 0, pts, W(a), W(a * 0.6)))
    rr = 0.3 + 0.62 * ease_out(t)
    poly_obj('ring', ring(rr * 0.86, rr, 0, a * 0.9, 0, 48))
    poly_obj('core', fan(0, 0, circle(0.22 * s, 24), W(a), W(0)))
    render('FB_ParryX', f, 128)

for f in range(16):  # guard ripple: concentric rings travelling out from the hit point
    t = f / 16; clear()
    for k in range(3):
        tt = t + 0.05 - k * 0.18
        if tt <= 0: continue
        r = 0.15 + 0.8 * ease_out(min(1, tt / 0.8)); a = max(0, 1 - tt / 0.82)
        poly_obj(f'r{k}', ring(r * 0.88, r, 0, a, 0, 48))
    render('FB_GuardRipple', f, 128)

# crack decal texture: branching dark-ground cracks (white + alpha; Roblox colours them)
clear(); random.seed(11)
def crack_tris():
    tris = []
    for b in range(7):
        a = b / 7 * math.tau + random.uniform(-0.3, 0.3); p = (0.0, 0.0); w = 0.06
        for s_ in range(4):
            a += random.uniform(-0.5, 0.5); l = random.uniform(0.16, 0.24)
            q = (p[0] + math.cos(a) * l, p[1] + math.sin(a) * l)
            nx, ny = -math.sin(a) * w, math.cos(a) * w
            w2 = w * 0.72; qx, qy = -math.sin(a) * w2, math.cos(a) * w2
            pa, pb, qa, qb = (p[0] + nx, p[1] + ny), (p[0] - nx, p[1] - ny), (q[0] + qx, q[1] + qy), (q[0] - qx, q[1] - qy)
            tris += [(pa + W(1), pb + W(1), qb + W(1)), (pa + W(1), qb + W(1), qa + W(1))]
            tris += fan(q[0], q[1], circle(w2, 6), W(1), W(1))  # round joint, no gaps
            if s_ == 1:
                a2 = a + random.choice((-1, 1)) * random.uniform(0.6, 1.0)
                r_ = (q[0] + math.cos(a2) * 0.18, q[1] + math.sin(a2) * 0.18)
                mx, my = -math.sin(a2) * w * 0.6, math.cos(a2) * w * 0.6
                tris += [((q[0] + mx, q[1] + my) + W(1), (q[0] - mx, q[1] - my) + W(1), r_ + W(1))]
            p = q; w *= 0.72
    return tris
poly_obj('crack', crack_tris()); poly_obj('pit', fan(0, 0, circle(0.12, 8, 0.25), W(1), W(0.6)))
render('T_CrackDecal', 0, 256)
random.seed(7)


# ---------- lightning fork flipbook (WN2/WN3): a jagged main bolt with 2-3 branches, re-rolled every frame ----------
def bolt_tris(a, b, segs, jit, w, alpha):
    pts = [a]
    for i in range(1, segs):
        k = i / segs; d = (b[0] - a[0], b[1] - a[1]); n = (-d[1], d[0]); L = math.hypot(*n) or 1
        off = random.uniform(-jit, jit) * math.sin(k * math.pi)
        pts.append((a[0] + d[0] * k + n[0] / L * off, a[1] + d[1] * k + n[1] / L * off))
    pts.append(b); tris = []
    for p0, p1 in zip(pts, pts[1:]):
        d = (p1[0] - p0[0], p1[1] - p0[1]); L = math.hypot(*d) or 1; nx, ny = -d[1] / L * w, d[0] / L * w
        A, B, C, D = (p0[0] + nx, p0[1] + ny), (p0[0] - nx, p0[1] - ny), (p1[0] - nx, p1[1] - ny), (p1[0] + nx, p1[1] + ny)
        tris += [(A + W(alpha), B + W(alpha), C + W(alpha)), (A + W(alpha), C + W(alpha), D + W(alpha))]
    return tris, pts
random.seed(21)
for f in range(16):
    t = f / 16; clear(); a = 1 - max(0, (t - 0.55) / 0.45)
    main, pts = bolt_tris((-0.9, 0.85), (0.85, -0.85), 9, 0.22, 0.035, a)
    glow, _ = bolt_tris(pts[0], pts[-1], 1, 0, 0.0, 0)  # placeholder (no-op)
    poly_obj('bolt', main)
    for k in range(3):  # branches off random joints
        j = random.randint(2, len(pts) - 3); p0 = pts[j]
        ang = random.uniform(0, math.tau); ln = random.uniform(0.25, 0.5)
        br, _ = bolt_tris(p0, (p0[0] + math.cos(ang) * ln, p0[1] + math.sin(ang) * ln), 4, 0.08, 0.02, a * 0.85)
        poly_obj(f'br{k}', br)
    poly_obj('glow', fan(pts[len(pts) // 2][0], pts[len(pts) // 2][1], circle(0.35, 24), W(a * 0.35), W(0)))
    render('FB_LightningFork', f, 128)

# ---------- hex-cell shell texture (WN5 bubble): a tileable honeycomb, bright edges, faint cells ----------
clear(); tris = []
R = 0.16; hh = math.sqrt(3) * R
for row in range(-8, 9):
    for col in range(-8, 9):
        cx = col * 1.5 * R; cy = row * hh + (col % 2) * hh / 2
        if abs(cx) > 1.25 or abs(cy) > 1.25: continue
        outer = [(cx + math.cos(i * math.pi / 3) * R, cy + math.sin(i * math.pi / 3) * R) for i in range(6)]
        inner = [(cx + math.cos(i * math.pi / 3) * R * 0.82, cy + math.sin(i * math.pi / 3) * R * 0.82) for i in range(6)]
        tris += band(outer + [outer[0]], inner + [inner[0]], [W(1.0)] * 7, [W(0.25)] * 7)
        tris += fan(cx, cy, inner, W(0.08), W(0.18))
poly_obj('hex', tris)
cam_data.ortho_scale = 2.0
scn.render.film_transparent = True
render('T_HexShell', 0, 256)

# ---------- meshes (FBX, Y up, studs) ----------
clear()
def mesh_obj(name, verts, faces, uvs):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    uvl = me.uv_layers.new(name='UVMap')
    for poly in me.polygons:
        for li, vi in zip(poly.loop_indices, poly.vertices):
            uvl.data[li].uv = uvs[vi]
    ob = bpy.data.objects.new(name, me); scn.collection.objects.link(ob); return ob

def crescent(name, sweep_deg, r_in, r_out, n, taper=True):
    verts, uvs, faces = [], [], []
    for i in range(n + 1):
        u = i / n; a = math.radians(-sweep_deg / 2 + sweep_deg * u)
        k = math.sin(math.pi * (0.1 + 0.9 * u)) if taper else 1
        ro = r_in + (r_out - r_in) * max(k, 0.15)
        verts += [(math.cos(a) * r_in, math.sin(a) * r_in, 0), (math.cos(a) * ro, math.sin(a) * ro, 0)]
        uvs += [(u, 0.0), (u, 1.0)]
    for i in range(n):
        faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
    return mesh_obj(name, verts, faces, uvs)

def annulus(name, r_in, r_out, n, spikes=0):
    verts, uvs, faces = [], [], []
    for i in range(n + 1):
        u = i / n; a = u * math.tau
        ro = r_out * (1.35 if spikes and i % 2 == 0 else 1.0)
        verts += [(math.cos(a) * r_in, math.sin(a) * r_in, 0), (math.cos(a) * ro, math.sin(a) * ro, 0)]
        uvs += [(u, 0.0), (u, 1.0)]
    for i in range(n):
        faces.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
    return mesh_obj(name, verts, faces, uvs)

def cracks(name, branches=7):
    verts, uvs, faces = [], [], []
    def seg(p, q, w):
        d = Vector((q[0] - p[0], q[1] - p[1])); nrm = Vector((-d.y, d.x)).normalized() * w
        base = len(verts)
        for pt, side in ((p, 1), (p, -1), (q, -1), (q, 1)):
            verts.append((pt[0] + nrm.x * side * (1 if pt is p else 0.35), pt[1] + nrm.y * side * (1 if pt is p else 0.35), 0))
            uvs.append(((pt[0] + 1) / 2, (pt[1] + 1) / 2))
        faces.append((base, base + 1, base + 2, base + 3))
    for b in range(branches):
        a = b / branches * math.tau + random.uniform(-0.3, 0.3); p = (0.0, 0.0); w = 0.07
        for s in range(4):
            a += random.uniform(-0.5, 0.5); l = random.uniform(0.18, 0.3)
            q = (p[0] + math.cos(a) * l, p[1] + math.sin(a) * l); seg(p, q, w)
            if s == 1:
                a2 = a + random.choice((-1, 1)) * random.uniform(0.6, 1.0)
                seg(q, (q[0] + math.cos(a2) * 0.22, q[1] + math.sin(a2) * 0.22), w * 0.6)
            p = q; w *= 0.7
    return mesh_obj(name, verts, faces, uvs)

objs = [crescent('M_SlashCrescent', 150, 0.62, 1.0, 24), crescent('M_ImpactCrescent', 80, 0.55, 1.0, 12),
        annulus('M_ShockRing', 0.86, 1.0, 32), annulus('M_ParryStarRing', 0.7, 0.85, 24, spikes=1), cracks('M_GroundCrack')]
report = []
for ob in objs:
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    assert tris <= 300, (ob.name, tris)
    report.append(f'{ob.name}: {tris} tris')
    bpy.ops.export_scene.fbx(filepath=os.path.join(MESH, ob.name + '.fbx'), use_selection=True,
                             axis_forward='-Z', axis_up='Y', apply_unit_scale=True, global_scale=10.0,
                             mesh_smooth_type='FACE', add_leaf_bones=False, bake_anim=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, 'assets_src', 'warrior', 'blender', 'warrior_fx.blend'))
print('MESHES', '; '.join(report))

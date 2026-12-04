# Warrior armour set "Stormguard", tiers T1-T3 (ARI, 2.12.2026; style: docs/art/armor-sets-style-note.md, approved by
# MAX for Orel 2.12). Built procedurally on the in-game warrior rig (assets/char/warrior/char_warrior_rig.fbx, armature
# R15Rig, Blender front -Y, up +Z, wearer's left +X, studs, hips at 0).
#
# Every piece is a closed SHELL (outer skin, inner skin, rims) so it reads from every side on single-sided Roblox
# MeshParts. Each piece is FITTED to the body: per angle, the shell sits a fixed gap outside the furthest body vertex
# of that bone's segment (conform), so the baked outfit never pokes through at rest.
# Look = the Claude family: dark gunmetal shell, steel edge bands, the Warrior accent (storm blue) on inset bands,
# cyan glow strips at T3 only (separate trim pieces). One shared palette texture, one material per piece.
# Mount rule = the Tank's: each piece rides ONE bone rigidly; the pauldrons ride UpperTorso with the cap follow
# (ArmorCapFollow), like the Tank's ShoulderCap.
# Budget (approved): cumulative T1 <= 1,000 tris, T2 <= 2,000, T3 <= 3,000; <= 700 per piece.
import json
import math
import os

import bpy
from mathutils import Matrix, Vector

SET = 'Stormguard'
PALETTE = [  # name, linear RGB
    ('shell', (0.030, 0.032, 0.040)),      # dark gunmetal
    ('steel', (0.20, 0.22, 0.26)),         # edge bands
    ('accent', (0.045, 0.16, 0.62)),       # storm blue
    ('glow', (0.30, 0.95, 1.00)),          # cyan glow (T3 trims)
    ('leather', (0.06, 0.035, 0.022)),     # belt / straps / cape lining
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
BONES = ['LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm',
         'RightLowerArm', 'RightHand', 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg',
         'RightFoot']
GAP = 0.05          # studs outside the body
THICK = 0.07        # shell thickness

SEGS, PTS = {}, {}  # bone -> (head, tail); bone -> [(point, t)]
PIECES = {}         # name -> dict(obj, bone, tier, follow)


def rig():
    return bpy.data.objects['R15Rig']


def sample_body():
    """rest-pose body vertices, each assigned to its nearest bone segment"""
    a = rig()
    for pb in a.pose.bones:
        pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
    for n in BONES:
        b = a.data.bones[n]; SEGS[n] = (a.matrix_world @ b.head_local, a.matrix_world @ b.tail_local); PTS[n] = []
    for o in bpy.context.scene.objects:
        if o.type != 'MESH' or o.name.startswith('SG_'):
            continue
        M = o.matrix_world
        for v in o.data.vertices:
            p = M @ v.co; best = None
            for n, (h, t) in SEGS.items():
                ab = t - h; tt = max(0.0, min(1.0, (p - h).dot(ab) / ab.length_squared))
                d = (p - (h + ab * tt)).length
                if best is None or d < best[0]:
                    best = (d, n, tt)
            PTS[best[1]].append((p, best[2]))


def frame(bone):
    """axis u (head -> tail), lateral x (world +X = wearer's left), front f (world -Y; world +Z for the feet)"""
    h, t = SEGS[bone]; u = (t - h).normalized()
    x = Vector((1, 0, 0)); x = (x - u * x.dot(u)).normalized()
    f = Vector((0, -1, 0)); f = f - u * f.dot(u) - x * f.dot(x)
    if f.length < 0.3:
        f = Vector((0, 0, 1)); f = f - u * f.dot(u) - x * f.dot(x)
    return h, u, x, f.normalized(), (t - h).length


def body_r(bone, t, ang, dt=0.08, cone=24.0, bones=None):
    """furthest body point of these bones around the axis of `bone` near fraction t, within +-cone deg of ang"""
    h, u, x, f, L = frame(bone); best = 0.0
    for b in (bones or (bone,)):
        for p, _ in PTS[b]:
            q = p - h; tt = q.dot(u) / L
            if abs(tt - t) > dt:
                continue
            px, pf = q.dot(x), q.dot(f); r = math.hypot(px, pf)
            if r < 1e-4:
                continue
            da = (math.degrees(math.atan2(pf, px)) - ang + 180) % 360 - 180
            if abs(da) <= cone:
                best = max(best, r)
    return best


def smooth_ring(vals, closed, k=1):
    out = []
    n = len(vals)
    for i in range(n):
        idx = [(i + j) % n if closed else min(max(i + j, 0), n - 1) for j in range(-k, k + 1)]
        out.append(max(vals[i], sum(vals[j] for j in idx) / len(idx)))
    return out


def new_obj(name, verts, faces, cells, bone, tier, follow=False):
    me = bpy.data.meshes.new('SG_' + name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    uv = me.uv_layers.new(name='UVMap').data
    for poly, c in zip(me.polygons, cells):
        u = (c * 8 + 4) / (8 * len(PALETTE))
        for li in poly.loop_indices:
            uv[li].uv = (u, 0.5)
    me.shade_smooth()
    if hasattr(me, 'set_sharp_from_angle'):
        me.set_sharp_from_angle(angle=math.radians(48))
    me.materials.append(palette_material())
    ob = bpy.data.objects.new('SG_' + name, me); bpy.context.scene.collection.objects.link(ob)
    a = rig(); Mw = ob.matrix_world.copy()
    ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = bone; ob.matrix_world = Mw
    PIECES[name] = dict(obj=ob, bone=bone, tier=tier, follow=follow)
    return ob


def shell(rows, closed, band, thick=THICK):
    """rows: list of rings (lists of outer points, all the same length) with their inward normals implicit (towards
    the ring's own centroid); band(i) -> palette cell of the faces between row i and i+1 (outer skin). Builds
    outer + inner skins + rims. Returns verts, faces, cells."""
    n = len(rows[0]); R = len(rows); verts, faces, cells = [], [], []
    inner = []
    for row in rows:
        c = sum(row, Vector()) / n
        inner.append([p + (c - p).normalized() * thick for p in row])
    for row in rows:
        verts += row
    off = len(verts)
    for row in inner:
        verts += row
    segs = n if closed else n - 1
    for i in range(R - 1):
        for j in range(segs):
            k = (j + 1) % n
            a, b, c, d = i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j
            faces.append((a, d, c, b)); cells.append(band(i))                                  # outer (out-facing)
            faces.append((off + a, off + b, off + c, off + d)); cells.append(CELL['shell'])       # inner (in-facing)
    for i in (0, R - 1):                                                                        # top / bottom rims
        for j in range(segs):
            k = (j + 1) % n
            a, b = i * n + j, i * n + k
            fa = (a, b, off + b, off + a) if i == 0 else (a, off + a, off + b, b)
            faces.append(fa); cells.append(CELL['steel'])
    if not closed:                                                                              # side rims
        for j, flip in ((0, False), (n - 1, True)):
            for i in range(R - 1):
                a, d = i * n + j, (i + 1) * n + j
                fa = (a, d, off + d, off + a) if not flip else (a, off + a, off + d, d)
                faces.append(fa); cells.append(CELL['steel'])
    return verts, faces, cells


def tube_rows(bone, ts, angs, gap=GAP, flare=None, bones=None, dt=0.08, cone=24.0, min_r=0.15):
    h, u, x, f, L = frame(bone); rows = []
    for i, t in enumerate(ts):
        rs = [max(body_r(bone, t, a, dt=dt, cone=cone, bones=bones), min_r) for a in angs]
        rs = smooth_ring(rs, len(angs) > 0 and abs((angs[-1] - angs[0]) % 360) < 1e-6 or len(angs) * (angs[1] - angs[0]) >= 359.9)
        s = flare[i] if flare else 1.0
        c = h + u * (L * t)
        rows.append([c + (x * math.cos(math.radians(a)) + f * math.sin(math.radians(a))) * ((r + gap) * s)
                     for a, r in zip(angs, rs)])
    return rows


def ring_angs(n, a0=0.0, a1=360.0, closed=True):
    if closed:
        return [a0 + 360.0 * i / n for i in range(n)]
    return [a0 + (a1 - a0) * i / (n - 1) for i in range(n)]


def tube(name, bone, ts, tier, band, n=12, flare=None, gap=GAP, arc=None, bones=None, thick=THICK, follow=False):
    closed = arc is None
    angs = ring_angs(n) if closed else ring_angs(n, arc[0], arc[1], closed=False)
    rows = tube_rows(bone, ts, angs, gap=gap, flare=flare, bones=bones)
    v, fc, c = shell(rows, closed, band, thick)
    return new_obj(name, v, fc, c, bone, tier, follow)


def cap(name, side, tier, lats, lon_arc, n=11, gap=0.07, scale=None, band=None, reach=1.6, min_r=0.25):
    """pauldron: a conformed spherical cap over the shoulder joint, outward half; rows by latitude (deg)"""
    sb = side + 'UpperArm'; h = SEGS[sb][0]
    out = Vector((1 if side == 'Left' else -1, 0, 0)); up = Vector((0, 0, 1)); fw = Vector((0, -1, 0))
    c = h + out * 0.05 + up * 0.05
    pts = [p for b in ('UpperTorso', sb) for p, _ in PTS[b] if (p - c).length < reach]
    rows = []
    for i, lat in enumerate(lats):
        row = []
        for j in range(n):
            lon = lon_arc[0] + (lon_arc[1] - lon_arc[0]) * j / (n - 1)
            d = (out * (math.cos(math.radians(lat)) * math.cos(math.radians(lon)))
                 + fw * (math.cos(math.radians(lat)) * math.sin(math.radians(lon))) + up * math.sin(math.radians(lat)))
            best = min_r
            for p in pts:
                q = p - c; r = q.length
                if r > 1e-4 and q.dot(d) / r > math.cos(math.radians(20)):
                    best = max(best, r)
            row.append(c + d * ((best + gap) * (scale[i] if scale else 1.0)))
        rows.append(row)
    for i in range(len(rows)):           # smooth each row (open arc)
        rs = [(p - c).length for p in rows[i]]; rs2 = smooth_ring(rs, False)
        rows[i] = [c + (p - c).normalized() * r for p, r in zip(rows[i], rs2)]
    v, fc, cl = shell(rows, False, band or (lambda i: CELL['shell']))
    return new_obj(name, v, fc, cl, 'UpperTorso', tier, follow=True)


def cape(name, tier, length=2.6, cols=5, rows_n=6, width=1.05, flare=0.45, cell='accent'):
    """a two-sided cloth panel hanging from the shoulder blades (UpperTorso), flaring towards the hem"""
    hU, u, x, f, L = frame('UpperTorso')
    top_t = 0.78; back = max(body_r('UpperTorso', top_t, -90.0, dt=0.2, cone=40), 0.4) + 0.10
    half = max(body_r('UpperTorso', 0.5, 0.0, dt=0.3, cone=20), 0.5) * width
    verts, faces, cells = [], [], []
    for r in range(rows_n + 1):
        # ARI 4.12 (QUINN / MAX: "a stiff plank sticking out"): drapes now. Gathered at the shoulders, it falls close
        # down the back (the hem only 0.14 out, was 0.30), wraps the back's curve, and opens into soft vertical folds
        # that deepen toward the hem.
        s = r / rows_n; w = half * (0.82 + flare * s)
        z = hU.z + L * top_t - length * s
        yb = hU.y + back + 0.14 * s * s
        for c in range(cols + 1):
            xc = -w + 2 * w * c / cols
            fold = 0.07 * (0.25 + s) * math.sin(math.pi * 4 * c / cols)
            hem = 0.10 * s * s * math.cos(math.pi * xc / w)              # the middle hangs a little lower
            verts.append(Vector((xc, yb + 0.06 * math.cos(math.pi * (xc / w)) + fold, z - hem)))
    W = cols + 1
    n0 = len(verts)
    verts += [v + Vector((0, -0.025, 0)) for v in verts]     # the lining sits 0.025 nearer the body (no z-fight)
    for r in range(rows_n):
        for c in range(cols):
            a, b, cc, d = r * W + c, r * W + c + 1, (r + 1) * W + c + 1, (r + 1) * W + c
            faces.append((a, d, cc, b)); cells.append(CELL[cell])         # outer (back side) faces +Y
            faces.append((n0 + a, n0 + b, n0 + cc, n0 + d)); cells.append(CELL['leather'])   # lining faces the body
    return new_obj(name, verts, faces, cells, 'UpperTorso', tier)


def banded(seq):
    return lambda i: CELL[seq[min(i, len(seq) - 1)]]


# ------------------------------------------------------------------ the set
def build_set():
    for side in ('Left', 'Right'):
        s = side[0]
        # T1 -------------------------------------------------------------
        tube(f'Bracer_{s}', side + 'LowerArm', [0.42, 0.52, 0.80, 0.94], 1,
             banded(['steel', 'accent', 'steel']), n=10, flare=[1.0, 1.0, 1.04, 1.10])
        # QUINN in game 5.12: the boots rode at the ankle / shin (box ~0.8 over the floor): they now run on down to
        # the sole (two rings past the ankle, widening over the foot)
        tube(f'Boot_{s}', side + 'LowerLeg', [0.66, 0.72, 0.86, 1.0, 1.12, 1.25], 1,
             banded(['steel', 'shell', 'shell', 'shell', 'steel']), n=10, flare=[1.14, 1.06, 1.0, 1.0, 1.10, 1.22],
             bones=(side + 'LowerLeg', side + 'Foot'))
        # T2 -------------------------------------------------------------
        cap(f'Pauldron_{s}', side, 2, lats=[78, 55, 30, 5, -22], lon_arc=(-80, 80), n=11,
            scale=[1.0, 1.0, 1.02, 1.05, 1.12], band=banded(['accent', 'shell', 'steel', 'shell']))
        tube(f'Greave_{s}', side + 'LowerLeg', [0.14, 0.26, 0.46, 0.62], 2,
             banded(['steel', 'accent', 'shell']), n=9, arc=(20, 160), gap=GAP + 0.01)
        # T3 -------------------------------------------------------------
        arc = (-25, 125) if side == 'Left' else (55, 205)
        tube(f'Tasset_{s}', side + 'UpperLeg', [0.02, 0.18, 0.36], 3,
             banded(['steel', 'accent']), n=8, arc=arc, flare=[1.0, 1.03, 1.07], gap=0.06)
        tube(f'Sleeve_{s}', side + 'UpperArm', [0.38, 0.55, 0.76], 3,
             banded(['shell', 'accent']), n=10, gap=0.04)
        tube(f'BracerGlow_{s}', side + 'LowerArm', [0.60, 0.64], 3, banded(['glow']), n=12, gap=GAP + 0.03,
             thick=0.025)
    # T1 torso
    tube('Belt', 'LowerTorso', [0.52, 0.62, 0.80, 0.90], 1, banded(['steel', 'leather', 'steel']), n=14,
         bones=('LowerTorso', 'UpperTorso'))
    # T2 torso: front plate, from the belt to the collarbones, wrapping the sides
    tube('Chest', 'UpperTorso', [0.04, 0.20, 0.42, 0.62, 0.80], 2,
         banded(['steel', 'shell', 'accent', 'shell']), n=13, arc=(-10, 190), gap=GAP + 0.02,
         flare=[1.0, 1.0, 1.0, 1.0, 0.97], bones=('UpperTorso',))
    # T3 torso
    cape('Cape', 3, length=2.8, cols=8, rows_n=7)
    tube('ChestGlow', 'UpperTorso', [0.60, 0.635], 3, banded(['glow']), n=13, arc=(-5, 185), gap=GAP + 0.10,
         thick=0.025, bones=('UpperTorso',))


ITEMS = {   # swap units for ArmorSetConfig (one item = pieces worn together) -> tier
    'Bracers': (1, ['Bracer_L', 'Bracer_R']), 'Boots': (1, ['Boot_L', 'Boot_R']), 'Belt': (1, ['Belt']),
    'Pauldrons': (2, ['Pauldron_L', 'Pauldron_R']), 'Chest': (2, ['Chest']), 'Greaves': (2, ['Greave_L', 'Greave_R']),
    'Tassets': (3, ['Tasset_L', 'Tasset_R']), 'Sleeves': (3, ['Sleeve_L', 'Sleeve_R']), 'Cape': (3, ['Cape']),
    'Glow': (3, ['BracerGlow_L', 'BracerGlow_R', 'ChestGlow']),
}


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def budget():
    per = {n: tris(d['obj']) for n, d in PIECES.items()}
    cum = {t: sum(v for n, v in per.items() if PIECES[n]['tier'] <= t) for t in (1, 2, 3)}
    return per, cum


# ------------------------------------------------------------------ palette + export (the Tank's REV D3 format)
_PAL_IMG = []


def lin2srgb(c):
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def palette_material():
    m = bpy.data.materials.get(f'Set_{SET}_Mat')
    if m:
        return m
    W, H = 8 * len(PALETTE), 8
    img = bpy.data.images.new(f'Set_{SET}_palette', W, H, alpha=False); px = []
    for y in range(H):
        for i, (_, col) in enumerate(PALETTE):
            for x in range(8):
                px += [lin2srgb(col[0]), lin2srgb(col[1]), lin2srgb(col[2]), 1.0]
    img.pixels = px; _PAL_IMG.append(img)
    m = bpy.data.materials.new(f'Set_{SET}_Mat'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img; tex.interpolation = 'Closest'
    bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); out = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(tex.outputs['Color'], bs.inputs['Base Color']); nt.links.new(bs.outputs[0], out.inputs[0])
    m.diffuse_color = (0.15, 0.2, 0.4, 1)
    return m


def to_roblox(v):
    return [round(-v.x, 4), round(v.z, 4), round(v.y, 4)]


JOINT = {'Bracer': 'LowerArm', 'BracerGlow': 'LowerArm', 'Boot': 'LowerLeg', 'Greave': 'LowerLeg',
         'Tasset': 'UpperLeg', 'Sleeve': 'UpperArm', 'Pauldron': 'UpperArm'}


def export_set(out_dir):
    """one FBX per item (L/R pieces as separate meshes in it), origin of each piece at its joint (the bone head),
    rig space; palette PNG; mounts JSON (bone, pivot, cap follow, tier, tris)"""
    os.makedirs(out_dir, exist_ok=True)
    img = _PAL_IMG[0]; img.filepath_raw = os.path.join(out_dir, f'Set_{SET}_palette.png'); img.file_format = 'PNG'
    img.save()
    a = rig(); meta = {}; files = []
    win = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
    for item, (tier, names) in ITEMS.items():
        objs = []
        for n in names:
            d = PIECES[n]; src = d['obj']; base = n.split('_')[0]
            side = 'Left' if n.endswith('_L') else ('Right' if n.endswith('_R') else '')
            jb = (side + JOINT[base]) if base in JOINT else d['bone']
            J = a.matrix_world @ a.data.bones[jb].head_local
            me = src.data.copy(); me.transform(Matrix.Translation(-J) @ src.matrix_world)
            ob = bpy.data.objects.new(f'Set_{SET}_{n}', me); ob.location = J
            bpy.context.scene.collection.objects.link(ob); objs.append(ob)
            meta[n] = dict(item=item, tier=tier, mount_bone=d['bone'], joint_bone=jb, pivot_rig_roblox=to_roblox(J),
                           cap_follow=bool(d['follow']), tris=tris(src))
        path = os.path.join(out_dir, f'Set_{SET}_{item}.fbx')
        for o in bpy.context.scene.objects:
            o.select_set(o in objs)
        old = os.getcwd(); os.chdir('C:\\')
        try:
            kw = dict(filepath=path, use_selection=True, object_types={'MESH'}, global_scale=1.0, apply_unit_scale=True,
                      apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y', bake_space_transform=False,
                      mesh_smooth_type='OFF', use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False,
                      path_mode='STRIP', embed_textures=False)
            if win:
                with bpy.context.temp_override(window=win, selected_objects=objs, active_object=objs[0]):
                    bpy.ops.export_scene.fbx(**kw)
            else:
                bpy.ops.export_scene.fbx(**kw)
        finally:
            os.chdir(old)
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
        files.append(os.path.basename(path))
    per, cum = budget()
    doc = dict(set=SET, version='first pass (2.12.2026)', rig='assets/char/warrior/char_warrior_rig.fbx',
               frame='Roblox/FBX: Y up, front -Z, wearer-left -X, studs; rig space = warrior rig at rest, hips at 0,0,0',
               texture=f'Set_{SET}_palette.png (one shared palette, one material per piece; the glow cell is the T3 '
                       'trims - real glow = Neon / VFX at runtime)',
               mount_rule='as the Tank Claude set (ArmorSetConfig): rigid per bone; pieces with cap_follow ride '
                          'UpperTorso with the ArmorCapFollow rule, pivot = the UpperArm head',
               tiers={t: sorted(i for i, (tt, _) in ITEMS.items() if tt <= t) for t in (1, 2, 3)},
               tris_cumulative=cum, pieces=meta,
               rig_bone_heads_roblox={b.name: to_roblox(a.matrix_world @ b.head_local) for b in a.data.bones
                                      if b.name not in ('Root', 'HumanoidRootNode')})
    json.dump(doc, open(os.path.join(out_dir, f'Set_{SET}_mounts.json'), 'w', encoding='utf-8'), indent=1)
    return files, cum


# ------------------------------------------------------------------ checks
def poke_check():
    """% of each piece's OUTER vertices that are inside the body's local radius at rest (conform should give ~0)"""
    res = {}
    for n, d in PIECES.items():
        if n == 'Cape':
            continue
        ob = d['obj']; M = ob.matrix_world; vs = [M @ v.co for v in ob.data.vertices]
        outer = vs[:len(vs) // 2]; bone = d['bone'] if not d['follow'] else n.split('_')[0]
        bone = d['bone'] if not d['follow'] else (('Left' if n.endswith('_L') else 'Right') + 'UpperArm')
        h, u, x, f, L = frame(bone); inside = 0
        for p in outer:
            q = p - h; t = q.dot(u) / L
            ang = math.degrees(math.atan2(q.dot(f), q.dot(x))); r = math.hypot(q.dot(x), q.dot(f))
            if r < body_r(bone, t, ang, dt=0.04, cone=10):
                inside += 1
        res[n] = round(100.0 * inside / max(len(outer), 1), 1)
    return res

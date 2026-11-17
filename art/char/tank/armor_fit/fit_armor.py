# Isolated FIT TEST of NOVA's candidate tank armour set (art-inbox, untracked) on the current tank rig
# (assets/char/tank/char_tank_rig.fbx, main b919d20). Preview only: no export, no Roblox import, body mesh untouched.
# Each armour REGION stays a SEPARATE object group (interchangeable pieces), parented rigidly to one bone:
#   Chest(+belt), Back -> UpperTorso | Hip_L/R -> LowerTorso | Thigh -> UpperLeg | Knee, Shin -> LowerLeg | Boot -> Foot
#   Shoulder -> UpperArm | Forearm -> LowerArm         (L/R = the wearer's own sides; wearer's left = +X, front = -Y)
# Fit = one similarity transform per region: the source segment (estimated from the set's own region boxes, since the
# set has no skeleton) is mapped onto our bone: rotate source axis -> bone axis, uniform set scale S, a per-region GIRTH
# factor so the shell clears the tank's (bulky) limb/torso cross-section, translate to the matching point on the bone.
# Usage in Blender (MCP): ROOT = <worktree>; exec(open(ROOT + r'\art\char\tank\armor_fit\fit_armor.py').read())
#   then setup() -> measure() -> fit() -> parent() -> report(); poses via pose(name).
import math
import bpy
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree

ROOT = globals().get('ROOT', r"C:\Orel claude\roblox-game-ari-tank-armor")
RIG_FBX = ROOT + r"\assets\char\tank\char_tank_rig.fbx"
ARMOR_GLB = r"C:\Orel claude\roblox-game\art-inbox\tank-armor-set\CANDIDATE-TankArmorSet-ARMOR-ONLY-2026-11-17.glb"

REGION_BONE = {
    'Chest': 'UpperTorso', 'Back': 'UpperTorso',
    'Hip_L': 'LowerTorso', 'Hip_R': 'LowerTorso',
    'Thigh_L': 'LeftUpperLeg', 'Thigh_R': 'RightUpperLeg',
    'Knee_L': 'LeftLowerLeg', 'Knee_R': 'RightLowerLeg',
    'Shin_L': 'LeftLowerLeg', 'Shin_R': 'RightLowerLeg',
    'Boot_L': 'LeftFoot', 'Boot_R': 'RightFoot',
    'Shoulder_L': 'LeftUpperArm', 'Shoulder_R': 'RightUpperArm',
    'Forearm_L': 'LeftLowerArm', 'Forearm_R': 'RightLowerArm',
}


def region_objs():
    return {n: bpy.data.objects[n] for n in REGION_BONE if n in bpy.data.objects}


def world_pts(root):
    pts = []
    for o in [root] + list(root.children_recursive):
        if o.type == 'MESH':
            M = o.matrix_world; pts += [M @ v.co for v in o.data.vertices]
    return pts


def box(pts):
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def setup():
    bpy.ops.wm.read_homefile(use_empty=True)
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win):
        bpy.ops.import_scene.fbx(filepath=RIG_FBX, axis_forward='Z', axis_up='Y')
    before = set(bpy.data.objects)
    with bpy.context.temp_override(window=win):
        bpy.ops.import_scene.gltf(filepath=ARMOR_GLB)
    for o in bpy.data.objects:
        if o not in before:
            o['armor_candidate'] = True
    return {'regions': sorted(region_objs())}


# ---------------------------------------------------------------- fit
S = 2.2   # set scale: the set's neck-to-hip span 0.968 (chest top 2.08 -> hip joint 1.112) onto ours 2.128 (neck) -> 0.0
# source joints, estimated from the set's region boxes (no skeleton in the file); wearer's left = +X
SRC = dict(hip_c=Vector((0, 0, 1.112)), sh=Vector((0.48, 0, 1.84)), el=Vector((0.61, 0, 1.42)), wr=Vector((0.61, 0, 1.113)),
           hip=Vector((0.20, 0, 1.112)), knee=Vector((0.216, -0.10, 0.656)), ank=Vector((0.216, 0, 0.215)), sole=0.06)


def mirror(v, side):
    return Vector((v.x * side, v.y, v.z))


def bone_pts(rig, name):
    b = rig.data.bones[name]; M = rig.matrix_world
    return M @ b.head_local, M @ b.tail_local


def frames(rig, region):
    """(source origin, source axis, target origin, target axis, along-axis scale)"""
    side = 1 if region.endswith('_L') else -1
    base = region.split('_')[0]
    if base in ('Chest', 'Back', 'Hip'):
        return SRC['hip_c'], Vector((0, 0, 1)), Vector((0, 0, 0)), Vector((0, 0, 1)), S
    if base == 'Shoulder':
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}UpperArm")
        return mirror(SRC['sh'], side), (mirror(SRC['el'], side) - mirror(SRC['sh'], side)).normalized(), h, (t - h).normalized(), S
    if base == 'Forearm':
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}LowerArm")
        return mirror(SRC['el'], side), (mirror(SRC['wr'], side) - mirror(SRC['el'], side)).normalized(), h, (t - h).normalized(), S
    if base == 'Thigh':
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}UpperLeg")
        return mirror(SRC['hip'], side), (mirror(SRC['knee'], side) - mirror(SRC['hip'], side)).normalized(), h, (t - h).normalized(), S
    if base == 'Knee':
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}LowerLeg")
        return mirror(SRC['knee'], side), (mirror(SRC['ank'], side) - mirror(SRC['knee'], side)).normalized(), h, (t - h).normalized(), S
    if base == 'Shin':   # anchored at the ankle so it meets the boot (our shin is longer than the set's)
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}LowerLeg")
        return mirror(SRC['ank'], side), (mirror(SRC['ank'], side) - mirror(SRC['knee'], side)).normalized(), t, (t - h).normalized(), S
    if base == 'Boot':   # upright, sole on our floor
        h, t = bone_pts(rig, f"{'Left' if side > 0 else 'Right'}Foot")
        floor = -2.76
        along = (h.z - floor) / (SRC['ank'].z - SRC['sole'])
        return mirror(SRC['ank'], side), Vector((0, 0, -1)), h, Vector((0, 0, -1)), along
    raise KeyError(region)


def region_matrix(rig, region, kx=1.0, ky=None, y_off=0.0):
    """scale along the segment axis = along; across it = S*kx (x-ish) and S*ky (depth)"""
    o_s, a_s, o_t, a_t, along = frames(rig, region)
    ky = kx if ky is None else ky
    R = a_s.rotation_difference(a_t).to_matrix().to_4x4()
    # scale in the source segment frame: axis a_s gets `along`, the two perpendicular axes get S*kx / S*ky
    z = a_s.normalized(); y = Vector((0, 1, 0)); y = (y - z * y.dot(z)).normalized() if abs(z.dot(Vector((0, 1, 0)))) < 0.95 else Vector((1, 0, 0))
    x = y.cross(z)
    B = Matrix((x, y, z)).transposed().to_4x4()          # columns = source frame axes
    Sm = Matrix.Diagonal((S * kx, S * ky, along, 1.0))
    return Matrix.Translation(o_t + Vector((0, y_off, 0))) @ R @ B @ Sm @ B.inverted() @ Matrix.Translation(-o_s)


def body_bvh(posed=True):
    body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg); me = ev.to_mesh()
    verts = [ev.matrix_world @ v.co for v in me.vertices]; polys = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys)


def inside_stats(bvh, pts, step=1):
    """fraction of points inside the body (nearest-face normal test) and the deepest penetration (m)"""
    n_in = 0; deep = 0.0; n = 0
    for p in pts[::step]:
        hit = bvh.find_nearest(p)
        if hit[0] is None:
            continue
        n += 1
        loc, nrm, _, dist = hit
        if (p - loc).dot(nrm) < 0:
            n_in += 1; deep = max(deep, dist)
    return (n_in / max(1, n)), deep


def src_points(root):
    """the region's points in SOURCE space (the import's world space, saved once)"""
    key = 'src_pts'
    if key not in root:
        root[key] = [tuple(p) for p in world_pts(root)]
    return [Vector(p) for p in root[key]]


def place(region, Mx):
    root = bpy.data.objects[region]
    if 'src_world' not in root:
        root['src_world'] = [list(r) for r in root.matrix_world]
    W0 = Matrix([list(r) for r in root['src_world']])
    root.matrix_world = Mx @ W0


def fit(max_k=1.9, target_in=0.02):
    rig = bpy.data.objects['R15Rig']; regs = region_objs(); bvh = body_bvh(); out = {}
    for name in sorted(regs):
        root = regs[name]; P0 = src_points(root)
        torso = name.split('_')[0] in ('Chest', 'Back', 'Hip')
        best = None
        if torso:
            # width and depth separately; depth centred on our torso's (front -0.69, back +0.93) middle
            for kx in [1.0 + 0.05 * i for i in range(0, 17)]:
                for ky in [1.0 + 0.05 * i for i in range(0, 13)]:
                    Mx = region_matrix(rig, name, kx, ky, y_off=0.12)
                    fr, deep = inside_stats(bvh, [Mx @ p for p in P0], step=3)
                    if fr <= target_in:
                        best = (kx, ky, fr, deep); break
                if best:
                    break
            if not best:
                best = (1.8, 1.6) + inside_stats(bvh, [region_matrix(rig, name, 1.8, 1.6, 0.12) @ p for p in P0], 3)
            Mx = region_matrix(rig, name, best[0], best[1], y_off=0.12)
        else:
            k = 1.0
            while True:
                Mx = region_matrix(rig, name, k)
                fr, deep = inside_stats(bvh, [Mx @ p for p in P0], step=2)
                if fr <= target_in or k >= max_k:
                    break
                k = round(k + 0.05, 2)
            best = (k, k, fr, deep)
        place(name, Mx)
        out[name] = dict(bone=REGION_BONE[name], k_width=round(best[0], 2), k_depth=round(best[1], 2), inside=round(best[2], 3), deepest_m=round(best[3], 3))
    return out


# ---------------------------------------------------------------- renders
VIEWS = {'front': Vector((0, -1, 0.08)), 'back': Vector((0, 1, 0.08)), 'left': Vector((1, 0, 0.08)), 'right': Vector((-1, 0, 0.08)),
         'q34': Vector((0.7, -0.7, 0.25))}


def render_setup():
    sc = bpy.context.scene
    if 'FitCam' in bpy.data.objects:
        return sc
    w = bpy.data.worlds.new('FitWorld'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.62, 0.63, 0.68, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.9
    sun = bpy.data.objects.new('FitSun', bpy.data.lights.new('FitSun', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 3.2; sun.rotation_euler = (math.radians(48), 0, math.radians(-28))
    cam = bpy.data.objects.new('FitCam', bpy.data.cameras.new('FitCam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 6.6
    r = sc.render; r.engine = 'BLENDER_EEVEE'; sc.view_settings.view_transform = 'Standard'
    r.resolution_x, r.resolution_y = 560, 760; sc.eevee.taa_render_samples = 24
    r.image_settings.media_type = 'IMAGE'; r.image_settings.file_format = 'PNG'
    rig = bpy.data.objects['R15Rig']; rig.hide_render = True
    return sc


def render_view(path, view, centre=Vector((0, 0, 0.1)), ortho=6.6, hide_armor=False):
    sc = render_setup(); cam = bpy.data.objects['FitCam']; cam.data.ortho_scale = ortho
    d = VIEWS[view].normalized(); cam.location = centre + d * 12
    cam.rotation_euler = (centre - cam.location).to_track_quat('-Z', 'Y').to_euler()
    arm = [o for o in bpy.data.objects if o.get('armor_candidate')]
    for o in arm:
        o.hide_render = hide_armor
    sc.render.filepath = path
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win, scene=sc):
        bpy.ops.render.render(write_still=True)
    for o in arm:
        o.hide_render = False
    return path


# ---------------------------------------------------------------- snug fit (try 2)
# Try 1 (fit(): grow each piece until <2% of it is inside the body) maxed out at 1.6-1.9x girth: the Tripo body
# already carries full baked armour (pauldrons, chest plate, bracers, greaves), so a clearance-driven fit balloons.
# fit_snug(): each piece's girth matches the tank's MEDIAN cross-section (x CLEAR), i.e. the set sits where the
# body's own surface is; remaining overlap with the baked plates is measured and reported, not hidden.
CLEAR = 1.08


def radial(points, o, a):
    a = a.normalized()
    return sorted((((p - o) - a * (p - o).dot(a)).length) for p in points)


def body_radius(bone, q=0.5):
    rig = bpy.data.objects['R15Rig']; body = bpy.data.objects['TankBody']; M = body.matrix_world
    h, t = bone_pts(rig, bone); d = (t - h); L = d.length; d = d / L
    names = {g.index: g.name for g in body.vertex_groups}; rs = []
    for v in body.data.vertices:
        if not v.groups:
            continue
        g = max(v.groups, key=lambda g: g.weight)
        if names.get(g.group) != bone or g.weight < 0.6:
            continue
        p = M @ v.co; u = (p - h).dot(d) / L
        if 0.15 < u < 0.85:
            rs.append(((p - h) - d * (p - h).dot(d)).length)
    rs.sort()
    return rs[int(len(rs) * q)] if rs else None


def fit_snug():
    rig = bpy.data.objects['R15Rig']; regs = region_objs(); bvh = body_bvh(); out = {}
    for name in sorted(regs):
        root = regs[name]; P0 = src_points(root)
        base = name.split('_')[0]
        if base in ('Chest', 'Back', 'Hip'):
            # chest level of our torso: half-width 1.05-1.09, front -0.69, back +0.93 (measured slabs z 1.0-1.8)
            Pk = [region_matrix(rig, name, 1.0, 1.0, 0.0) @ p for p in P0]
            hx = max(abs(p.x) for p in Pk); ymin = min(p.y for p in Pk); ymax = max(p.y for p in Pk)
            if base == 'Hip':
                kx, ky, yo = 1.0, 1.15, 0.0
            else:
                kx = min(1.45, CLEAR * 1.05 / hx) if base == 'Chest' else min(1.45, CLEAR * 0.95 / hx)
                depth_src = ymax - ymin; depth_body = 0.69 + 0.93
                ky = min(1.45, CLEAR * depth_body / depth_src) if base == 'Chest' else 1.25
                yo = 0.12 if base == 'Chest' else 0.25
            Mx = region_matrix(rig, name, kx, ky, y_off=yo)
        else:
            o_s, a_s, o_t, a_t, along = frames(rig, name)
            M1 = region_matrix(rig, name, 1.0)
            r_src = radial([M1 @ p for p in P0], o_t, a_t)
            r_src_med = r_src[len(r_src) // 2]
            # pieces that sit over baked plates on the Tripo body (pauldrons, bracers, knee guards, boots) are sized to
            # the body's 80th-percentile radius so they cover them; the others to the median
            q = 0.8 if base in ('Shoulder', 'Forearm', 'Knee', 'Boot') else 0.5
            br = body_radius(REGION_BONE[name], q) or r_src_med
            kx = max(0.9, min(1.7, CLEAR * br / max(r_src_med, 1e-6)))
            ky = kx
            Mx = region_matrix(rig, name, kx)
        place(name, Mx)
        fr, deep = inside_stats(bvh, [Mx @ p for p in P0], step=2)
        out[name] = dict(bone=REGION_BONE[name], k_width=round(kx, 2), k_depth=round(ky, 2), inside=round(fr, 3), deepest_m=round(deep, 3))
    return out


# ---------------------------------------------------------------- parent, poses, maces, report
POSES = {   # (bone, world axis, degrees), same convention and the same 3 test poses as rig_r15.py, plus crouch
    'rest': [],
    'arms_up': [('LeftUpperArm', (0, 1, 0), -120), ('RightUpperArm', (0, 1, 0), 120),
                ('LeftLowerArm', (0, 1, 0), -20), ('RightLowerArm', (0, 1, 0), 20)],
    'stride': [('LeftUpperLeg', (1, 0, 0), 35), ('LeftLowerLeg', (1, 0, 0), -45), ('RightUpperLeg', (1, 0, 0), -30),
               ('RightLowerLeg', (1, 0, 0), -15), ('LeftUpperArm', (1, 0, 0), -30), ('RightUpperArm', (1, 0, 0), 30),
               ('LowerTorso', (0, 0, 1), 8)],
    'crouch': [('LeftUpperLeg', (1, 0, 0), 75), ('RightUpperLeg', (1, 0, 0), 75), ('LeftLowerLeg', (1, 0, 0), -110),
               ('RightLowerLeg', (1, 0, 0), -110), ('LeftFoot', (1, 0, 0), 35), ('RightFoot', (1, 0, 0), 35),
               ('UpperTorso', (1, 0, 0), 20), ('LeftUpperArm', (1, 0, 0), 35), ('RightUpperArm', (1, 0, 0), 35)],
}


def wrot(rig, name, axis, deg):
    R = rig.data.bones[name].matrix_local.to_quaternion()
    return R.inverted() @ Quaternion(Vector(axis), math.radians(deg)) @ R


def pose(name):
    rig = bpy.data.objects['R15Rig']; rig.location = (0, 0, 0)
    for b in rig.pose.bones:
        b.rotation_mode = 'QUATERNION'; b.rotation_quaternion = (1, 0, 0, 0)
    for bn, ax, deg in POSES[name]:
        pb = rig.pose.bones[bn]
        pb.rotation_quaternion = wrot(rig, bn, ax, deg) @ pb.rotation_quaternion
    bpy.context.view_layer.update()
    if name == 'crouch':   # drop the rig so the lowest foot point is back on the floor
        body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
        me = ev.to_mesh(); zmin = min((ev.matrix_world @ v.co).z for v in me.vertices); ev.to_mesh_clear()
        rig.location.z = -2.76 - zmin; bpy.context.view_layer.update()


def parent_regions():
    """each region group becomes a child of its bone (rigid), world transform kept; the body mesh is untouched"""
    rig = bpy.data.objects['R15Rig']; pose('rest'); out = {}
    for name, root in region_objs().items():
        W = root.matrix_world.copy()
        root.parent = rig; root.parent_type = 'BONE'; root.parent_bone = REGION_BONE[name]
        bpy.context.view_layer.update()
        root.matrix_world = W
        out[name] = REGION_BONE[name]
    bpy.context.view_layer.update()
    return out


def mace_proxies():
    """two crossed proxy maces on the back from ModelSwapConfig (UpperTorso offsets, Roblox X right / Y up / +Z back
    -> Blender x = -X, y = +Z, z = +Y; mace pivot at the grip, pommel -0.82, head top +2.96 at Scale 0.8)"""
    if 'MaceProxyR' in bpy.data.objects:
        return
    rig = bpy.data.objects['R15Rig']; h, t = bone_pts(rig, 'UpperTorso'); c = (h + t) / 2
    m = bpy.data.materials.new('M_MaceProxy'); m.diffuse_color = (0.75, 0.2, 0.2, 1); m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.75, 0.15, 0.15, 1)
    for nm, off, rz in (('MaceProxyR', (-0.63, -0.6, 0.9), -45), ('MaceProxyL', (0.63, -0.6, 1.3), 45)):
        grip = c + Vector((-off[0], off[2], off[1]))
        up = Vector((0, 0, 1)); a = math.radians(rz)
        d = Vector((-(-math.sin(a)), 0, math.cos(a)))   # Roblox rot about Z (= Blender +Y) applied to +Y up, x flipped
        bpy.ops.mesh.primitive_cylinder_add(radius=0.09, depth=3.78, location=grip + d * ((2.96 - 0.82) / 2))
        hft = bpy.context.active_object; hft.name = nm; hft.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, location=grip + d * 2.55)
        ball = bpy.context.active_object; ball.name = nm + 'Head'
        for o in (hft, ball):
            o.data.materials.append(m); o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = 'UpperTorso'
            W = o.matrix_world.copy(); bpy.context.view_layer.update(); o.matrix_world = W
            o['mace_proxy'] = True


def pose_stats(name):
    pose(name); bvh = body_bvh(); out = {}
    for rn, root in region_objs().items():
        fr, deep = inside_stats(bvh, world_pts(root), step=2); out[rn] = (round(fr, 3), round(deep, 3))
    # armour-vs-armour: pieces of neighbouring regions interpenetrating (shoulder<->chest, thigh<->hip, knee<->thigh)
    return out


def mace_clearance():
    pose('rest'); dg = bpy.context.evaluated_depsgraph_get()
    back = bpy.data.objects['Back']; pts = world_pts(back) + world_pts(bpy.data.objects['Chest'])
    out = {}
    for nm in ('MaceProxyR', 'MaceProxyL'):
        o = bpy.data.objects[nm]; M = o.matrix_world; a = (M.to_3x3() @ Vector((0, 0, 1))).normalized(); c = M.translation
        dmin = min((((p - c) - a * (p - c).dot(a)).length - 0.09) for p in pts if abs((p - c).dot(a)) < 1.9)
        out[nm] = round(dmin, 3)
    return out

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
    arm = [o for o in bpy.data.objects if o.get('armor_candidate') and not o.get('dropped_revC')]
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
    if 'update_cap_pivots' in globals():
        update_cap_pivots()
    if name == 'crouch':   # drop the rig so the lowest foot point is back on the floor
        body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
        me = ev.to_mesh(); zmin = min((ev.matrix_world @ v.co).z for v in me.vertices); ev.to_mesh_clear()
        rig.location.z = -2.76 - zmin; bpy.context.view_layer.update()
        if 'update_cap_pivots' in globals():
            update_cap_pivots()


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


# ================================================================ REV B (Orel 17.11 20:53): overlay over the
# original body, refined so the baked armour does not poke through; two-part shoulders; real Storm Maces.
import colorsys
import os

WIP = ROOT + r"\art\char\tank\armor_fit\wip"
MASK_RES = (240, 330)
MASK_VIEWS = ('front', 'back', 'left', 'right')
POSE_SET = ('rest', 'arms_up', 'stride', 'crouch')


def _flat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    em = nt.nodes.new('ShaderNodeEmission'); em.inputs['Color'].default_value = (*rgb, 1); em.inputs['Strength'].default_value = 1.0
    out = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(em.outputs[0], out.inputs[0])
    return m


def mask_regions():
    regs = region_objs()
    for n in ('ShoulderCap_L', 'ShoulderCap_R'):
        if n in bpy.data.objects:
            regs[n] = bpy.data.objects[n]
    return regs


def region_colours(names):
    names = sorted(names); out = {}
    for i, n in enumerate(names):
        r, g, b = colorsys.hsv_to_rgb(i / len(names), 1.0, 1.0)
        out[n] = (round(r, 3), round(g, 3), round(b, 3))
    return out


class MaskMode:
    """swap every material for flat emission IDs (body white, each region its own hue), restore on exit"""
    def __enter__(self):
        sc = bpy.context.scene; self.saved = {}; self.cols = region_colours(mask_regions())
        self.rs = (sc.render.resolution_x, sc.render.resolution_y, sc.eevee.taa_render_samples, sc.render.filter_size,
                   sc.view_settings.view_transform, sc.view_settings.look, sc.world.node_tree.nodes['Background'].inputs[1].default_value,
                   sc.render.use_compositing)
        sc.render.resolution_x, sc.render.resolution_y = MASK_RES; sc.eevee.taa_render_samples = 1; sc.render.filter_size = 0.0
        sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
        sc.world.node_tree.nodes['Background'].inputs[1].default_value = 0.0; sc.render.use_compositing = False
        def swap(o, mat):
            if o.type == 'MESH':
                self.saved[o.name] = [s.material for s in o.material_slots]
                for s in o.material_slots:
                    s.material = mat
        swap(bpy.data.objects['TankBody'], _flat('MASK_body', (1, 1, 1)))
        ign = _flat('MASK_ignore', (0, 0, 0)); self.idx = {}
        pose('rest')
        for n, root in mask_regions().items():
            mat = _flat(f'MASK_{n}', self.cols[n])
            mat.use_backface_culling = True   # count only armour surface FACING the camera (a front plate seen from
                                              # behind is legitimately hidden by the body, not a poke-through)
            o_ax, a_ax = region_axis(n if not n.startswith('ShoulderCap') else n.replace('Cap', '')); a_ax = a_ax.normalized()
            for o in [root] + list(root.children_recursive):
                if o.type == 'MESH' and o.name not in self.saved:
                    swap(o, mat)
                    # inner walls of thick plates (normal toward the limb axis) render as 'ignore': seen from the
                    # far side they face the camera but are inside the armour, not visible surface
                    me = o.data; self.idx[o.name] = [p.material_index for p in me.polygons]
                    me.materials.append(ign); k = len(me.materials) - 1; W = o.matrix_world; N3 = W.to_3x3()
                    for p in me.polygons:
                        c = W @ p.center; t = (c - o_ax).dot(a_ax); rv = c - (o_ax + a_ax * t)
                        if rv.length > 1e-4 and (N3 @ p.normal).normalized().dot(rv.normalized()) < -0.2:
                            p.material_index = k
        for o in bpy.data.objects:
            if o.get('mace_proxy') or o.get('mace_real'):
                self.saved.setdefault('__hidden__', []).append((o.name, o.hide_render)); o.hide_render = True
        bpy.data.objects['FitSun'].hide_render = True
        return self

    def __exit__(self, *a):
        sc = bpy.context.scene
        for n, mats in self.saved.items():
            if n == '__hidden__':
                for on, h in mats:
                    bpy.data.objects[on].hide_render = h
                continue
            o = bpy.data.objects[n]
            if n in self.idx:
                o.data.materials.pop(index=len(o.data.materials) - 1)
                for p, i in zip(o.data.polygons, self.idx[n]):
                    p.material_index = i
            for s, m in zip(o.material_slots, mats):
                s.material = m
        (sc.render.resolution_x, sc.render.resolution_y, sc.eevee.taa_render_samples, sc.render.filter_size, sc.view_settings.view_transform,
         sc.view_settings.look, sc.world.node_tree.nodes['Background'].inputs[1].default_value, sc.render.use_compositing) = self.rs
        bpy.data.objects['FitSun'].hide_render = False


def _render_pixels(view, centre, ortho):
    p = os.path.join(WIP, '_mask.png'); render_view(p, view, centre=centre, ortho=ortho)
    img = bpy.data.images.load(p, check_existing=False); w, h = img.size
    px = list(img.pixels); bpy.data.images.remove(img)
    return [(round(px[i] * 255), round(px[i + 1] * 255), round(px[i + 2] * 255)) for i in range(0, len(px), 4)]


def poke_through(poses=POSE_SET):
    """visible poke-through per region: share of the region's own silhouette pixels where the BODY is in front
    (4 orthographic views per pose). Returns {pose: {region: pct}}"""
    body = bpy.data.objects['TankBody']; out = {}
    with MaskMode() as mm:
        def srgb(c):   # the PNG holds display (sRGB) values of the linear emission colours
            return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
        keys = {n: tuple(round(srgb(c) * 255) for c in col) for n, col in mm.cols.items()}
        def near(a, b):
            return abs(a[0] - b[0]) < 12 and abs(a[1] - b[1]) < 12 and abs(a[2] - b[2]) < 12
        for ps in poses:
            pose(ps); tot = {n: 0 for n in keys}; hit = {n: 0 for n in keys}
            raised = ps == 'arms_up' or ps.startswith('up'); centre = Vector((0, 0, 0.4 if raised else 0.1)); ortho = 7.4 if raised else 6.6
            for v in MASK_VIEWS:
                body.hide_render = True; B = _render_pixels(v, centre, ortho)
                body.hide_render = False; A = _render_pixels(v, centre, ortho)
                for a, b in zip(A, B):
                    if b == (0, 0, 0):
                        continue
                    for n, k in keys.items():
                        if near(b, k):
                            tot[n] += 1
                            if a[0] > 240 and a[1] > 240 and a[2] > 240:
                                hit[n] += 1
                            break
            out[ps] = {n: round(100.0 * hit[n] / tot[n], 2) if tot[n] else None for n in keys}
    pose('rest')
    return out


def base_factors(name):
    """the snug-fit factors (fit_snug rules) for one region: (kx, ky, y_off)"""
    rig = bpy.data.objects['R15Rig']; root = bpy.data.objects[name]; P0 = src_points(root); base = name.split('_')[0]
    if base == 'Hip':
        return 1.0, 1.15, 0.0
    if base in ('Chest', 'Back'):
        Pk = [region_matrix(rig, name, 1.0, 1.0, 0.0) @ p for p in P0]
        hx = max(abs(p.x) for p in Pk); ymin = min(p.y for p in Pk); ymax = max(p.y for p in Pk)
        if base == 'Chest':
            return min(1.45, CLEAR * 1.05 / hx), min(1.45, CLEAR * 1.62 / (ymax - ymin)), 0.12
        return min(1.45, CLEAR * 0.95 / hx), 1.25, 0.25
    o_s, a_s, o_t, a_t, along = frames(rig, name)
    M1 = region_matrix(rig, name, 1.0); r = radial([M1 @ p for p in P0], o_t, a_t); rm = r[len(r) // 2]
    q = 0.8 if base in ('Shoulder', 'Forearm', 'Knee', 'Boot') else 0.5
    br = body_radius(REGION_BONE[name], q) or rm
    k = max(0.9, min(1.7, CLEAR * br / max(rm, 1e-6)))
    return k, k, 0.0


def apply_factors(name, kx, ky, yo):
    rig = bpy.data.objects['R15Rig']; pose('rest')
    place(name, region_matrix(rig, name, kx, ky, y_off=yo))
    root = bpy.data.objects[name]; root['fit'] = [kx, ky, yo]


def refine(rest_target=1.0, pose_target=5.0, step=1.06, cap=2.6, iters=14, log=None):
    """grow each region's girth (x and depth together) until its visible poke-through is under target at rest
    and under pose_target in arms_up/stride/crouch, or the cap is hit. Returns the history."""
    hist = []
    for n in region_objs():
        if 'fit' not in bpy.data.objects[n]:
            apply_factors(n, *base_factors(n))
    for it in range(iters):
        pk = poke_through()
        worst = {n: (pk['rest'][n] or 0, max(pk[p][n] or 0 for p in ('arms_up', 'stride', 'crouch'))) for n in pk['rest']}
        hist.append({n: (round(a, 1), round(b, 1), [round(x, 2) for x in bpy.data.objects[n]['fit']]) for n, (a, b) in worst.items()})
        grow = [n for n, (a, b) in worst.items() if (a > rest_target or b > pose_target) and bpy.data.objects[n]['fit'][0] < cap]
        if log:
            open(log, 'w').write(repr(hist))
        if not grow:
            break
        for n in grow:
            kx, ky, yo = bpy.data.objects[n]['fit']
            apply_factors(n, min(cap, kx * step), min(cap, ky * step), yo)
    return hist


# ---------------------------------------------------------------- conform (REV B, replaces pure girth growth)
# refine() (uniform girth growth) hit the 2.6x cap everywhere and still poked: the baked plates bulge locally
# (knee spikes, tabard, boot toes, pauldron), so a uniform scale can only win by ballooning the whole piece.
# conform(): start from the snug fit, then push each piece OUT only where the body would show: for every vertex,
# ray from the region axis through the vertex finds the body's outermost surface in that direction; if it lies
# beyond the vertex (+GAP), the vertex moves out radially. The push field is spread over neighbours (3D max-filter
# + smoothing) so a shell, its plates and trims move together and keep their thickness.
from mathutils.kdtree import KDTree

GAP = 0.04          # studs of clearance over the body
SPREAD = 0.32       # studs: radius over which one vertex's push is shared with its neighbours (0.18 gave lumps)


def region_axis(name):
    rig = bpy.data.objects['R15Rig']; base = name.split('_')[0]
    o_s, a_s, o_t, a_t, along = frames(rig, name)
    if base in ('Chest', 'Back', 'Hip'):
        return Vector((0, 0.12, 0)), Vector((0, 0, 1))
    if base == 'Boot':
        h, t = bone_pts(rig, f"{'Left' if name.endswith('_L') else 'Right'}Foot")
        return Vector((h.x, h.y - 0.35, h.z)), Vector((0, 0, -1))
    if base == 'Shin':
        h, t = bone_pts(rig, f"{'Left' if name.endswith('_L') else 'Right'}LowerLeg")
        return h, (t - h).normalized()
    return o_t, a_t


def body_outer_r(bvh, c, d, rmax=3.0):
    """outermost body surface distance from c along d (or 0)"""
    r = 0.0; start = c.copy(); travelled = 0.0
    for _ in range(12):
        loc, nrm, idx, dist = bvh.ray_cast(start, d, rmax - travelled)
        if loc is None:
            break
        travelled += dist; r = travelled; start = loc + d * 1e-4; travelled += 1e-4
    return r


NEAR_BONES = {   # body faces a region may be pushed by (its own limb; not the other leg, the torso or the hands)
    # (round 2: neighbours added; round 1 with own-bone faces only left the elbow, tabard and knee bulges showing)
    'Chest': ('UpperTorso', 'LowerTorso', 'UpperArm'), 'Back': ('UpperTorso', 'LowerTorso', 'UpperArm'), 'Hip': ('LowerTorso', 'UpperLeg'),
    'Thigh': ('UpperLeg', 'LowerTorso', 'LowerLeg'), 'Knee': ('LowerLeg', 'UpperLeg'), 'Shin': ('LowerLeg', 'Foot', 'UpperLeg'),
    'Boot': ('Foot', 'LowerLeg'), 'Shoulder': ('UpperArm', 'UpperTorso'), 'ShoulderCap': ('UpperArm', 'UpperTorso'),
    'Forearm': ('LowerArm', 'UpperArm'),
}
REACH = 0.45        # studs: only body surface within this distance outside the piece can push it


def body_bvh_for(name):
    body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
    me = ev.to_mesh(); W = ev.matrix_world; vg = {g.index: g.name for g in body.vertex_groups}
    base = name.split('_')[0]; side = 'Left' if name.endswith('_L') else 'Right'
    allowed = set()
    for b in NEAR_BONES[base]:
        allowed.add(b if b in ('UpperTorso', 'LowerTorso') else side + b)
    def dom(vi):
        gs = body.data.vertices[vi].groups
        return vg[max(gs, key=lambda g: g.weight).group] if gs else ''
    verts = [W @ v.co for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons if dom(p.vertices[0]) in allowed]
    ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys)


def conform(names=None, in_pose='rest'):
    """in_pose: conform against the body as posed (the push is applied in world space and stored in the piece's
    own mesh, so it holds in every pose); used for the knees/boots/shoulders that only collide when bent"""
    pose(in_pose); out = {}
    for name in (names or sorted(region_objs())):
        bvh = body_bvh_for(name)
        root = bpy.data.objects[name]
        o, a = region_axis(name) if in_pose == 'rest' else posed_axis(name); a = a.normalized()
        meshes = [m for m in [root] + list(root.children_recursive) if m.type == 'MESH']
        recs = []
        for m in meshes:
            if m.data.users > 1:
                m.data = m.data.copy()
            Mw = m.matrix_world
            for v in m.data.vertices:
                p = Mw @ v.co; t = (p - o).dot(a); c = o + a * t; rv = p - c; rl = rv.length
                if rl < 1e-4:
                    recs.append((m, v.index, p, Vector((0, 0, 0)), 0.0)); continue
                d = rv / rl; rb = body_outer_r(bvh, c, d, rmax=rl + REACH)
                recs.append((m, v.index, p, d, max(0.0, rb + GAP - rl)))
        kd = KDTree(len(recs))
        for i, r in enumerate(recs):
            kd.insert(r[2], i)
        kd.balance()
        pushed = 0; maxd = 0.0
        new = []
        for i, (m, vi, p, d, dl) in enumerate(recs):
            best = 0.0
            for (_, j, dist) in kd.find_range(p, SPREAD):
                w = 1.0 - dist / SPREAD
                best = max(best, recs[j][4] * (0.5 + 0.5 * w))
            new.append(best)
        for (m, vi, p, d, dl), dn in zip(recs, new):
            if dn > 1e-4:
                Mi = m.matrix_world.inverted(); m.data.vertices[vi].co = Mi @ (p + d * dn); pushed += 1; maxd = max(maxd, dn)
        for m in meshes:
            m.data.update()
        out[name] = dict(verts=len(recs), pushed=pushed, max_push=round(maxd, 3))
    pose('rest')
    return out


# ---------------------------------------------------------------- normal-independent poke metric (REV B, final)
# The mask renders need trustworthy normals (backface culling); this set's normals are NOT consistent (several
# pieces inverted or mixed), so the final metric casts orthographic rays instead: for every pixel ray the first
# armour hit gives the region R; it counts for R only if that hit lies on the camera-facing half of R's limb
# (hit - axis point) . (-ray) > 0, i.e. the OUTER surface the viewer should see; it is a poke-through when the body
# is hit before it along the same ray.
RAY_RES = (160, 220)


def armour_bvh():
    verts = []; polys = []; owner = []
    regs = mask_regions(); dg = bpy.context.evaluated_depsgraph_get()
    for n, root in regs.items():
        for o in [root] + list(root.children_recursive):
            if o.type != 'MESH' or o.get('dropped_revC'):
                continue
            ev = o.evaluated_get(dg); me = ev.to_mesh(); W = ev.matrix_world; base = len(verts)
            verts += [W @ v.co for v in me.vertices]
            for p in me.polygons:
                polys.append(tuple(base + i for i in p.vertices)); owner.append(n)
            ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys), owner


def posed_axis(name):
    """region axis in the CURRENT pose: the rest axis carried by the region's parent bone"""
    rig = bpy.data.objects['R15Rig']; key = name.replace('Cap', '') if name.startswith('ShoulderCap') else name
    o, a = region_axis(key); obj = bpy.data.objects[name]
    if obj.parent is not None and obj.parent.name.startswith('CapPivot'):
        P = obj.parent.matrix_world
        return P @ o, (P.to_3x3() @ a).normalized()
    bn = obj.parent_bone or REGION_BONE.get(key)
    pb = rig.pose.bones[bn]; M = rig.matrix_world @ pb.matrix @ rig.data.bones[bn].matrix_local.inverted()   # rest W = identity
    return M @ o, (M.to_3x3() @ a).normalized()


def _face_bones():
    body = bpy.data.objects['TankBody']; vg = {g.index: g.name for g in body.vertex_groups}; out = []
    for p in body.data.polygons:
        gs = body.data.vertices[p.vertices[0]].groups
        out.append(vg[max(gs, key=lambda g: g.weight).group] if gs else '')
    return out


def _allowed(name):
    key = 'ShoulderCap' if name.startswith('ShoulderCap') else name.split('_')[0]
    side = 'Left' if name.endswith('_L') else 'Right'
    return {b if b in ('UpperTorso', 'LowerTorso') else side + b for b in NEAR_BONES[key]}


def poke_rays(poses=POSE_SET, views=MASK_VIEWS):
    out = {}
    for ps in poses:
        pose(ps); bb = body_bvh(); ab, owner = armour_bvh(); fb = _face_bones()
        axes = {n: posed_axis(n) for n in set(owner)}; allow = {n: _allowed(n) for n in axes}
        tot = {n: 0 for n in axes}; hit = {n: 0 for n in axes}
        raised = ps == 'arms_up' or ps.startswith('up'); centre = Vector((0, 0, 0.4 if raised else 0.1)); ortho = 7.4 if raised else 6.6
        for v in views:
            d = -VIEWS[v].normalized(); up = Vector((0, 0, 1)); right = d.cross(up).normalized(); upv = right.cross(d).normalized()
            W, H = RAY_RES; sx = ortho; sy = ortho * H / W
            for j in range(H):
                for i in range(W):
                    p0 = centre - d * 10 + right * ((i + 0.5) / W - 0.5) * sx + upv * (0.5 - (j + 0.5) / H) * sy
                    la, _, ia, da = ab.ray_cast(p0, d, 30)
                    if la is None:
                        continue
                    n = owner[ia]; o, a = axes[n]; t = (la - o).dot(a); rv = la - (o + a * t)
                    if rv.dot(-d) <= 0:
                        continue
                    lb, _, ib, db = bb.ray_cast(p0, d, da)
                    if lb is not None and db < da - 1e-3 and fb[ib] not in allow[n]:
                        continue            # another limb in front of this piece: legit occlusion, not counted
                    tot[n] += 1
                    if lb is not None and db < da - 1e-3:
                        hit[n] += 1
        out[ps] = {n: round(100.0 * hit[n] / tot[n], 2) if tot[n] else None for n in sorted(tot)}
    pose('rest')
    return out


def poke_map(path, ps='rest', views=MASK_VIEWS, res=(200, 275)):
    """diagnostic: per view, grey = body visible, region outer surface green, poke-through red"""
    pose(ps); bb = body_bvh(); ab, owner = armour_bvh(); axes = {n: posed_axis(n) for n in set(owner)}
    fb = _face_bones(); allow = {n: _allowed(n) for n in axes}
    raised = ps == 'arms_up' or ps.startswith('up'); centre = Vector((0, 0, 0.4 if raised else 0.1)); ortho = 7.4 if raised else 6.6
    W, H = res; img = [0.0] * (W * len(views) * H * 4)
    for vi, v in enumerate(views):
        d = -VIEWS[v].normalized(); up = Vector((0, 0, 1)); right = d.cross(up).normalized(); upv = right.cross(d).normalized()
        sx = ortho; sy = ortho * H / W
        for j in range(H):
            for i in range(W):
                p0 = centre - d * 10 + right * ((i + 0.5) / W - 0.5) * sx + upv * (0.5 - (j + 0.5) / H) * sy
                la, _, ia, da = ab.ray_cast(p0, d, 30); lb, _, ib, db = bb.ray_cast(p0, d, 30)
                col = (0.08, 0.08, 0.1)
                if lb is not None:
                    col = (0.55, 0.55, 0.55)
                if la is not None:
                    n = owner[ia]; o, a = axes[n]; t = (la - o).dot(a); rv = la - (o + a * t)
                    outer = rv.dot(-d) > 0
                    if lb is not None and db < da - 1e-3:
                        own = fb[ib] in allow[n]
                        col = (0.9, 0.1, 0.1) if (outer and own) else (0.55, 0.55, 0.55)
                    else:
                        col = (0.15, 0.7, 0.25) if outer else (0.1, 0.35, 0.15)
                k = (((H - 1 - j) * W * len(views)) + vi * W + i) * 4
                img[k:k + 4] = [*col, 1.0]
    im = bpy.data.images.new('pokemap', W * len(views), H); im.pixels = img
    im.filepath_raw = path; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
    pose('rest')
    return path


# ---------------------------------------------------------------- the real Storm Maces (REV B)
# Geometry: the part list of src/server/Services/StormMacesBuilder.luau (main; ported by BOB from the
# untrusted installer in art-inbox/stormmaces - read as data, never executed), Scale 0.8 (StormMacesConfig).
# Mount: ModelSwapConfig.WeaponAttach.Tank -> mace CFrame = UpperTorso.CFrame * CFrame.new(Offset) *
# CFrame.Angles(0, 0, rad(Z)) (KitVisuals). Roblox space -> Blender: (x, y, z)_r -> (-x, z, y)_b (a rotation;
# Roblox front -Z = Blender -Y, Roblox up +Y = Blender +Z). ASSUMPTION: the UpperTorso the code uses is the hidden
# R15 avatar's part; here its centre is taken at the midpoint of our UpperTorso bone (0, 0, 1.58)_b, identity.
MACE_SCALE = 0.8
MACE_MOUNTS = {'MaceR': (1, (-0.63, -0.6, 0.9), -45.0), 'MaceL': (-1, (0.63, -0.6, 1.3), 45.0)}
# main 482033b: the RIGGED tank uses its own QUINN-tuned mounts (Studio-measured on the hidden R15 frame)
MACE_MOUNTS_RIGGED = {'MaceR': (1, (-0.63, 0.5, 1.4), -45.0, 20.0), 'MaceL': (-1, (0.63, 0.5, 1.7), 45.0, 20.0)}
CM = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Roblox <-> Blender (its own inverse)


def _rb_angles(rx, ry, rz):   # Roblox CFrame.Angles(rx, ry, rz) = Rx @ Ry @ Rz (radians)
    return Matrix.Rotation(rx, 4, 'X') @ Matrix.Rotation(ry, 4, 'Y') @ Matrix.Rotation(rz, 4, 'Z')


def mace_parts(side):
    """(kind, size_r, cframe_r) in mace design space (grip centre at origin, +Y up), unscaled"""
    VERT = _rb_angles(0, 0, math.pi / 2); HY = 2.72; P = []
    def part(kind, size, cf):
        P.append((kind, Vector(size), cf))
    def cyl(ln, dia, y, tilt=0.0):
        part('CYL', (ln, dia, dia), Matrix.Translation((0, y, 0)) @ _rb_angles(0, 0, tilt) @ VERT)
    part('BALL', (0.44, 0.44, 0.44), Matrix.Translation((0, -0.8, 0)))
    cyl(0.06, 0.40, -0.66); cyl(0.12, 0.42, -0.60); cyl(1.16, 0.34, 0)
    for y in (-0.44, -0.22, 0, 0.22, 0.44):
        cyl(0.07, 0.38, y, math.radians(14) * side)
    cyl(0.16, 0.50, 0.66); cyl(1.30, 0.28, 1.37); cyl(0.08, 0.34, 1.00); cyl(0.08, 0.34, 1.72)
    part('BLOCK', (0.05, 0.95, 0.08), Matrix.Translation((0.135 * side, 1.37, 0)))
    cyl(0.20, 0.52, 2.04); cyl(0.10, 0.62, 2.12)
    part('BALL', (1.5, 1.5, 1.5), Matrix.Translation((0, HY, 0)))
    cyl(0.14, 1.56, HY); cyl(0.07, 1.30, HY + 0.42); cyl(0.07, 1.30, HY - 0.42)
    for i in range(8):
        cf = Matrix.Translation((0, HY, 0)) @ _rb_angles(0, math.radians(side * 45 * i), 0) @ Matrix.Translation((0, 0, -0.72)) @ _rb_angles(0, 0, math.radians(12) * side)
        part('BLOCK', (0.11, 0.86, 0.46), cf)
        part('BLOCK', (0.11, 0.22, 0.46), cf @ Matrix.Translation((0, 0.54, 0)))      # wedge tips as blocks
        part('BLOCK', (0.11, 0.22, 0.46), cf @ Matrix.Translation((0, -0.54, 0)))
    part('BALL', (0.3, 0.3, 0.3), Matrix.Translation((0, HY + 0.75, 0)))
    return P


def build_maces(z_override=None):
    """real maces as meshes parented to the UpperTorso bone; returns {name: object}"""
    import bmesh
    rig = bpy.data.objects['R15Rig']; pose('rest')
    torso_r = Matrix.Translation(CM.to_3x3() @ Vector((0, 0, 1.58)))     # (0, 1.58, 0) in Roblox space
    mat = bpy.data.materials.get('M_MaceReal') or bpy.data.materials.new('M_MaceReal')
    mat.use_nodes = True; mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.05, 0.06, 0.08, 1)
    mat.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value = 0.8
    out = {}
    mounts = globals().get('MACE_USE', MACE_MOUNTS)
    for name, mt in mounts.items():
        side, off, rz = mt[0], mt[1], mt[2]; rx = mt[3] if len(mt) > 3 else 0.0
        if name + '_Real' in bpy.data.objects:
            o = bpy.data.objects[name + '_Real']; o.parent = None
            bpy.data.objects.remove(o, do_unlink=True)   # our own preview object from a previous call (not source data)
        off = Vector(off)
        if z_override and name in z_override:
            off.z = z_override[name]
        mount_r = torso_r @ Matrix.Translation(off) @ _rb_angles(math.radians(rx), 0, math.radians(rz))
        bm = bmesh.new()
        for kind, size, cf in mace_parts(side):
            s = size * MACE_SCALE; cfs = cf.copy(); cfs.translation = cf.translation * MACE_SCALE
            M_r = mount_r @ cfs
            if kind == 'BALL':
                g = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=s.x / 2)
            elif kind == 'CYL':
                g = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=s.y / 2, radius2=s.y / 2, depth=s.x)
                bmesh.ops.rotate(bm, verts=g['verts'], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))   # axis Z -> X
            else:
                g = bmesh.ops.create_cube(bm, size=1.0)
                bmesh.ops.scale(bm, vec=s, verts=g['verts'])
            bmesh.ops.transform(bm, matrix=CM @ M_r, verts=g['verts'])    # Roblox world -> Blender world
        me = bpy.data.meshes.new(name + '_Real'); bm.to_mesh(me); bm.free(); me.materials.append(mat)
        o = bpy.data.objects.new(name + '_Real', me); bpy.context.scene.collection.objects.link(o); o['mace_real'] = True
        o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = 'UpperTorso'
        bpy.context.view_layer.update(); o.matrix_world = Matrix.Identity(4)
        out[name] = o
    for o in bpy.data.objects:
        if o.get('mace_proxy'):
            o.hide_render = True; o.hide_viewport = True
    bpy.context.view_layer.update()
    return out


def mace_clearance_real(poses=POSE_SET, regions=('Back', 'Chest', 'ShoulderCap_L', 'ShoulderCap_R', 'Shoulder_L', 'Shoulder_R')):
    """per pose and mace: triangle overlaps with each armour region and with the body, and min vertex distance"""
    dg = bpy.context.evaluated_depsgraph_get(); res = {}
    def bvh_of(objs):
        verts = []; polys = []
        for o in objs:
            ev = o.evaluated_get(dg); me = ev.to_mesh(); W = ev.matrix_world; b = len(verts)
            verts += [W @ v.co for v in me.vertices]; polys += [tuple(b + i for i in p.vertices) for p in me.polygons]
            ev.to_mesh_clear()
        return BVHTree.FromPolygons(verts, polys), verts
    for ps in poses:
        pose(ps); dg = bpy.context.evaluated_depsgraph_get(); row = {}
        for mn in ('MaceR', 'MaceL'):
            mb, mverts = bvh_of([bpy.data.objects[mn + '_Real']])
            r = {}
            for rn in regions:
                if rn not in bpy.data.objects:
                    continue
                root = bpy.data.objects[rn]; objs = [o for o in [root] + list(root.children_recursive) if o.type == 'MESH']
                ab, _ = bvh_of(objs)
                ov = len(mb.overlap(ab)); dmin = min(ab.find_nearest(v)[3] for v in mverts[::3])
                r[rn] = (ov, round(dmin, 3))
            bb, _ = bvh_of([bpy.data.objects['TankBody']])
            r['BODY'] = (len(mb.overlap(bb)), round(min(bb.find_nearest(v)[3] for v in mverts[::3]), 3))
            row[mn] = r
        res[ps] = row
    pose('rest')
    return res



# ---------------------------------------------------------------- REV B recipe (reproducible, one call)
def flip_inverted():
    """pieces whose faces ALL point toward their limb axis are inside-out (Forearm shell/stripes in this set)"""
    import bmesh
    pose('rest'); flipped = []
    for name, root in region_objs().items():
        o, a = region_axis(name); a = a.normalized()
        for m in [x for x in root.children_recursive if x.type == 'MESH']:
            bm = bmesh.new(); bm.from_mesh(m.data); W = m.matrix_world; N3 = W.to_3x3(); out = inn = 0
            for f in bm.faces:
                c = W @ f.calc_center_median(); t = (c - o).dot(a); rv = c - (o + a * t)
                if rv.length < 1e-4:
                    continue
                d = (N3 @ f.normal).normalized().dot(rv.normalized()); out += d > 0.2; inn += d < -0.2
            if inn >= 0.9 * len(bm.faces) and out == 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); bm.to_mesh(m.data); m.data.update(); flipped.append(m.name)
            bm.free()
    return flipped


def split_shoulders():
    rig = bpy.data.objects['R15Rig']; pose('rest'); out = {}
    for side in ('L', 'R'):
        sh = bpy.data.objects[f'Shoulder_{side}']; name = f'ShoulderCap_{side}'
        cap = bpy.data.objects.get(name) or bpy.data.objects.new(name, None)
        if cap.name not in bpy.context.scene.collection.objects:
            bpy.context.scene.collection.objects.link(cap)
        cap['armor_candidate'] = True
        cap.parent = rig; cap.parent_type = 'BONE'; cap.parent_bone = 'UpperTorso'
        bpy.context.view_layer.update(); cap.matrix_world = sh.matrix_world.copy()
        for ch in list(sh.children):
            if ch.name.startswith(('Shoulder_dome', 'Shoulder_trim')):
                W = ch.matrix_world.copy(); ch.parent = cap; bpy.context.view_layer.update(); ch.matrix_world = W
        out[side] = dict(cap=[c.name for c in cap.children], sleeve=[c.name for c in sh.children])
    return out


def recipe_revB(mace_z=None):
    """from the snug fit (tank_armor_fit.blend): fix inside-out pieces, conform at rest, conform the joint pieces in
    the poses that bend them, split the shoulders, mount the real maces"""
    global REACH
    log = {'flipped': flip_inverted()}
    REACH = 0.6
    log['rest'] = {k: v['max_push'] for k, v in conform().items()}
    log['crouch'] = {k: v['max_push'] for k, v in conform(['Knee_L', 'Knee_R', 'Thigh_L', 'Thigh_R', 'Boot_L', 'Boot_R'], in_pose='crouch').items()}
    log['stride'] = {k: v['max_push'] for k, v in conform(['Knee_L', 'Knee_R', 'Thigh_L', 'Thigh_R', 'Boot_L', 'Boot_R', 'Back', 'Chest'], in_pose='stride').items()}
    log['split'] = split_shoulders()
    build_maces(z_override=mace_z or {'MaceR': 1.6, 'MaceL': 1.85})
    return log


# ================================================================ REV C: shape quality
# REV B's push field (linear falloff with a 50% floor) left lumps on knees/boots. REV C:
#  - normals made consistent and OUTWARD on every piece (closed parts: recalc; open shells: majority vs limb axis)
#  - push field = Gaussian soft-max of the per-vertex needs (sigma), then edge-Laplacian relax of the displacement on
#    the displaced vertices only, never below 90% of a vertex's own need (stays out of the body)
#  - thin trim hoops dropped from the preview (hidden, not deleted): DROP_PARTS
DROP_PARTS = ('Shoulder_trim', 'Shoulder_trim_glow', 'Knee_band', 'Shoulder_lame_1', 'Shoulder_lame_2')   # REV C take 6: the sleeve lames read as tyres in poses
KEEP_SHAPE = ('Boot_sole',)   # never radially scaled/pushed: scaling a sole about the vertical axis makes a flat disc


def fix_normals():
    import bmesh
    pose('rest'); out = {}
    for name, root in region_objs().items():
        o, a = region_axis(name); a = a.normalized()
        for m in [x for x in root.children_recursive if x.type == 'MESH']:
            bm = bmesh.new(); bm.from_mesh(m.data)
            closed = all(len(e.link_faces) == 2 for e in bm.edges)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
            W = m.matrix_world; N3 = W.to_3x3(); s = 0.0
            for f in bm.faces:
                c = W @ f.calc_center_median(); t = (c - o).dot(a); rv = c - (o + a * t)
                if rv.length > 1e-4:
                    s += (N3 @ f.normal).normalized().dot(rv.normalized()) * f.calc_area()
            flipped = False
            if (not closed) and s < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces[:]); flipped = True
            bm.to_mesh(m.data); m.data.update(); bm.free()
            out[m.name] = ('closed' if closed else 'open') + (' flipped' if flipped else '')
    return out


def drop_hoops():
    hidden = []
    for o in bpy.data.objects:
        if o.get('armor_candidate') and o.type == 'MESH' and o.name.rsplit('_', 1)[0] in DROP_PARTS:
            o.hide_render = True; o.hide_viewport = True; o['dropped_revC'] = True; hidden.append(o.name)
    return hidden


def conform_smooth(names=None, in_pose='rest', sigma=0.22, relax=10, keep=0.9):
    pose(in_pose); out = {}
    for name in (names or sorted(region_objs())):
        bvh = body_bvh_for(name); root = bpy.data.objects[name]
        o, a = region_axis(name) if in_pose == 'rest' else posed_axis(name); a = a.normalized()
        meshes = [m for m in [root] + list(root.children_recursive) if m.type == 'MESH' and not m.get('dropped_revC') and not m.name.startswith(KEEP_SHAPE)]
        recs = []
        for m in meshes:
            if m.data.users > 1:
                m.data = m.data.copy()
            Mw = m.matrix_world
            for v in m.data.vertices:
                p = Mw @ v.co; t = (p - o).dot(a); c = o + a * t; rv = p - c; rl = rv.length
                if rl < 1e-4:
                    recs.append([m, v.index, p, Vector((0, 0, 0)), 0.0]); continue
                d = rv / rl; rb = body_outer_r(bvh, c, d, rmax=rl + REACH)
                recs.append([m, v.index, p, d, max(0.0, rb + GAP - rl)])
        if not recs:
            continue
        kd = KDTree(len(recs))
        for i, r in enumerate(recs):
            kd.insert(r[2], i)
        kd.balance()
        need = [r[4] for r in recs]; field = []
        for i, r in enumerate(recs):
            best = 0.0
            for (_, j, dist) in kd.find_range(r[2], sigma * 2.5):
                if need[j] > 0:
                    best = max(best, need[j] * math.exp(-(dist / sigma) ** 2))
            field.append(max(best, need[i]))
        # relax along mesh edges (per mesh), displaced vertices only, floor = keep * own need
        idx = {}
        for i, r in enumerate(recs):
            idx[(r[0].name, r[1])] = i
        nbr = [[] for _ in recs]
        for m in meshes:
            for e in m.data.edges:
                i, j = idx[(m.name, e.vertices[0])], idx[(m.name, e.vertices[1])]
                nbr[i].append(j); nbr[j].append(i)
        for _ in range(relax):
            new = field[:]
            for i in range(len(recs)):
                if field[i] <= 1e-5 or not nbr[i]:
                    continue
                avg = sum(field[j] for j in nbr[i]) / len(nbr[i])
                new[i] = max(keep * need[i], 0.5 * field[i] + 0.5 * avg)
            field = new
        mx = 0.0
        for r, f in zip(recs, field):
            m, vi, p, d, _ = r
            if f > 1e-5:
                m.data.vertices[vi].co = m.matrix_world.inverted() @ (p + d * f); mx = max(mx, f)
        for m in meshes:
            m.data.update()
        out[name] = round(mx, 3)
    pose('rest')
    return out


def recipe_revC(mace_z=None):
    global REACH
    log = {'normals': fix_normals(), 'dropped': drop_hoops()}
    REACH = 0.6
    log['rest'] = conform_smooth()
    log['crouch'] = conform_smooth(['Knee_L', 'Knee_R', 'Thigh_L', 'Thigh_R', 'Boot_L', 'Boot_R'], in_pose='crouch')
    log['stride'] = conform_smooth(['Knee_L', 'Knee_R', 'Thigh_L', 'Thigh_R', 'Boot_L', 'Boot_R', 'Back', 'Chest'], in_pose='stride')
    log['split'] = split_shoulders()
    build_maces(z_override=mace_z or {'MaceR': 1.65, 'MaceL': 1.90})
    return log


# ---------------------------------------------------------------- REV C, take 2: shape-preserving radial scale
# conform_smooth (per-vertex displacement, even relaxed) still crumpled thin parts and threw shards at the chest
# sides and flaps at the boot soles. conform_affine keeps every piece's SHAPE: each region gets ONE radial scale
# about its limb axis (perpendicular to the axis; the axial position is kept), chosen as a high percentile of the
# per-vertex scale the body requires, over rest + the poses that bend that joint. Crisp silhouettes, no lumps;
# what the percentile leaves out shows up as residual poke-through, measured, not hidden.
AFFINE_Q = 0.93
AFFINE_POSES = {'Knee': ('rest', 'crouch', 'stride'), 'Thigh': ('rest', 'crouch', 'stride'), 'Boot': ('rest', 'crouch', 'stride'),
                'Back': ('rest', 'stride'), 'Chest': ('rest', 'stride')}


def region_radial_need(name, in_pose):
    pose(in_pose); bvh = body_bvh_for(name); root = bpy.data.objects[name]
    o, a = region_axis(name) if in_pose == 'rest' else posed_axis(name); a = a.normalized(); ks = []
    for m in [x for x in [root] + list(root.children_recursive) if x.type == 'MESH' and not x.get('dropped_revC')]:
        W = m.matrix_world
        for v in m.data.vertices:
            p = W @ v.co; t = (p - o).dot(a); c = o + a * t; rv = p - c; rl = rv.length
            if rl < 0.05:
                continue
            rb = body_outer_r(bvh, c, rv / rl, rmax=rl + REACH)
            ks.append(max(1.0, (rb + GAP) / rl))
    ks.sort()
    return ks[min(len(ks) - 1, int(len(ks) * AFFINE_Q))] if ks else 1.0


def conform_affine(names=None, kmax=1.6):
    out = {}
    for name in (names or sorted(region_objs())):
        base = name.split('_')[0]
        k = max(region_radial_need(name, ps) for ps in AFFINE_POSES.get(base, ('rest',)))
        k = min(kmax, k)
        pose('rest'); o, a = region_axis(name); a = a.normalized()
        # radial scale about the axis line through o along a: S = k*I + (1-k)*a a^T, about o
        A = Matrix(((a.x * a.x, a.x * a.y, a.x * a.z), (a.y * a.x, a.y * a.y, a.y * a.z), (a.z * a.x, a.z * a.y, a.z * a.z)))
        S3 = Matrix.Identity(3) * k + A * (1 - k)
        S4 = Matrix.Translation(o) @ S3.to_4x4() @ Matrix.Translation(-o)
        root = bpy.data.objects[name]
        for m in [x for x in root.children_recursive if x.type == 'MESH']:
            if m.name.startswith(KEEP_SHAPE):
                continue
            W = m.matrix_world.copy(); Wi = W.inverted()
            for v in m.data.vertices:
                v.co = Wi @ (S4 @ (W @ v.co))
            m.data.update()
        out[name] = round(k, 3)
    pose('rest')
    return out


def recipe_revC2(mace_z=None):
    global REACH
    log = {'normals': fix_normals(), 'dropped': drop_hoops()}
    REACH = 0.6
    NEAR_BONES['Chest'] = ('UpperTorso', 'LowerTorso'); NEAR_BONES['Back'] = ('UpperTorso', 'LowerTorso')
    log['k'] = conform_affine()
    log['split'] = split_shoulders()
    build_maces(z_override=mace_z or {'MaceR': 1.65, 'MaceL': 1.90})
    return log


# ================================================================ REV D: local piece-level refit (Orel 17.11 21:33)
# Each region's meshes (shell + its trims) get ONE local affine in the region's own frame (lateral, front, along):
# 3 offsets + 3 independent scales about the region's centroid, found by a small coordinate search that minimises
#   poke-through (rest + the poses that bend that joint) + a penalty on any departure from the design
# so a knee cop moves FORWARD over the knee spike instead of ballooning, a boot lengthens instead of widening, etc.
# Trims ride with their shell (same transform) - nothing is dropped. Shapes stay affine-equivalent to the GLB design.
# Then smooth read: angle-limited bevel + weighted normals + smooth shading (no subdivision: keeps tris light).
REVD_POSES = {
    'Thigh': ('rest', 'stride', 'crouch'), 'Knee': ('rest', 'stride', 'crouch'), 'Shin': ('rest', 'stride', 'crouch'),
    'Boot': ('rest', 'stride', 'crouch'), 'Shoulder': ('rest', 'up90', 'up120', 'stride'), 'ShoulderCap': ('rest', 'up90', 'up120'),
}
POSES['up90'] = [('LeftUpperArm', (0, 1, 0), -90), ('RightUpperArm', (0, 1, 0), 90)]
POSES['up120'] = [('LeftUpperArm', (0, 1, 0), -120), ('RightUpperArm', (0, 1, 0), 120)]


def region_frame(name):
    key = name.replace('Cap', '') if name.startswith('ShoulderCap') else name
    o, a = region_axis(key); a = a.normalized()
    f = Vector((0, -1, 0)); f = (f - a * f.dot(a)); f = f.normalized() if f.length > 1e-3 else Vector((0, 0, 1))
    l = f.cross(a).normalized()
    return a, f, l


def _region_meshes(name):
    root = bpy.data.objects[name]
    return [m for m in root.children_recursive if m.type == 'MESH']


def snapshot(name):
    pose('rest'); snap = {}
    for m in _region_meshes(name):
        W = m.matrix_world; snap[m.name] = [W @ v.co for v in m.data.vertices]
    return snap


def apply_local(name, snap, p):
    """p = (tl, tf, ta, sl, sf, sa) in the region frame about the snapshot centroid"""
    pose('rest'); a, f, l = region_frame(name)
    pts = [q for vs in snap.values() for q in vs]; c = sum(pts, Vector()) / len(pts)
    B = Matrix((l, f, a)).transposed()            # columns
    S = Matrix.Diagonal((p[3], p[4], p[5]))
    t = l * p[0] + f * p[1] + a * p[2]
    M3 = B @ S @ B.transposed()
    for m in _region_meshes(name):
        Wi = m.matrix_world.inverted()
        for v, q in zip(m.data.vertices, snap[m.name]):
            v.co = Wi @ (c + t + M3 @ (q - c))
        m.data.update()


def _poke_of(name, poses):
    vals = []
    for ps in poses:
        r = poke_rays(poses=(ps,))[ps].get(name)
        vals.append(r or 0.0)
    return vals


T_BOUND = (0.20, 0.20, 0.15)        # lateral, front, along (studs): the piece must stay on its joint (try 1 slid the
S_BOUND = (0.85, 1.60)              # knee cop down the shin to escape the baked knee spike)


def refit_local(name, iters=3, lam_s=25.0, lam_t=30.0):
    base = name.split('_')[0]; poses = REVD_POSES[base]; snap = snapshot(name)
    p = [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
    def cost(pp):
        apply_local(name, snap, pp); v = _poke_of(name, poses)
        pen = lam_s * sum(abs(math.log(x)) for x in pp[3:]) + lam_t * Vector(pp[:3]).length
        return 1.5 * v[0] + sum(v[1:]) / max(1, len(v) - 1) + pen, v
    best, bv = cost(p); steps = [0.06, 0.06, 0.06, 1.07, 1.07, 1.07]; trail = [(list(p), round(best, 2), bv)]
    for it in range(iters):
        improved = True
        while improved:
            improved = False
            for i in range(6):
                for sgn in (1, -1):
                    q = list(p)
                    q[i] = q[i] + sgn * steps[i] if i < 3 else q[i] * (steps[i] if sgn > 0 else 1 / steps[i])
                    if i >= 3 and not (S_BOUND[0] <= q[i] <= S_BOUND[1]):
                        continue
                    if i < 3 and abs(q[i]) > T_BOUND[i] + 1e-9:
                        continue
                    c, v = cost(q)
                    if c < best - 0.05:
                        best, bv, p = c, v, q; improved = True; trail.append((list(p), round(best, 2), v))
        steps = [s / 2 for s in steps[:3]] + [1 + (s - 1) / 2 for s in steps[3:]]
    apply_local(name, snap, p)
    return dict(params=[round(x, 3) for x in p], poke=dict(zip(poses, [round(x, 2) for x in bv])), evals=len(trail))


def _bone_delta(rig, bn):
    # rest -> current pose in WORLD, including the rig object's own move (the crouch drops the rig; rest W = identity)
    pb = rig.pose.bones[bn]; W = rig.matrix_world
    return (W @ pb.matrix) @ rig.data.bones[bn].matrix_local.inverted()


def update_cap_pivots():
    """runtime-solution preview: each CapPivot follows UpperTorso fully and the upper arm HALF-way (quaternion slerp of
    the two bones' rest->pose rotations), about the shoulder joint"""
    rig = bpy.data.objects.get('R15Rig')
    if not rig:
        return
    for side in ('L', 'R'):
        piv = bpy.data.objects.get(f'CapPivot_{side}')
        if not piv:
            continue
        bn = f"{'Left' if side == 'L' else 'Right'}UpperArm"
        Dt = _bone_delta(rig, 'UpperTorso'); Da = _bone_delta(rig, bn)
        qt, qa = Dt.to_quaternion(), Da.to_quaternion()
        if qt.dot(qa) < 0:          # same rotation, opposite sign: slerp would take the long way round
            qa.negate()
        # per-axis follow (world axes of this rig): raising the arm sideways (about Y, front axis) follows strongly,
        # swinging it forward/back (about X) follows weakly so the dome does not swing over the face in a crouch
        rel = qt.inverted() @ qa; ax, ang = rel.to_axis_angle(); rv = Vector(ax) * ang
        k = piv.get('follow', (0.4, 0.8, 0.5))
        rv = Vector((rv.x * k[0], rv.y * k[1], rv.z * k[2]))
        Q = qt @ (Quaternion(rv.normalized(), rv.length) if rv.length > 1e-6 else Quaternion())
        Jr = rig.matrix_world @ rig.data.bones[bn].head_local; Jp = Da @ Jr
        piv.matrix_world = Matrix.Translation(Jp) @ Q.to_matrix().to_4x4() @ Matrix.Translation(-Jr)
    bpy.context.view_layer.update()


def cap_mid_rotation(side='L', influence=0.5):
    cap = bpy.data.objects[f'ShoulderCap_{side}']; name = f'CapPivot_{side}'
    pose('rest')
    piv = bpy.data.objects.get(name) or bpy.data.objects.new(name, None)
    if piv.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(piv)
    piv['influence'] = influence; piv.parent = None; piv.matrix_world = Matrix.Identity(4)
    W = cap.matrix_world.copy(); cap.parent = piv; cap.parent_type = 'OBJECT'; bpy.context.view_layer.update(); cap.matrix_world = W
    return name


def smooth_read(names, bevel_w=0.025, segs=2, angle=40):
    """rounded read without subdivision: angle-limited bevel + weighted normals + smooth shading"""
    tris0 = tris1 = 0; dg = bpy.context.evaluated_depsgraph_get()
    for n in names:
        for m in _region_meshes(n):
            tris0 += sum(len(p.vertices) - 2 for p in m.data.polygons)
            if 'RevD_Bevel' not in m.modifiers:
                b = m.modifiers.new('RevD_Bevel', 'BEVEL'); b.width = bevel_w; b.segments = segs; b.limit_method = 'ANGLE'
                b.angle_limit = math.radians(angle); b.harden_normals = False; b.use_clamp_overlap = True
                wn = m.modifiers.new('RevD_WNormal', 'WEIGHTED_NORMAL'); wn.keep_sharp = True
            for p in m.data.polygons:
                p.use_smooth = True
    dg = bpy.context.evaluated_depsgraph_get()
    for n in names:
        for m in _region_meshes(n):
            ev = m.evaluated_get(dg); me = ev.to_mesh(); tris1 += sum(len(p.vertices) - 2 for p in me.polygons); ev.to_mesh_clear()
    return dict(tris_before=tris0, tris_after=tris1)



# ---------------------------------------------------------------- REV D full (Orel's picks, 17.11)
REVD_L = {   # (tl, tf, ta, sl, sf, sa) in each region's own frame; from the bounded refits + Orel's picks
    'Knee_L': (-0.06, 0.25, 0.03, 1.35, 1.35, 1.0),      # pick (a): bigger, deeper cop, 0.25 forward
    'Thigh_L': (0.12, 0.18, 0.09, 1.25, 1.0, 1.0),       # pick (a): plate wraps ~25% further (lateral 1.25)
    'Boot_L': (0.06, -0.15, -0.12, 1.0, 1.311, 1.0),     # accepted longer boot (x1.05 more if rest > 2%)
    'Shin_L': (0.0, -0.03, 0.06, 1.225, 1.225, 1.0),
    'Shoulder_L': (0.06, -0.15, -0.06, 1.0, 1.07, 1.0),
    'ShoulderCap_L': (0.06, -0.15, -0.06, 1.0, 1.07, 1.034),   # TIED to the sleeve's offset: the dome seats on its band
}


def mirror_params(p):
    return (-p[0], p[1], p[2], p[3], p[4], p[5])


def poke_cost(name, poses):
    v = _poke_of(name, poses)
    return 1.5 * v[0] + sum(v[1:]) / max(1, len(v) - 1), v


def apply_revD_full(log):
    snaps = {n: snapshot(n) for n in list(REVD_L) + [k.replace('_L', '_R') for k in REVD_L]}
    for n, p in REVD_L.items():
        apply_local(n, snaps[n], p)
        log[n] = dict(params=p, poke=dict(zip(REVD_POSES[n.split('_')[0]], [round(x, 2) for x in _poke_of(n, REVD_POSES[n.split('_')[0]])])))
    # boot: 5% longer if the rest target is missed
    if log['Boot_L']['poke']['rest'] > 2.0:
        p = list(REVD_L['Boot_L']); p[4] *= 1.05; REVD_L['Boot_L'] = tuple(p); apply_local('Boot_L', snaps['Boot_L'], p)
        log['Boot_L'] = dict(params=tuple(p), poke=dict(zip(REVD_POSES['Boot'], [round(x, 2) for x in _poke_of('Boot_L', REVD_POSES['Boot'])])))
    # right side: the mirrored params, lateral sign chosen by measurement (the region frames are per side)
    for n, p in REVD_L.items():
        r = n.replace('_L', '_R'); ps = REVD_POSES[n.split('_')[0]]; best = None
        for cand in (p, mirror_params(p)):
            apply_local(r, snaps[r], cand); c, v = poke_cost(r, ps)
            if best is None or c < best[0]:
                best = (c, cand, v)
        apply_local(r, snaps[r], best[1])
        log[r] = dict(params=best[1], poke=dict(zip(ps, [round(x, 2) for x in best[2]])))
    return log


def smooth_game(angle=55, width=0.02):
    """game-build smooth read: weighted normals + smooth shading everywhere; a 1-segment bevel only on sharp
    silhouette creases (angle-limited)"""
    tris0 = tris1 = 0
    for o in bpy.data.objects:
        if not (o.get('armor_candidate') and o.type == 'MESH') or o.get('dropped_revC'):
            continue
        tris0 += sum(len(p.vertices) - 2 for p in o.data.polygons)
        for m in list(o.modifiers):
            if m.name.startswith('RevD_'):
                o.modifiers.remove(m)
        b = o.modifiers.new('RevD_Bevel', 'BEVEL'); b.width = width; b.segments = 1; b.limit_method = 'ANGLE'
        b.angle_limit = math.radians(angle); b.use_clamp_overlap = True
        wn = o.modifiers.new('RevD_WNormal', 'WEIGHTED_NORMAL'); wn.keep_sharp = True
        for p in o.data.polygons:
            p.use_smooth = True
    dg = bpy.context.evaluated_depsgraph_get()
    for o in bpy.data.objects:
        if o.get('armor_candidate') and o.type == 'MESH' and not o.get('dropped_revC'):
            ev = o.evaluated_get(dg); me = ev.to_mesh(); tris1 += sum(len(p.vertices) - 2 for p in me.polygons); ev.to_mesh_clear()
    return dict(tris_source=tris0, tris_game=tris1)


def wrap_angular(name, snap, k=1.25, mesh_prefix=None):
    """WRAP a front plate further round its limb: stretch each vertex's angle about the limb axis away from the
    plate's centre angle by k (radius and height kept) - a true wrap, unlike a flat lateral scale"""
    pose('rest'); o, a = region_axis(name); a = a.normalized(); a_, f, l = region_frame(name)
    pts = [q for vs in snap.values() for q in vs]
    def ang(q):
        r = q - o - a * (q - o).dot(a); return math.atan2(r.dot(l), r.dot(f)), r.length, (q - o).dot(a)
    angs = [ang(q)[0] for q in pts]; c = math.atan2(sum(math.sin(x) for x in angs), sum(math.cos(x) for x in angs))
    for m in _region_meshes(name):
        if mesh_prefix and not m.name.startswith(mesh_prefix):
            continue
        Wi = m.matrix_world.inverted()
        for v, q in zip(m.data.vertices, snap[m.name]):
            th, r, h = ang(q); d = math.atan2(math.sin(th - c), math.cos(th - c)); th2 = c + d * k
            v.co = Wi @ (o + a * h + (f * math.cos(th2) + l * math.sin(th2)) * r)
        m.data.update()


# ---------------------------------------------------------------- REV D4: winding fix for single-sided Roblox
def fix_winding(gap=0.0005):
    """The GLB pieces are unwelded triangle soups, so recalc_face_normals could not propagate one orientation and
    about half the faces of the thick shells point inward: in Roblox (single-sided) those faces vanish and the body
    shows through as 'speckle'. Fix: weld each mesh (merge by distance), recalc per connected island, then for OPEN
    islands flip the whole island if most of its area faces the body (closed islands come out outward by recalc)."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    pose('rest'); body = bpy.data.objects['TankBody']
    bv = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])
    out = {}
    for o in bpy.data.objects:
        if not (o.get('armor_candidate') and o.type == 'MESH'):
            continue
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=gap)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.faces.ensure_lookup_table(); seen = set(); flipped = 0; W = o.matrix_world; N3 = W.to_3x3()
        for f in bm.faces:
            if f.index in seen:
                continue
            isl = []; st = [f]; seen.add(f.index)
            while st:
                g = st.pop(); isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index); st.append(h)
            closed = all(len(e.link_faces) == 2 for g in isl for e in g.edges)
            if closed:
                continue
            s = 0.0
            for g in isl:
                c = W @ g.calc_center_median(); loc, nrm, idx, d = bv.find_nearest(c)
                if loc is not None:
                    s += (N3 @ g.normal).dot((c - loc).normalized()) * g.calc_area()
            if s < 0:
                bmesh.ops.reverse_faces(bm, faces=isl); flipped += len(isl)
        bm.to_mesh(o.data); o.data.update(); bm.free()
        out[o.name] = flipped
    return out


def culled_inward_stats():
    """share of each region's faces whose normal points at the body AND that are not shadowed by another face of the
    same piece in front (a visible face pointing away from the camera = a hole in Roblox)"""
    from mathutils.bvhtree import BVHTree
    pose('rest'); body = bpy.data.objects['TankBody']
    bv = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])
    dg = bpy.context.evaluated_depsgraph_get(); res = {}
    for n, root in mask_regions().items():
        verts = []; polys = []; nrms = []
        for o in [x for x in [root] + list(root.children_recursive) if x.type == 'MESH' and not x.get('dropped_revC')]:
            ev = o.evaluated_get(dg); me = ev.to_mesh(); Wm = ev.matrix_world; b = len(verts)
            verts += [Wm @ v.co for v in me.vertices]
            for p in me.polygons:
                polys.append(tuple(b + i for i in p.vertices)); nrms.append((Wm.to_3x3() @ p.normal).normalized())
            ev.to_mesh_clear()
        ab = BVHTree.FromPolygons(verts, polys); bad = tot = 0
        for i, p in enumerate(polys):
            c = sum((verts[k] for k in p), Vector()) / len(p); loc, nrm, idx, d = bv.find_nearest(c)
            if loc is None:
                continue
            out_dir = (c - loc).normalized()
            hit = ab.ray_cast(c + out_dir * 0.002, out_dir, 0.6)      # is there piece surface further OUT?
            if hit[0] is None:                                        # this is an outermost face
                tot += 1
                if nrms[i].dot(out_dir) < 0:
                    bad += 1
        res[n] = round(100.0 * bad / max(1, tot), 1)
    return res


def fix_winding_geo(reach=0.6):
    """per-face, purely geometric: a face with NO surface of its own region further out (along the direction away
    from the nearest body point) is an OUTER face and must face outward; any other face is an inner wall and must
    face the body. (fix_winding's weld+recalc made the thighs worse: their islands are non-manifold.)"""
    import bmesh
    from mathutils.bvhtree import BVHTree
    pose('rest'); body = bpy.data.objects['TankBody']
    bv = BVHTree.FromPolygons([body.matrix_world @ v.co for v in body.data.vertices], [tuple(p.vertices) for p in body.data.polygons])
    out = {}
    for n, root in mask_regions().items():
        objs = [x for x in [root] + list(root.children_recursive) if x.type == 'MESH']
        verts = []; polys = []
        for o in objs:
            Wm = o.matrix_world; b = len(verts)
            verts += [Wm @ v.co for v in o.data.vertices]; polys += [tuple(b + i for i in p.vertices) for p in o.data.polygons]
        ab = BVHTree.FromPolygons(verts, polys); flipped = 0
        for o in objs:
            Wm = o.matrix_world; N3 = Wm.to_3x3(); bm = bmesh.new(); bm.from_mesh(o.data); bad = []
            for f in bm.faces:
                c = Wm @ f.calc_center_median(); loc, nrm, idx, d = bv.find_nearest(c)
                if loc is None:
                    continue
                od = (c - loc)
                od = od.normalized() if od.length > 1e-6 else (N3 @ f.normal).normalized()
                outer = ab.ray_cast(c + od * 0.002, od, reach)[0] is None
                facing_out = (N3 @ f.normal).dot(od) > 0
                if outer != facing_out:
                    bad.append(f)
            if bad:
                bmesh.ops.reverse_faces(bm, faces=bad); flipped += len(bad)
            bm.to_mesh(o.data); o.data.update(); bm.free()
        out[n] = flipped
    return out

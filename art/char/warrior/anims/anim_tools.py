# Warrior attack clips (MAX 20.11, Orel: "real animations"): authoring helpers. Rig = the in-game warrior rig
# (assets/char/warrior/char_warrior_rig.fbx, imported as-is: studs, hips at 0, Blender front -Y, character right -X).
# Poses are authored as world-axis rotations on pose bones; clips are sampled per frame and later converted to
# Roblox Bone.Transform values (export_kfs.py) against the bone rest frames measured in Studio.
# No root motion: Root / HumanoidRootNode are never keyed; LowerTorso gets rotation only (+ a small in-place dip).
# Usage (Blender MCP): exec(open(<this>).read())
import math
import os
import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 60
ARM = 'R15Rig'
SWORD = 'SwordProxy'
BLADE_LEN = 4.5          # WarriorKitConfig.Visuals.BladeLength (Stormrend proxy for previews only)
FRONT = Vector((0, -1, 0)); UP = Vector((0, 0, 1)); RIGHT = Vector((-1, 0, 0))   # character frame in Blender


def arm():
    return bpy.data.objects[ARM]


def upd():
    bpy.context.view_layer.update()


def reset_pose():
    for pb in arm().pose.bones:
        pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = Quaternion(); pb.location = Vector(); pb.scale = Vector((1, 1, 1))
    upd()


def rot(bone, axis, deg):
    """rotate a pose bone by deg about a WORLD (armature-space) axis through its head, on top of its current pose"""
    pb = arm().pose.bones[bone]; upd()
    R = pb.matrix.to_3x3().normalized(); a = (R.inverted() @ Vector(axis)).normalized()
    pb.rotation_quaternion = (pb.rotation_quaternion @ Quaternion(a, math.radians(deg))).normalized(); upd()


def aim(bone, direction, weight=1.0):
    """swing a bone (shortest arc) so its head->tail direction points along a WORLD direction (weight 0..1)"""
    pb = arm().pose.bones[bone]; upd()
    cur = (pb.tail - pb.head).normalized(); d = Vector(direction).normalized()
    q = cur.rotation_difference(d)
    ang = q.angle * weight; ax = q.axis
    if ang > 1e-5:
        rot(bone, ax, math.degrees(ang))


def blade_dir():
    upd(); return (bpy.data.objects[SWORD].matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


def blade_to(direction, roll_bone='RightLowerArm', wrist='RightHand', wrist_max=35.0):
    """point the sword: roll the forearm about its own axis (pronation) for the best match, then a limited wrist bend"""
    d = Vector(direction).normalized(); pb = arm().pose.bones[roll_bone]; upd()
    ax = (pb.tail - pb.head).normalized(); b = blade_dir()
    bp = (b - ax * b.dot(ax)); dp = (d - ax * d.dot(ax))
    if bp.length > 1e-4 and dp.length > 1e-4:
        bp.normalize(); dp.normalize()
        ang = math.degrees(math.atan2(bp.cross(dp).dot(ax), bp.dot(dp)))
        rot(roll_bone, ax, ang)
    b = blade_dir(); q = b.rotation_difference(d); ang = min(math.degrees(q.angle), wrist_max)
    if ang > 0.5:
        rot(wrist, q.axis, ang)


def dip(z):
    """in-place hip dip (LowerTorso local translation along world Z); never moves the root"""
    pb = arm().pose.bones['LowerTorso']; upd()
    M = pb.matrix.to_3x3().normalized()
    pb.location = pb.location + M.inverted() @ Vector((0, 0, z)); upd()


def snapshot():
    return {pb.name: (pb.rotation_quaternion.copy(), pb.location.copy()) for pb in arm().pose.bones}


def apply(snap):
    for n, (q, l) in snap.items():
        pb = arm().pose.bones[n]; pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = q.copy(); pb.location = l.copy()
    upd()


def key(snap, frame, bones=None):
    apply(snap)
    for pb in arm().pose.bones:
        if pb.name in ('Root', 'HumanoidRootNode') or (bones and pb.name not in bones):
            continue
        pb.keyframe_insert('rotation_quaternion', frame=frame)
        if pb.name == 'LowerTorso':
            pb.keyframe_insert('location', frame=frame)


def sword_proxy():
    """blade-up box sword parented to RightHand at the rest grip (fist centre), like the game's rest weld"""
    if SWORD in bpy.data.objects:
        return bpy.data.objects[SWORD]
    import bmesh
    bm = bmesh.new()
    def box(c, s):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r['verts']:
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    box((0, 0, 0.0), (0.16, 0.16, 0.9))               # grip, centred on the fist
    box((0, 0, 0.5), (0.9, 0.22, 0.14))               # guard
    box((0, 0, 0.55 + BLADE_LEN / 2), (0.35, 0.08, BLADE_LEN))   # blade (BladeWidth 0.35)
    me = bpy.data.meshes.new(SWORD); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(SWORD, me); bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new('SwordProxyMat'); mat.diffuse_color = (0.75, 0.8, 0.95, 1); me.materials.append(mat)
    set_grip('game')
    return ob


GRIPS = {   # blade direction / blade-width direction at the REST pose, world (Blender) axes
    'game': (Vector((0, 0, 1)), Vector((1, 0, 0))),                      # today's rest weld: blade up along the arm
    'proposed': (Vector((0, -0.70, -0.71)), Vector((0, -0.71, 0.70))),   # blade out of the fist, forward and 45 deg
}                                                                         # DOWN at rest (clear of the legs), edges fwd/back


def set_grip(name):
    ob = bpy.data.objects[SWORD]; a = arm(); pose = snapshot(); reset_pose()
    pb = a.pose.bones['RightHand']; fist = pb.head.lerp(pb.tail, 0.45)
    z, x = GRIPS[name]; z = z.normalized(); x = (x - z * x.dot(z)).normalized(); y = z.cross(x)
    M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = fist
    ob.parent = None; ob.matrix_world = M
    ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = 'RightHand'; ob.matrix_world = M
    upd(); apply(pose)
    return name


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'; sc.render.fps = FPS
    sc.render.resolution_x, sc.render.resolution_y = 640, 640
    sc.view_settings.view_transform = 'Standard'
    w = sc.world or bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.57, 0.62, 1)
    if 'AnimSun' not in bpy.data.objects:
        s = bpy.data.objects.new('AnimSun', bpy.data.lights.new('AnimSun', 'SUN')); sc.collection.objects.link(s)
        s.data.energy = 3.0; s.rotation_euler = (math.radians(50), 0, math.radians(-30))
    if 'AnimCam' not in bpy.data.objects:
        c = bpy.data.objects.new('AnimCam', bpy.data.cameras.new('AnimCam')); sc.collection.objects.link(c); c.data.lens = 50
    sc.camera = bpy.data.objects['AnimCam']
    return sc


CAMS = {   # (direction from the target, distance): the game camera sits ~12-14 studs away
    'game_behind': (Vector((0.25, 1.0, 0.45)), 13.0),     # third person: behind, above, slightly right
    'front34': (Vector((-0.8, -1.0, 0.25)), 13.0),        # front three-quarter from the sword side
    'side': (Vector((-1.0, 0.0, 0.12)), 13.0),
    'top': (Vector((0.0, 0.05, 1.0)), 13.0),
}


def cam(view, target=Vector((0, 0, 0.3))):
    d, dist = CAMS[view]; c = bpy.data.objects['AnimCam']
    c.location = target + d.normalized() * dist
    c.rotation_euler = (target - c.location).to_track_quat('-Z', 'Y').to_euler()


def render(path):
    sc = bpy.context.scene; sc.render.filepath = path
    with bpy.context.temp_override(window=bpy.context.window_manager.windows[0], scene=sc):
        bpy.ops.render.render(write_still=True)
    return path


def sheet(paths, out, cols):
    import numpy as np
    ims = []
    for p in paths:
        im = bpy.data.images.load(p); w, h = im.size
        ims.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)); bpy.data.images.remove(im)
    h, w = ims[0].shape[:2]; rows = (len(ims) + cols - 1) // cols
    g = np.ones((rows * h, cols * w, 4), dtype=np.float32)
    for i, a in enumerate(ims):
        r = rows - 1 - i // cols; c = i % cols          # Blender pixel rows start at the bottom
        g[r * h:(r + 1) * h, c * w:(c + 1) * w] = a
    im = bpy.data.images.new('sheet', cols * w, rows * h, alpha=True); im.pixels = g.ravel()
    im.filepath_raw = out; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
    return out

# Archer basic-attack clips (MAX 2.12.2026: only the three Quick Shots for now; Pierce / Net / Escape wait for DANA's
# timings). Authored on the in-game archer rig (assets/char/archer/char_archer_rig.fbx, armature R15Rig, Blender front
# -Y, up +Z, character right -X). Reuses the warrior pipeline: exec anim_tools.py, warrior_clips.py and export_kfs.py
# first, then this file (it replaces CLIPS).
# Format (MAX 2.12): ONE Full clip per attack + WindupEnd / ActiveEnd (clip-local seconds) in splits.json.
# Phase times = BOB's resolved list (src/shared/Kits/Archer.luau over ArcherKitConfig, pick "Three"):
#   ArcherShot1 0.15 / 0.10 / 0.20,  ArcherShot2 0.15 / 0.10 / 0.20,  ArcherShot3 0.10 / 0.10 / 0.10
#   (windup / active / recovery; the windups and recoveries are still BOB placeholders, DANA to confirm).
# The bow rides the LeftHand bone (ModelSwapConfig: Hand LeftHand, rigged grip = LeftGrip * (90,0,0), i.e. the bow
# stands straight up along the hanging arm at rest). Two additions to the warrior pose model:
#   bow = world direction for the bow's long axis (the left wrist turns to give it); boww = its weight
#   rik = right-wrist IK target, an offset from the Head bone's head in world axes (the draw anchor); rikw = weight
# Both blend smoothly to the plain arm directions as their weight goes to 0 (rest keys leave them out).
import json
import math
import os

from mathutils import Matrix, Vector

BOW = 'BowProxy'
BOW_LEN = 3.2            # Stormstring bow at 0.8 of BowLength 4 (preview only)
GRIP = Vector((1.25, 0.0, -0.275))   # LeftGrip attachment (RootPart space, Roblox (-1.25, -0.275, 0)) in Blender axes


def blade_dir():          # no sword: warrior_clips' blade term is inert
    return Vector((0, 0, 1))


def blade_to(direction, roll_bone='RightLowerArm', wrist='RightHand', wrist_max=35.0):
    return None


def bow_proxy():
    """vertical bow stick + string at the rest grip, parented to the LeftHand bone (preview only, not exported)"""
    if BOW in bpy.data.objects:
        return bpy.data.objects[BOW]
    import bmesh
    bm = bmesh.new()

    def box(c, s):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r['verts']:
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    box((0, 0, 0), (0.14, 0.18, 0.5))                       # grip
    for sgn in (-1, 1):                                     # limbs, curving away from the string (front, -Y)
        box((0, -0.12, sgn * 0.75), (0.1, 0.12, 1.0))
        box((0, -0.02, sgn * 1.45), (0.08, 0.1, 0.5))
    box((0, 0.22, 0), (0.03, 0.03, BOW_LEN - 0.1))          # string, archer side (+Y = towards her at rest)
    me = bpy.data.meshes.new(BOW); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(BOW, me); bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new('BowProxyMat'); mat.diffuse_color = (0.85, 0.6, 0.25, 1); me.materials.append(mat)
    a = arm(); pose = snapshot(); reset_pose()
    M = Matrix.Translation(GRIP)
    ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = 'LeftHand'; ob.matrix_world = M
    upd(); apply(pose)
    return ob


def bow_axis():
    upd(); return (bpy.data.objects[BOW].matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


def _ik_dirs(side, target, pole):
    """two-bone IK in world space: directions for <side>UpperArm and <side>LowerArm so the wrist reaches target"""
    a = arm(); ua = a.pose.bones[side + 'UpperArm']; la = a.pose.bones[side + 'LowerArm']; upd()
    S = ua.head.copy(); L1 = (ua.tail - ua.head).length; L2 = (la.tail - la.head).length
    D = target - S; d = max(min(D.length, L1 + L2 - 1e-3), abs(L1 - L2) + 1e-3); n = D.normalized()
    u = (L1 * L1 - L2 * L2 + d * d) / (2 * d); h = max(L1 * L1 - u * u, 0.0) ** 0.5
    p = Vector(pole) - n * Vector(pole).dot(n); p = p.normalized() if p.length > 1e-5 else Vector((0, 0, 1))
    E = S + n * u + p * h
    return (E - S).normalized(), (S + n * d - E).normalized()


ELBOW_POLE = (-0.80, 0.50, -0.25)   # right elbow out to her right, back and up (the long-armed rig puts the elbow out to her right, level with the arrow)
_base_pose_from = pose_from
_base_lerp = lerp_params


def pose_from(p):
    _base_pose_from(p)
    w = p.get('rikw', 0.0)
    if w > 1e-4 and p.get('rik') is not None:
        a = arm(); upd()
        tgt = a.pose.bones['Head'].head + Vector(p['rik'])
        iu, il = _ik_dirs('Right', tgt, ELBOW_POLE)
        ua = a.pose.bones['RightUpperArm']; la = a.pose.bones['RightLowerArm']
        cu = (ua.tail - ua.head).normalized(); cl = (la.tail - la.head).normalized()
        aim('RightUpperArm', slerp_dir(cu, iu, w)); aim('RightLowerArm', slerp_dir(cl, il, w))
    w = p.get('boww', 0.0)
    if w > 1e-4 and p.get('bow') is not None:
        b = bow_axis(); d = slerp_dir(b, Vector(p['bow']).normalized(), w)
        q = b.rotation_difference(d)
        if q.angle > 1e-4:
            rot('LeftHand', q.axis, math.degrees(q.angle))
    if p.get('flip'):
        rot('LowerTorso', (1, 0, 0), p['flip'])     # whole body about the hips; - = backwards (a backflip)
    return snapshot()


def lerp_params(p, q, t):
    out = _base_lerp(p, q, t)
    for k in ('rik', 'bow'):
        a, b = p.get(k), q.get(k)
        wa = p.get(k + 'w', 1.0 if a is not None else 0.0); wb = q.get(k + 'w', 1.0 if b is not None else 0.0)
        a = Vector(a) if a is not None else (Vector(b) if b is not None else None)
        b = Vector(b) if b is not None else a
        out[k] = None if a is None else a.lerp(b, t)
        out[k + 'w'] = wa + (wb - wa) * t
    out['flip'] = p.get('flip', 0.0) + (q.get('flip', 0.0) - p.get('flip', 0.0)) * t
    return out


# ------------------------------------------------------------------ shared key poses
# Hanging arms after the shot: the bow arm low and a little ahead, the draw hand relaxed by the hip.
HANG = dict(rua=(-0.30, 0.05, -0.95), rla=(-0.20, -0.25, -0.95))
# Nock: torso half turned (left shoulder to the target), bow raised ahead and canted, the draw hand at the string.
NOCK = dict(hip=-18, chest=-28, dip=-0.06, bend=0.5, stance=0.4, head=40,
            lua=(0.10, -0.92, -0.25), lla=(0.05, -0.95, -0.20), bow=(0.10, -0.25, 0.96),
            rik=(0.05, -1.05, -0.45), **HANG)
# Full draw: three-quarter side-on, bow arm straight at the target at shoulder height, bow upright, draw hand anchored at the right
# cheek, head turned back to the target.
DRAWN = dict(hip=-22, chest=-38, dip=-0.08, bend=0.6, stance=0.5, head=58,
             lua=(-0.02, -1.0, 0.10), lla=(-0.02, -1.0, 0.08), bow=(0.0, 0.05, 1.0),
             rik=(-0.15, -0.35, -0.02), **HANG)
# Release: the draw hand flies straight back past the ear, the bow hand gives a small forward push.
LOOSE = dict(DRAWN, rik=(-0.40, 0.25, 0.00), lua=(-0.02, -1.0, 0.06), lla=(-0.02, -1.0, 0.02))
# After the shot: turning back, bow arm lowering ahead, draw hand coming down.
SETTLE = dict(hip=-14, chest=-20, dip=-0.05, bend=0.4, stance=0.2, head=30,
              lua=(0.20, -0.70, -0.68), lla=(0.10, -0.60, -0.79), bow=(0.15, -0.55, 0.82),
              rua=(-0.35, 0.20, -0.91), rla=(-0.30, -0.35, -0.89))

# ------------------------------------------------------------------ Quick Shot 1 (0.15 / 0.10 / 0.20)
SHOT1 = [
    (0.00, P()),
    (0.07, P(**NOCK)),
    (0.15, P(**DRAWN), 'lin'),
    (0.19, P(**LOOSE)),
    (0.27, P(**dict(LOOSE, rik=(-0.45, 0.35, -0.10)))),
    (0.37, P(**SETTLE)),
    (0.45, P()),
]

# ------------------------------------------------------------------ Quick Shot 2 (0.15 / 0.10 / 0.20)
# Same rhythm, lower and canted: knees deeper, weight on the front (left) foot, the bow tipped 25 deg to her right.
DRAWN2 = dict(DRAWN, dip=-0.16, bend=1.0, stance=-0.2, tilt=-3, bow=(-0.42, 0.05, 0.91),
              rik=(-0.15, -0.32, -0.06), lua=(-0.02, -1.0, 0.02), lla=(-0.02, -1.0, 0.0))
SHOT2 = [
    (0.00, P()),
    (0.07, P(**dict(NOCK, dip=-0.12, bend=0.8, stance=0.0, bow=(-0.25, -0.20, 0.95)))),
    (0.15, P(**DRAWN2), 'lin'),
    (0.19, P(**dict(DRAWN2, rik=(-0.40, 0.25, -0.04), lua=(-0.02, -1.0, -0.02)))),
    (0.27, P(**dict(DRAWN2, rik=(-0.45, 0.32, -0.14), dip=-0.14))),
    (0.37, P(**SETTLE)),
    (0.45, P()),
]

# ------------------------------------------------------------------ Quick Shot 3, the closer (0.10 / 0.10 / 0.10)
# A snap shot with power: wider stance, leaning back a touch, a deeper anchor; on the release the bow arm kicks
# forward-down and the draw hand flies far back.
DRAWN3 = dict(DRAWN, dip=-0.12, bend=0.9, stance=0.7, lean=-6, rik=(-0.17, -0.28, -0.02))
SHOT3 = [
    (0.00, P()),
    (0.10, P(**DRAWN3), 'lin'),
    (0.13, P(**dict(DRAWN3, rik=(-0.45, 0.40, 0.05), lean=-2, lua=(-0.02, -0.98, -0.18), lla=(-0.02, -0.96, -0.25),
                    bow=(0.0, -0.20, 0.98)))),
    (0.20, P(**dict(SETTLE, lean=-2, rua=(-0.55, 0.45, -0.70)))),
    (0.30, P()),
]

# ------------------------------------------------------------------ Piercing Arrow (charge 1 s, then 0.10 / 0.10 / 0.50)
# A deep, slow draw: wider stance, leaning back a touch, the anchor pulled further back. The hold trembles. The
# release kicks the whole body back and the bow arm up; the long recovery (72%) lets her come down from it.
DRAWP = dict(DRAWN, hip=-26, chest=-42, dip=-0.14, bend=1.0, stance=0.8, lean=-4, head=64,
             rik=(-0.13, -0.22, -0.04))
PIERCE_START = [(0.00, P()), (0.10, P(**NOCK)), (0.25, P(**DRAWP))]
PIERCE_HOLD = [
    (0.00, P(**DRAWP)),
    (0.20, P(**dict(DRAWP, rik=(-0.14, -0.20, -0.03), lua=(-0.03, -1.0, 0.11)))),
    (0.40, P(**dict(DRAWP, dip=-0.16, rik=(-0.12, -0.21, -0.05), lua=(-0.01, -1.0, 0.09)))),
    (0.60, P(**dict(DRAWP, rik=(-0.14, -0.19, -0.04), lua=(-0.02, -1.0, 0.11)))),
    (0.80, P(**DRAWP)),
]
PIERCE_RELEASE = [
    (0.00, P(**DRAWP)),
    (0.10, P(**dict(DRAWP, rik=(-0.14, -0.15, -0.04))), 'lin'),
    (0.13, P(**dict(DRAWP, rik=(-0.50, 0.45, 0.05), lean=-9, dip=-0.10,
                    lua=(-0.02, -0.96, 0.28), lla=(-0.02, -0.94, 0.33), bow=(0.0, 0.30, 0.95)))),
    (0.22, P(**dict(DRAWP, rik=(-0.52, 0.50, -0.05), lean=-7, dip=-0.12,
                    lua=(-0.02, -0.97, 0.22), lla=(-0.02, -0.96, 0.25), bow=(0.0, 0.25, 0.97)))),
    (0.45, P(**SETTLE)),
    (0.70, P()),
]

# ------------------------------------------------------------------ Net Shot (0.20 / 0.10 / 0.30)
# Low and deliberate: she drops into a crouch and tips the bow almost flat (the net arrow is heavy), a short draw,
# then rises out of it.
DRAWN_NET = dict(DRAWN, dip=-0.30, bend=1.6, stance=0.6, lean=6, hlean=6, bow=(-0.88, 0.0, 0.47),
                 rik=(-0.12, -0.40, -0.12), lua=(-0.02, -1.0, -0.05), lla=(-0.02, -1.0, -0.08))
NET = [
    (0.00, P()),
    (0.10, P(**dict(NOCK, dip=-0.22, bend=1.3, stance=0.5, bow=(-0.60, -0.20, 0.77)))),
    (0.20, P(**DRAWN_NET), 'lin'),
    (0.23, P(**dict(DRAWN_NET, rik=(-0.40, 0.22, -0.08), lua=(-0.02, -1.0, -0.01)))),
    (0.32, P(**dict(DRAWN_NET, rik=(-0.44, 0.30, -0.16), dip=-0.26))),
    (0.46, P(**dict(SETTLE, dip=-0.12, bend=0.8))),
    (0.60, P()),
]

# ------------------------------------------------------------------ Escape "Back": backflip (0.25 / 0.00 / 0.15)
# The server dashes her 12 studs backwards during the 0.25 s windup (no root motion here). Crouch, a full backflip
# about the hips with the knees tucked, land in a crouch at 0.25, stand up by 0.40. flip -360 = the rest pose again.
TUCK = dict(bend=2.2, lunge=0.0, rua=(-0.35, -0.70, 0.62), rla=(-0.20, -0.90, -0.38),
            lua=(0.35, -0.70, 0.62), lla=(0.20, -0.90, -0.38), bow=(0.30, -0.40, 0.87))
ESCAPE = [
    (0.00, P()),
    (0.05, P(dip=-0.30, bend=1.5, hlean=12, lean=6, rua=(-0.40, -0.30, -0.87), lua=(0.40, -0.30, -0.87))),
    (0.10, P(**dict(TUCK, dip=0.60), flip=-110), 'lin'),
    (0.17, P(**dict(TUCK, dip=0.85), flip=-230), 'lin'),
    (0.25, P(dip=-0.35, bend=1.7, hlean=8, lean=4, flip=-360,
             rua=(-0.55, -0.40, -0.73), lua=(0.55, -0.40, -0.73))),
    (0.40, P(flip=-360)),
]

# name: keys; split = (WindupEnd, ActiveEnd); clip instance name = 'Archer_' + name (BOB's keys).
# PLACEHOLDER TIMINGS (BOB, not yet signed off by DANA): every clip here except the 0.10 Active of the shots.
CLIPS = {
    'Combo1': dict(keys=SHOT1, split=(0.15, 0.25)),
    'Combo2': dict(keys=SHOT2, split=(0.15, 0.25)),
    'Combo3': dict(keys=SHOT3, split=(0.10, 0.20)),
    'Pierce_ChargeStart': dict(keys=PIERCE_START, split=None),
    'Pierce_ChargeHold': dict(keys=PIERCE_HOLD, split=None, loop=True),
    'Pierce_Release': dict(keys=PIERCE_RELEASE, split=(0.10, 0.20)),
    'Net': dict(keys=NET, split=(0.20, 0.30)),
    'Escape_Back': dict(keys=ESCAPE, split=(0.25, 0.25)),   # no Active phase: both splits at the landing
}
for _s in CLIPS.values():   # build_action (warrior_clips) reads 'phases'; markers only, nothing depends on them
    _s['phases'] = None if _s['split'] is None else (_s['split'][0], _s['split'][1], _s['keys'][-1][0])


def export_archer(rest_path, out_dir):
    """one Full clip per action (markers StrikeStart / RecoverStart for authoring only) + splits.json"""
    rest = json.load(open(rest_path, encoding='utf-8')); os.makedirs(out_dir, exist_ok=True); splits = {}
    for name, spec in CLIPS.items():
        arm().animation_data.action = bpy.data.actions[name]
        keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
        n = round(clip_length(name) * FPS); nm = f'Archer_{name}'
        mk = () if spec['split'] is None else ((round(spec['split'][0] * FPS), 'StrikeStart'),
                                               (round(spec['split'][1] * FPS), 'RecoverStart'))
        xml = kfs_xml(nm, rest, range(0, n + 1), 0.0, keyed, loop=bool(spec.get('loop')), markers=mk)
        open(os.path.join(out_dir, nm + '.rbxmx'), 'w', encoding='utf-8').write(xml)
        splits[nm] = dict(Length=round(n / FPS, 4), Loop=bool(spec.get('loop')),
                          UpperBodyOnly=bool(spec.get('bones')))
        if spec['split']:
            splits[nm].update(WindupEnd=spec['split'][0], ActiveEnd=spec['split'][1])
    json.dump(splits, open(os.path.join(out_dir, 'splits.json'), 'w', encoding='utf-8'), indent=1)
    return splits

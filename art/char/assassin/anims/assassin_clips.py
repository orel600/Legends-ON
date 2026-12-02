# Assassin basic-attack clips (MAX 2.12.2026): the default "FourStabs" combo with the Twin Hooked Blades.
# Authored on the in-game assassin rig (assets/char/assassin/char_assassin_rig.fbx, armature R15Rig, Blender front -Y,
# up +Z, character right -X). Reuses the warrior pipeline: exec anim_tools.py, warrior_clips.py and export_kfs.py first,
# then this file (it replaces CLIPS and steers both blades itself).
# Format (MAX 2.12): ONE Full clip per attack + WindupEnd / ActiveEnd (clip-local seconds) in splits.json.
# Phase times = BOB's resolved list (src/shared/Kits/Assassin.luau over AssassinKitConfig, pick "FourStabs"):
#   AssassinStab1..4  0.10 / 0.10 / 0.05 each (total 0.25 s; BOB placeholders, DANA to confirm)
# She is never slowed (no MoveSpeedMultiplier anywhere in her kit), so the clips are UPPER BODY ONLY.
# Blades (ModelSwapConfig + TwinHooksBuilder): BladeL model in the RIGHT hand, BladeR in the LEFT, each riding its hand
# Bone; rigged rest = Grip * (90, 0, 0), blade +Y up the hanging arm = a REVERSE grip (blade along the forearm, tip
# towards the elbow). Blade 2.39 studs, pivot at the grip centre. With no wrist bend the blade trails along the forearm,
# which is exactly the reverse-grip slash; 'rb' / 'lb' (world directions, weights rbw / lbw) cock a wrist when a
# stab needs the tip somewhere else.
import json
import math
import os

from mathutils import Matrix, Vector

BLADES = {'R': ('BladeProxyR', 'RightLowerArm', 'RightHand', Vector((-1.437, 0.0, -0.275))),
          'L': ('BladeProxyL', 'LeftLowerArm', 'LeftHand', Vector((1.437, 0.0, -0.275)))}


def blade_dir():          # warrior's single-blade term is unused here
    return Vector((0, 0, 1))


def blade_to(direction, roll_bone='RightLowerArm', wrist='RightHand', wrist_max=35.0):
    return None


def blade_proxies():
    """reverse-grip blades at the rest grips, parented to the hand bones (preview only, not exported)"""
    import bmesh
    a = arm(); pose = snapshot(); reset_pose()
    for side, (name, _, hand, grip) in BLADES.items():
        if name in bpy.data.objects:
            continue
        bm = bmesh.new()

        def box(c, s):
            r = bmesh.ops.create_cube(bm, size=1.0)
            for v in r['verts']:
                v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
        box((0, 0, -0.15), (0.14, 0.14, 0.6))          # handle
        box((0, 0, 1.0), (0.32, 0.05, 1.7))            # blade, tip at +1.85 (towards the elbow at rest)
        box((0.18, 0, 1.75), (0.25, 0.05, 0.3))        # hook
        me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        mat = bpy.data.materials.new(name + 'Mat'); mat.diffuse_color = (0.8, 0.85, 0.95, 1); me.materials.append(mat)
        ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = hand; ob.matrix_world = Matrix.Translation(grip)
    upd(); apply(pose)


def _blade_axis(side):
    upd(); return (bpy.data.objects[BLADES[side][0]].matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


def _steer(side, d, w, wmax):
    """roll the forearm about its axis for the best match, then a limited wrist bend (warrior blade_to, per side)"""
    _, roll_bone, wrist, _ = BLADES[side]
    b0 = _blade_axis(side); d = slerp_dir(b0, Vector(d).normalized(), w)
    pb = arm().pose.bones[roll_bone]; upd()
    ax = (pb.tail - pb.head).normalized()
    bp = b0 - ax * b0.dot(ax); dp = d - ax * d.dot(ax)
    if bp.length > 0.05 and dp.length > 0.05:
        bp.normalize(); dp.normalize()
        rot(roll_bone, ax, math.degrees(math.atan2(bp.cross(dp).dot(ax), bp.dot(dp))))
    b = _blade_axis(side); q = b.rotation_difference(d); ang = min(math.degrees(q.angle), wmax)
    if ang > 0.5:
        rot(wrist, q.axis, ang)


_base_pose_from = pose_from
_base_lerp = lerp_params


def pose_from(p):
    _base_pose_from(p)
    for side, k in (('R', 'rb'), ('L', 'lb')):
        if p.get(k) is not None and p.get(k + 'w', 0.0) > 1e-4:
            _steer(side, p[k], p[k + 'w'], p.get(k + 'max', 90.0))
    return snapshot()


def lerp_params(p, q, t):
    out = _base_lerp(p, q, t)
    for k in ('rb', 'lb'):
        a, b = p.get(k), q.get(k)
        wa = p.get(k + 'w', 1.0 if a is not None else 0.0); wb = q.get(k + 'w', 1.0 if b is not None else 0.0)
        a = Vector(a) if a is not None else (Vector(b) if b is not None else None)
        b = Vector(b) if b is not None else a
        out[k] = None if a is None else a.lerp(b, t)
        out[k + 'w'] = wa + (wb - wa) * t
        out[k + 'max'] = p.get(k + 'max', 90.0) + (q.get(k + 'max', 90.0) - p.get(k + 'max', 90.0)) * t
    return out


def M(p):
    """mirror a pose left <-> right (Blender x flips; yaw / roll change sign; arms and blades swap)"""
    q = dict(p)
    for k in ('hip', 'chest', 'head', 'spin', 'stance', 'tilt'):
        q[k] = -p[k]
    flip = lambda v: None if v is None else (-v[0], v[1], v[2])
    q['rua'], q['lua'] = flip(p['lua']), flip(p['rua'])
    q['rla'], q['lla'] = flip(p['lla']), flip(p['rla'])
    for a, b in (('rb', 'lb'),):
        q[a], q[b] = flip(p.get(b)), flip(p.get(a))
        for s in ('w', 'max'):
            for x, y in ((a, b), (b, a)):
                if y + s in p:
                    q[x + s] = p[y + s]
                else:
                    q.pop(x + s, None)
    return q


UPPER = ('UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand')
# The off hand in a low guard, its blade trailing along the forearm.
OFF_GUARD = dict(lua=(0.45, -0.55, -0.70), lla=(0.10, -0.95, 0.30))

# ------------------------------------------------------------------ Stab 1: right reverse-grip slash, in -> out
# Windup 0.10: the right fist coils to her left shoulder (blade trailing to the right), chest turned left.
# Active 0.10: the fist whips out across the front to her right; the blade, trailing along the forearm, cuts through.
# Recovery 0.05: snap back towards the idle.
SLASH_R = [
    (0.00, P()),
    (0.10, P(chest=26, lean=6, head=-10, rua=(0.55, -0.65, 0.20), rla=(0.90, 0.25, 0.30), **OFF_GUARD), 'lin'),
    (0.15, P(chest=0, lean=8, head=0, rua=(-0.35, -0.90, 0.05), rla=(-0.45, -0.89, 0.0), **OFF_GUARD), 'lin'),
    (0.20, P(chest=-24, lean=6, head=10, rua=(-0.88, -0.40, -0.15), rla=(-0.85, -0.20, -0.45), **OFF_GUARD)),
    (0.25, P()),
]
# ------------------------------------------------------------------ Stab 2: the same with the left blade
SLASH_L = [(k[0], M(k[1])) + tuple(k[2:]) for k in SLASH_R]

# ------------------------------------------------------------------ Stab 3: right overhand stab, down into the target
# Windup 0.10: the right fist goes up by the ear, blade pointing down. Active 0.10: drives forward and down, the wrist
# tipping the point into the target in front. Recovery 0.05.
STAB_DOWN = [
    (0.00, P()),
    (0.10, P(chest=-18, lean=-6, head=8, rua=(-0.55, 0.30, 0.78), rla=(-0.10, -0.25, 0.96),
             rb=(0.0, 0.10, -1.0), rbmax=40, **OFF_GUARD), 'lin'),
    (0.15, P(chest=-4, lean=12, head=0, rua=(-0.25, -0.90, 0.35), rla=(-0.05, -0.55, 0.83),
             rb=(0.0, -0.55, -0.84), rbmax=70, **OFF_GUARD), 'lin'),
    (0.20, P(chest=4, lean=16, head=-4, rua=(-0.20, -0.95, -0.20), rla=(-0.05, -0.85, 0.52),
             rb=(0.0, -0.40, -0.92), rbmax=70, **OFF_GUARD)),
    (0.25, P()),
]

# ------------------------------------------------------------------ Stab 4, the closer: both blades, scissor X-cut
# Windup 0.10: arms crossed in front of the chest (each fist at the other shoulder), hunched. Active 0.10: both arms
# scissor outwards at once, the blades trailing through an X in front of her. Recovery 0.05.
X_CUT = [
    (0.00, P()),
    (0.10, P(lean=12, head=4, rua=(0.55, -0.70, 0.10), rla=(0.85, 0.10, 0.50),
             lua=(-0.55, -0.70, 0.10), lla=(-0.85, 0.10, 0.50)), 'lin'),
    (0.15, P(lean=8, head=0, rua=(-0.30, -0.95, 0.0), rla=(-0.40, -0.92, -0.05),
             lua=(0.30, -0.95, 0.0), lla=(0.40, -0.92, -0.05)), 'lin'),
    (0.20, P(lean=2, head=-4, rua=(-0.88, -0.35, -0.30), rla=(-0.80, -0.15, -0.58),
             lua=(0.88, -0.35, -0.30), lla=(0.80, -0.15, -0.58))),
    (0.25, P()),
]

# ------------------------------------------------------------------ ONE continuous 1.0 s take (DANA 2.12, BOB 4b3449f)
# The four stabs read as one motion with four hit frames: each clip ends exactly on the pose the next one starts
# from (BOB chains combo steps with a 0 s fade). Junction J_n = halfway between stab n's strike end and stab n+1's
# windup, reached in the 0.05 s recovery; the segments into and out of a junction are linear, so the motion carries
# through it. Stab1 starts from idle; only Stab4 settles back to idle (a chain that stops early settles in BOB's
# runtime from the junction pose).


def mix(p, q, t=0.5):
    out = dict(p)
    for k in set(p) | set(q):
        a, b = p.get(k), q.get(k)
        if isinstance(a, (int, float)) and isinstance(b, (int, float)):
            out[k] = a + (b - a) * t
        elif a is not None and b is not None and not isinstance(a, (int, float)):
            out[k] = tuple(x + (y - x) * t for x, y in zip(a, b))
        else:
            out[k] = a if a is not None else b
    if out.get('rb') is None:
        for k in ('rbw', 'rbmax'):
            out.pop(k, None)
    return out


def _k(keys, t):
    return [k for k in keys if abs(k[0] - t) < 1e-6][0][1]


J1 = mix(_k(SLASH_R, 0.20), _k(SLASH_L, 0.10))
J2 = mix(_k(SLASH_L, 0.20), _k(STAB_DOWN, 0.10))
J3 = mix(_k(STAB_DOWN, 0.20), _k(X_CUT, 0.10))


def chain(keys, start, end):
    """the same strike keys, starting at `start` (None = idle) and ending at `end` (None = idle)"""
    ks = [list(k) for k in keys]
    if start is not None:
        ks[0] = [0.0, start, 'lin']
    if end is not None:
        ks[-1] = [0.25, end]
        ks[-2] = ks[-2][:2] + ['lin']
    return [tuple(k) for k in ks]


SLASH_R = chain(SLASH_R, None, J1)
SLASH_L = chain(SLASH_L, J1, J2)
STAB_DOWN = chain(STAB_DOWN, J2, J3)
X_CUT = chain(X_CUT, J3, None)

# name: keys; split = (WindupEnd, ActiveEnd); clip instance name = 'Assassin_' + name (BOB's keys).
# Timings FINAL (DANA, docs/concept/kit-timings-final.md): 0.10 / 0.10 / 0.05 per stab.
CLIPS = {
    'Stab1': dict(keys=SLASH_R, split=(0.10, 0.20), bones=UPPER),
    'Stab2': dict(keys=SLASH_L, split=(0.10, 0.20), bones=UPPER),
    'Stab3': dict(keys=STAB_DOWN, split=(0.10, 0.20), bones=UPPER),
    'Stab4': dict(keys=X_CUT, split=(0.10, 0.20), bones=UPPER),
}
for _s in CLIPS.values():   # build_action (warrior_clips) reads 'phases'; markers only, nothing depends on them
    _s['phases'] = None if _s['split'] is None else (_s['split'][0], _s['split'][1], _s['keys'][-1][0])


def export_assassin(rest_path, out_dir):
    """one Full clip per action (markers StrikeStart / RecoverStart for authoring only) + splits.json"""
    rest = json.load(open(rest_path, encoding='utf-8')); os.makedirs(out_dir, exist_ok=True); splits = {}
    for name, spec in CLIPS.items():
        arm().animation_data.action = bpy.data.actions[name]
        keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
        n = round(clip_length(name) * FPS); nm = f'Assassin_{name}'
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

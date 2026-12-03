# Tank clips v2 (ARI, 3.12.2026): the full Tank set WITH its approved weapon in both hands (Orel 3.12: "make the
# tank's animations, with its unique weapon built in"). The weapon is the approved design (Orel 16.11,
# tank_static_proof.png, TankKitConfig.Visuals): two rods, each through a black-purple checkered ball, a grip ring at
# the grip end, and a chain between the two rings. In combat the rods are in the hands; out of combat they stay crossed
# on the back (MAX 3.12).
# Run after anim_tools.py, warrior_clips.py, export_kfs.py and tank_clips.py (v1, for its poses and M()).
# This file adds a second held weapon (the left rod), re-defines the pose builder for two weapons, and REPLACES CLIPS.
# Grip (both hands): the rod's pivot is the grip centre in the fist; at the rest pose the ball end leaves the fist
# 45 deg between "along the forearm" and "straight forward" (the warrior's grip, so BOB's rigged-grip path is the same).
# Timings: TankKitConfig / ClassSkillConfig on main (3.12). The strike starts at WindupEnd, so the server's hit
# moment and the "Hit" marker (frame 0 of each *_Strike) match the config.
import math
from mathutils import Matrix, Vector

ST = 0.28                       # build_tank_weapons.py builds in metres: 1 stud = 0.28 m
WEAPONS = {'R': 'TankRodR', 'L': 'TankRodL'}
CHAIN_LEN = 3.8                 # TankKitConfig.Visuals.Mount.Chain.Length (studs)
_WB = {}                        # build_tank_weapons.py namespace


def make_rods(repo):
    """the approved rods (build_tank_weapons.weapon_mesh, unchanged geometry), scaled to studs, one per fist"""
    src = open(repo + '/art/char/tank/build_tank_weapons.py', encoding='utf-8').read()
    src = src.replace('N_LINKS = build()', '')          # build() would delete every object in the scene
    _WB.update({'__name__': 'tank_weapons'}); exec(src, _WB)
    me = _WB['weapon_mesh']('TankRod')
    a = arm(); pose = snapshot(); reset_pose()
    for side, name in WEAPONS.items():
        ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, me)
        if ob.name not in bpy.context.scene.collection.objects:
            bpy.context.scene.collection.objects.link(ob)
        hand = 'RightHand' if side == 'R' else 'LeftHand'; fore = 'RightLowerArm' if side == 'R' else 'LeftLowerArm'
        pb = a.pose.bones[hand]; fist = pb.head.lerp(pb.tail, 0.45)
        fb = a.pose.bones[fore]; fa = (fb.tail - fb.head).normalized()
        perp = (FRONT - fa * FRONT.dot(fa)).normalized()
        z = (fa + perp).normalized()                     # ball end: 45 deg between the forearm and forward
        x = fa.cross(perp).normalized(); y = z.cross(x)
        M = Matrix((x, y, z)).transposed().to_4x4(); M.translation = fist
        M = M @ Matrix.Diagonal((1 / ST, 1 / ST, 1 / ST, 1))
        ob.parent = None; ob.matrix_world = M
        ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = hand; ob.matrix_world = M
    upd(); apply(pose)


def wdir(side):
    upd(); return (bpy.data.objects[WEAPONS[side]].matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


def ring_pos(side):
    upd(); z = -(_WB['GRIP_LEN'] / 2 + _WB['RING_R']) * ST
    return bpy.data.objects[WEAPONS[side]].matrix_world @ Vector((0, 0, z))


def point(side, direction, roll_bone, wrist, wrist_max):
    """aim a rod: roll the forearm about its own axis for the best match, then a limited wrist bend"""
    d = Vector(direction).normalized(); pb = arm().pose.bones[roll_bone]; upd()
    d = ground_clamp(side, d)
    ax = (pb.tail - pb.head).normalized(); b = wdir(side)
    bp = (b - ax * b.dot(ax)); dp = (d - ax * d.dot(ax))
    if bp.length > 1e-4 and dp.length > 1e-4:
        bp.normalize(); dp.normalize()
        rot(roll_bone, ax, math.degrees(math.atan2(bp.cross(dp).dot(ax), bp.dot(dp))))
    b = wdir(side); q = b.rotation_difference(d); ang = min(math.degrees(q.angle), wrist_max)
    if ang > 0.5:
        rot(wrist, q.axis, ang)


BALL_AT = 3.425                 # studs from the grip centre to the ball centre (5.3 - 0.425 - 0.6 - 0.85)
GROUND = [-2.95]               # rest toe height (hips at 0), measured in measure_rest()


def ground_clamp(side, d):
    """slams: lift the rod just enough that the ball rests ON the ground instead of sinking through it"""
    f = bpy.data.objects[WEAPONS[side]].matrix_world.translation; low = GROUND[0] + 0.85 + 0.05
    if f.z + BALL_AT * d.z >= low:
        return d
    dz = max(-1.0, min(1.0, (low - f.z) / BALL_AT)); h = Vector((d.x, d.y, 0))
    h = h.normalized() if h.length > 1e-4 else FRONT.copy()
    return (h * math.sqrt(max(0.0, 1 - dz * dz)) + Vector((0, 0, dz))).normalized()


def blade_dir():                # warrior_clips' measure_rest reads the right weapon through this
    return wdir('R')


def measure_rest():
    reset_pose(); a = arm()
    for b in ('RightUpperArm', 'RightLowerArm', 'LeftUpperArm', 'LeftLowerArm'):
        pb = a.pose.bones[b]; REST[b] = (pb.tail - pb.head).normalized()
    REST['blade'] = wdir('R'); REST['lmace'] = wdir('L')
    GROUND[0] = min((a.matrix_world @ a.pose.bones[b].tail).z for b in ('LeftFoot', 'RightFoot'))
    return REST


_P1 = P


def P(**kw):
    """v1 params + lmace (left rod direction) + rknee / lknee (thigh raise, degrees: the stomp and the tuck)"""
    extra = {k: kw.pop(k, d) for k, d in (('lmace', None), ('rknee', 0.0), ('lknee', 0.0))}
    p = _P1(**kw); p.update(extra)
    return p


_LERP1 = lerp_params


def lerp_params(p, q, t):
    out = _LERP1(p, q, t)
    out['lmace'] = slerp_dir(_dir(p, 'lmace', 'lmace'), _dir(q, 'lmace', 'lmace'), t)
    for k in ('rknee', 'lknee'):
        out[k] = p[k] + (q[k] - p[k]) * t
    return out


def pose_from(p):
    reset_pose()
    if p['hip']: rot('LowerTorso', (0, 0, 1), p['hip'])
    if p['tilt']: rot('LowerTorso', (0, 1, 0), p['tilt'])
    if p['hlean']: rot('LowerTorso', (1, 0, 0), p['hlean'])
    if p['dip']: dip(p['dip'])
    if p['bend'] or p['stance'] or p['lunge']: legs(p['bend'], p['stance'], p['lunge'])
    if p['rknee']:              # thigh forward-up (-X swings the foot forward), shin folds back under it
        rot('RightUpperLeg', (1, 0, 0), -p['rknee']); rot('RightLowerLeg', (1, 0, 0), 1.1 * p['rknee'])
    if p['lknee']:
        rot('LeftUpperLeg', (1, 0, 0), -p['lknee']); rot('LeftLowerLeg', (1, 0, 0), 1.1 * p['lknee'])
    if p['chest']: rot('UpperTorso', (0, 0, 1), p['chest'])
    if p['lean']: rot('UpperTorso', (1, 0, 0), p['lean'])
    if p['head']: rot('Head', (0, 0, 1), p['head'])
    aim('RightUpperArm', _dir(p, 'rua', 'RightUpperArm')); aim('RightLowerArm', _dir(p, 'rla', 'RightLowerArm'))
    point('R', _dir(p, 'blade', 'blade'), 'RightLowerArm', 'RightHand', p['wmax'])
    aim('LeftUpperArm', _dir(p, 'lua', 'LeftUpperArm')); aim('LeftLowerArm', _dir(p, 'lla', 'LeftLowerArm'))
    point('L', _dir(p, 'lmace', 'lmace'), 'LeftLowerArm', 'LeftHand', p['wmax'])
    if p['tilt']: rot('UpperTorso', (0, 1, 0), -0.6 * p['tilt']); rot('Head', (0, 1, 0), -0.4 * p['tilt'])
    if p['spin']: rot('LowerTorso', (0, 0, 1), p['spin'])
    return snapshot()


def M(p):
    """mirror left <-> right, both arms and both rods"""
    q = dict(p)
    for k in ('hip', 'chest', 'head', 'spin', 'stance', 'tilt'):
        q[k] = -p[k]
    flip = lambda v: None if v is None else (-v[0], v[1], v[2])
    q['rua'], q['lua'] = flip(p['lua']), flip(p['rua'])
    q['rla'], q['lla'] = flip(p['lla']), flip(p['rla'])
    q['blade'], q['lmace'] = flip(p['lmace']), flip(p['blade'])
    q['rknee'], q['lknee'] = p['lknee'], p['rknee']
    return q


def mirror_dict(d):
    """the left-side twin of a right-side param dict (only the keys it has)"""
    out = dict(d)
    pairs = (('rua', 'lua'), ('rla', 'lla'), ('blade', 'lmace'))
    for r, l in pairs:
        if r in d:
            out[l] = (-d[r][0], d[r][1], d[r][2])
    return out


# ================================================================== the hub pose: rods resting on the shoulders
# (the approved image's carry, now in the fists): fists in front of the chest, balls up behind the shoulders.
CARRY_R = dict(rua=(-0.35, -0.35, -0.87), rla=(0.25, -0.45, 0.86), blade=(-0.25, 0.55, 0.80))
CARRY = dict(dip=-0.08, bend=0.8, stance=0.15, wmax=60, **CARRY_R)
CARRY = mirror_dict(CARRY)
IDLE = [
    (0.00, P(**CARRY)),
    (1.00, P(**dict(CARRY, dip=-0.11, lean=3, head=4, chest=-3))),   # the breath in: shoulders settle under the load
    (2.00, P(**CARRY)),
]


# ------------------------------------------------------------------ walk (loop 1.0 s): heavy steps, rods kept on the
# shoulders, the body rolls over each planted foot.
def walk_pose(s, up):
    return P(**dict(CARRY, stance=0.75 * s, bend=0.7 + 0.25 * abs(s), dip=-0.06 - 0.05 * up, tilt=3 * s,
                    hip=5 * s, chest=-7 * s, head=3 * s, hlean=3))


WALK = [(0.0, walk_pose(1, 0)), (0.25, walk_pose(0, 1)), (0.5, walk_pose(-1, 0)), (0.75, walk_pose(0, 1)),
        (1.0, walk_pose(1, 0))]


# ------------------------------------------------------------------ run (loop 0.6 s): leaning in, both rods trailing
# back flat at hip height, fists pumping a little.
def run_pose(s, up):
    r = dict(rua=(-0.30, 0.20 + 0.12 * s, -0.93), rla=(-0.10, -0.25 + 0.15 * s, -0.96), blade=(-0.15, 0.90, -0.10))
    return P(**dict(mirror_dict(dict(r, rua=(-0.30, 0.20 - 0.12 * s, -0.93), rla=(-0.10, -0.25 - 0.15 * s, -0.96)))
                    | r, stance=1.1 * s, bend=0.9 + 0.3 * abs(s), dip=-0.05 - 0.06 * up, hlean=10, lean=4,
                    hip=6 * s, chest=-9 * s, head=4 * s, wmax=60))


RUN = [(0.0, run_pose(1, 0)), (0.15, run_pose(0, 1)), (0.30, run_pose(-1, 0)), (0.45, run_pose(0, 1)),
       (0.60, run_pose(1, 0))]


# ================================================================== combo (ThreeAlternating):
# Windup {0.2, 0.2, 0.35}, Active 0.1, Recovery {0.2, 0.2, 0.35}
# Hit 1: the right rod swings flat round the right side and across the front (a roundhouse), the left rod stays on
# its shoulder. Hit 2: its mirror. Hit 3: both rods overhead, then smashed down together (the knockdown).
def _with_carry(d):
    """a right-arm pose with the left rod still on its shoulder"""
    base = dict(lua=CARRY['lua'], lla=CARRY['lla'], lmace=CARRY['lmace'], wmax=60)
    base.update(d)
    return P(**base)


HIT_R = [
    (0.00, P(**CARRY)),
    (0.12, _with_carry(dict(hip=-10, chest=-18, dip=-0.10, bend=0.9, stance=0.5, head=10,
                            rua=(-0.80, 0.25, 0.25), rla=(-0.05, 0.35, 0.94), blade=(-0.70, 0.60, 0.35)))),
    (0.20, _with_carry(dict(hip=-20, chest=-38, dip=-0.14, bend=1.0, stance=0.7, tilt=4, head=22,
                            rua=(-0.85, 0.30, 0.10), rla=(-0.10, 0.30, 0.95), blade=(-0.80, 0.55, 0.20))), 'lin'),
    (0.25, _with_carry(dict(hip=0, chest=0, dip=-0.18, bend=1.1, stance=0.2, lean=6, head=0,
                            rua=(-0.45, -0.85, 0.15), rla=(-0.05, -0.99, 0.05), blade=(-0.40, -0.91, 0.08))), 'lin'),
    (0.30, _with_carry(dict(hip=16, chest=34, dip=-0.18, bend=1.1, stance=-0.3, tilt=-3, lean=8, head=-12,
                            rua=(0.15, -0.97, 0.05), rla=(0.60, -0.80, 0.0), blade=(0.80, -0.58, 0.05)))),
    (0.36, _with_carry(dict(hip=20, chest=44, dip=-0.16, bend=1.0, stance=-0.35, tilt=-3, lean=8, head=-16,
                            rua=(0.45, -0.88, 0.0), rla=(0.85, -0.50, -0.05), blade=(0.97, -0.15, -0.05)))),
    (0.50, P(**CARRY)),
]
HIT_L = [(k[0], M(k[1])) + tuple(k[2:]) for k in HIT_R]

SMASH_UP = mirror_dict(dict(dip=-0.04, bend=0.6, lean=-14, hlean=-5, head=-10, wmax=60,
                            rua=(-0.25, 0.15, 0.95), rla=(-0.05, 0.35, 0.94), blade=(-0.15, 0.85, -0.10)))
SMASH_DOWN = mirror_dict(dict(dip=-0.48, bend=1.9, lean=26, hlean=14, head=-4, wmax=60,
                              rua=(-0.18, -0.85, -0.50), rla=(-0.05, -0.75, -0.66), blade=(-0.10, -0.55, -0.83)))
SMASH = [
    (0.00, P(**CARRY)),
    (0.18, P(**dict(SMASH_UP, lean=-6, dip=-0.02))),
    (0.30, P(**SMASH_UP)),
    (0.35, P(**dict(SMASH_UP, lean=-17)), 'lin'),          # the held beat at the top
    (0.45, P(**SMASH_DOWN)),
    (0.56, P(**dict(SMASH_DOWN, dip=-0.44, lean=23))),
    (0.80, P(**CARRY)),
]

# ================================================================== Earth Breaker (InPlace): charge 1.2 s (start +
# hold loop), then Windup 0.15, Active 0.1, Recovery 0.6. Both rods held high, balls back; slammed into the ground.
BRK_COIL = mirror_dict(dict(dip=-0.20, bend=1.2, lean=-12, hlean=-4, head=-10, wmax=60,
                            rua=(-0.30, 0.15, 0.94), rla=(-0.10, 0.10, 0.99), blade=(-0.20, 0.85, 0.48)))
BRK_SLAM = mirror_dict(dict(dip=-0.62, bend=2.2, lean=28, hlean=20, head=-6, wmax=60,
                            rua=(-0.15, -0.70, -0.70), rla=(-0.05, -0.45, -0.89), blade=(-0.12, -0.45, -0.88)))
BRK_START = [(0.00, P(**CARRY)), (0.20, P(**BRK_COIL))]
BRK_HOLD = [(0.00, P(**BRK_COIL)), (0.40, P(**dict(BRK_COIL, dip=-0.24, lean=-15))), (0.80, P(**BRK_COIL))]
BRK_RELEASE = [
    (0.00, P(**BRK_COIL)),
    (0.15, P(**dict(BRK_COIL, dip=-0.04, bend=0.5, lean=-18)), 'lin'),
    (0.25, P(**BRK_SLAM)),
    (0.45, P(**dict(BRK_SLAM, dip=-0.58))),
    (0.85, P(**CARRY)),
]

# ================================================================== Guard X (upper body; RaiseSeconds 0.15) + parry
# The rods crossed in an X in front of the body (crossing at the chest, balls up and out), fists low in front,
# the chain taut between the grip rings.
GUARD = mirror_dict(dict(lean=6, head=-4, wmax=60,
                         rua=(-0.25, -0.35, -0.90), rla=(0.0, -0.95, 0.30), blade=(0.55, -0.25, 0.80)))
GUARD_RAISE = [(0.00, P(**CARRY)), (0.15, P(**GUARD))]
GUARD_LOOP = [(0.00, P(**GUARD)), (0.60, P(**dict(GUARD, lean=8))), (1.20, P(**GUARD))]
# Parry (ParryWindowSeconds 0.3): from the guard the X SHOVES forward (both fists punch out, rods flare), held, back.
PARRY_OUT = mirror_dict(dict(lean=-2, head=-8, chest=0, wmax=60,
                             rua=(-0.20, -0.95, 0.10), rla=(0.0, -0.99, 0.10), blade=(-0.35, -0.55, 0.76)))
PARRY = [(0.00, P(**GUARD)), (0.05, P(**PARRY_OUT), 'lin'), (0.10, P(**dict(PARRY_OUT, lean=-4))),
         (0.22, P(**PARRY_OUT)), (0.40, P(**GUARD))]

# ================================================================== Chain Hook (Long, PullEnemy): Windup 0.3,
# Active 0.1, Recovery 0.3. The right rod is slung out on the chain (the chain itself is the code's line), a hard yank.
HOOK = [
    (0.00, P(**CARRY)),
    (0.30, _with_carry(dict(hip=-20, chest=-30, dip=-0.10, bend=0.8, stance=0.7, tilt=4, lean=-6, head=22,
                            rua=(-0.55, 0.65, 0.52), rla=(-0.20, 0.40, 0.89), blade=(-0.30, 0.85, -0.43))), 'lin'),
    (0.40, _with_carry(dict(hip=14, chest=24, dip=-0.14, bend=0.9, stance=-0.3, lean=8, head=-10,
                            rua=(-0.12, -0.96, 0.22), rla=(-0.08, -0.97, 0.20), blade=(-0.05, -0.90, 0.43)))),
    (0.55, _with_carry(dict(hip=-6, chest=-10, dip=-0.16, bend=1.1, stance=0.5, lean=-10, head=6,
                            rua=(-0.55, 0.55, -0.60), rla=(-0.05, -0.55, 0.84), blade=(-0.10, -0.75, 0.65)))),
    (0.70, P(**CARRY)),
]

# ================================================================== Throw: Windup 0.1, Active 0.4 (flight), Recovery
# 0.4. Both rods up (the lifted enemy above), heaved forward and down.
THROW_UP = mirror_dict(dict(dip=-0.08, bend=0.8, lean=-14, hlean=-4, head=-10, wmax=60,
                            rua=(-0.35, 0.15, 0.92), rla=(0.10, 0.25, 0.96), blade=(-0.10, 0.70, 0.70)))
THROW_OUT = mirror_dict(dict(dip=-0.24, bend=1.2, lean=16, hlean=8, head=-4, stance=-0.3, wmax=60,
                             rua=(-0.28, -0.90, 0.33), rla=(-0.10, -0.97, -0.20), blade=(-0.10, -0.85, 0.50)))
THROW = [
    (0.00, P(**CARRY)),
    (0.10, P(**THROW_UP), 'lin'),
    (0.25, P(**THROW_OUT)),
    (0.50, P(**dict(THROW_OUT, dip=-0.20, lean=12))),
    (0.90, P(**CARRY)),
]

# ================================================================== skills (ClassSkillConfig)
# Quake Stomp (Windup 0.35, Active 0.1, Recovery 0.35): right knee high, rods raised; the foot stomps and both rods
# drive down and out to the sides.
QUAKE_UP = mirror_dict(dict(dip=0.0, bend=0.5, lean=-8, head=-6, rknee=75, tilt=-4, wmax=60,
                            rua=(-0.70, -0.10, 0.70), rla=(-0.20, -0.30, 0.93), blade=(-0.50, 0.55, 0.67)))
QUAKE_DOWN = mirror_dict(dict(dip=-0.40, bend=1.7, lean=18, hlean=10, head=-4, stance=0.1, wmax=60,
                              rua=(-0.55, -0.25, -0.80), rla=(-0.35, -0.25, -0.90), blade=(-0.60, -0.30, -0.74)))
QUAKE = [
    (0.00, P(**CARRY)),
    (0.25, P(**dict(QUAKE_UP, rknee=60))),
    (0.35, P(**QUAKE_UP), 'lin'),
    (0.45, P(**QUAKE_DOWN)),
    (0.55, P(**dict(QUAKE_DOWN, dip=-0.36))),
    (0.80, P(**CARRY)),
]
# Iron Bulwark (Windup 0.15, Active 0.05, Recovery 0.2): a fast brace - wide stance, both rods snapped upright in
# front like a wall, chest out.
BULWARK_SET = mirror_dict(dict(dip=-0.22, bend=1.4, stance=0.0, lean=-6, head=-6, wmax=60,
                               rua=(-0.35, -0.75, -0.55), rla=(0.10, -0.99, 0.10), blade=(0.05, -0.15, 0.99)))
BULWARK = [
    (0.00, P(**CARRY)),
    (0.15, P(**dict(BULWARK_SET, dip=-0.16)), 'lin'),
    (0.20, P(**BULWARK_SET)),
    (0.30, P(**dict(BULWARK_SET, dip=-0.20))),
    (0.40, P(**CARRY)),
]


# Titan Slam, Orel 3.12: "a spinning jump where he keeps using one rod in one hand each time" (Windup 0.55, Active 0.1,
# Recovery 0.45). The windup is the leap (the code moves the root): legs tucked, two full turns in the air, the right
# rod and the left rod lashing out one-handed in turn (a "Swing" marker on each); the landing blow is the right rod,
# one-handed, driven down at the strike; then a crouch and back.
def _lash(side, spin, out):
    """one-handed lash: the striking rod flung out flat, the other rod pulled in on its shoulder"""
    r = dict(rua=(-0.95, -0.25, 0.10), rla=(-0.90, -0.40, 0.10), blade=(-0.75, -0.65, 0.05)) if out else \
        dict(rua=CARRY['rua'], rla=CARRY['rla'], blade=CARRY['blade'])
    tuck = dict(rknee=55, lknee=55, bend=0.3, dip=0.0, hlean=4, lean=4, wmax=60, spin=spin)
    d = dict(tuck, **r)
    d.update(lua=CARRY['lua'], lla=CARRY['lla'], lmace=CARRY['lmace'])
    return P(**(d if side == 'R' else M(P(**d)) | dict(spin=spin)))


TITAN_SWINGS = (0.17, 0.27, 0.37, 0.47)                       # the four lashes, R L R L (marker times)
TITAN = [
    (0.00, P(**CARRY)),
    (0.08, P(**dict(CARRY, dip=-0.30, bend=1.6, lean=10, hip=-25, chest=-30))),   # crouch and wind the spin up
    (0.12, _lash('R', 40, False), 'lin'),
    (0.17, _lash('R', 140, True), 'lin'),
    (0.22, _lash('R', 230, False), 'lin'),
    (0.27, _lash('L', 320, True), 'lin'),
    (0.32, _lash('L', 410, False), 'lin'),
    (0.37, _lash('R', 500, True), 'lin'),
    (0.42, _lash('R', 590, False), 'lin'),
    (0.47, _lash('L', 680, True), 'lin'),
    (0.55, P(**dict(SMASH_UP, spin=720, rknee=30, lknee=30, lua=CARRY['lua'], lla=CARRY['lla'],
                    lmace=CARRY['lmace'])), 'lin'),          # the right rod high for the landing blow
    (0.65, P(**dict(SMASH_DOWN, spin=720, lua=(0.55, -0.25, -0.80), lla=(0.40, -0.20, -0.89),
                    lmace=(0.60, 0.10, -0.79)))),
    (0.78, P(**dict(SMASH_DOWN, spin=720, dip=-0.44, lean=22, lua=(0.55, -0.25, -0.80), lla=(0.40, -0.20, -0.89),
                    lmace=(0.60, 0.10, -0.79)))),
    (1.10, P(**dict(CARRY, spin=720))),
]

UPPER = ('UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand')

# name: keys; phases = (WindupEnd, ActiveEnd, total) for attacks (None = a state clip); loop / bones / priority optional.
CLIPS = {
    'Idle': dict(keys=IDLE, phases=None, loop=True, priority='Idle'),
    'Walk': dict(keys=WALK, phases=None, loop=True, priority='Movement'),
    'Run': dict(keys=RUN, phases=None, loop=True, priority='Movement'),
    'Combo1': dict(keys=HIT_R, phases=(0.20, 0.30, 0.50)),
    'Combo2': dict(keys=HIT_L, phases=(0.20, 0.30, 0.50)),
    'Combo3': dict(keys=SMASH, phases=(0.35, 0.45, 0.80)),
    'EarthBreaker_ChargeStart': dict(keys=BRK_START, phases=None),
    'EarthBreaker_ChargeHold': dict(keys=BRK_HOLD, phases=None, loop=True),
    'EarthBreaker_Release': dict(keys=BRK_RELEASE, phases=(0.15, 0.25, 0.85)),
    'Guard_Raise': dict(keys=GUARD_RAISE, phases=None, bones=UPPER),
    'Guard_Loop': dict(keys=GUARD_LOOP, phases=None, loop=True, bones=UPPER),
    'Parry': dict(keys=PARRY, phases=(0.05, 0.10, 0.40), bones=UPPER),
    'Hook': dict(keys=HOOK, phases=(0.30, 0.40, 0.70)),
    'Throw': dict(keys=THROW, phases=(0.10, 0.50, 0.90)),
    'Skill_QuakeStomp': dict(keys=QUAKE, phases=(0.35, 0.45, 0.80)),
    'Skill_IronBulwark': dict(keys=BULWARK, phases=(0.15, 0.20, 0.40)),
    'Skill_TitanSlam': dict(keys=TITAN, phases=(0.55, 0.65, 1.10), swings=TITAN_SWINGS),
}

"""MossbackBrute boss clips for Nir's pilot (ARI, 4.12.2026): BossCataclysmTell + BossHeavyWalk.

Rig = rig_dump.json (offline dump of ServerStorage.Models.Creatures.MossbackBrute from main models/Creatures.rbxm,
see dump_rig.py): one skinned MeshPart "char1", 24 Meshy bones (Hips -> Spine02 -> Spine01 -> Spine -> neck -> Head
(+headfront, not keyed), shoulders / arms / forearms / hands, up-legs / legs / feet / toes). Faces -Z, its right = +X,
its left = -X. The rest pose has the arms ~60 deg below level. The same rig is shared by 8 enemies and 3 world bosses.

Method = the Gnarlhorn one (art/creatures/gnarlhorn/gnarlhorn_clips.py), extended:
  * a pose entry is (x, y, z) degrees about the BODY axes (X = its right, Y = up, Z = back), FK-relative
    (the bone turns with its parents, then by this);
  * ('abs', (x, y, z)) = the bone's total turn from its rest, whatever its parents do (flat feet, a steady head);
  * ('aim', (dx, dy, dz)) = turn the bone so it points along that world direction (arms, forearms).
  Each becomes Bone.Transform = Rrest^-1 * R * Rrest. Bones only, no root motion: the root part never moves; the
  Hips bone only moves straight up / down, solved every frame so the lowest foot stays on the rest ground
  (crouches and steps keep the planted foot on the floor). Additive layers add the tremble and the impact shake.
Sign guide: +X swings a down-pointing limb FORWARD, tips the spine BACK and a forward-pointing foot's toe UP;
+Y yaws to its LEFT; +Z rolls the top to its LEFT; a left arm / leg goes out sideways with -Z, a right one with +Z.
Root pose = "char1" (the model's root part, as BossAnimator expects of uploaded clips).
Usage: python art/creatures/mossback/brute_boss_clips.py   (tools-lab venv: numpy + cv2 for the strips)"""
import json
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
DUMP = json.load(open(os.path.join(HERE, 'rig_dump.json'), encoding='utf-8'))
ROOT = [it for it in DUMP['items'] if it['c'] == 'MeshPart'][0]
BONES = [it for it in DUMP['items'] if it['c'] == 'Bone' and it['n'] != 'headfront']
PARENT = {b['n']: (b['p'] if b['pc'] == 'Bone' else None) for b in BONES}
LOCAL = {b['n']: b['cf'] for b in BONES}
WORLD = {b['n']: b['w'] for b in BONES}
ORDER = [b['n'] for b in BONES]                       # parents first
CHILD = {}
for b in ORDER:
    if PARENT[b] and PARENT[b] not in CHILD:
        CHILD[PARENT[b]] = b
FEET = ('LeftFoot', 'LeftToeBase', 'RightFoot', 'RightToeBase')


def mat(c):
    M = np.eye(4); M[:3, 3] = c[:3]; M[:3, :3] = np.array(c[3:]).reshape(3, 3); return M


RW = {b: mat(WORLD[b])[:3, :3] for b in ORDER}
GROUND = min(mat(WORLD[b])[1, 3] for b in FEET)


def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a); x, y, z = axis
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def body_rot(spec):
    x, y, z = spec
    return rot((1, 0, 0), x) @ rot((0, 1, 0), y) @ rot((0, 0, 1), z)


def min_rot(a, b):
    a = np.asarray(a, float) / np.linalg.norm(a); b = np.asarray(b, float) / np.linalg.norm(b)
    v = np.cross(a, b); c = float(np.dot(a, b))
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3)
    ax = v / np.linalg.norm(v)
    return rot(ax, math.degrees(math.atan2(np.linalg.norm(v), c)))


def rest_dir(b):
    return mat(WORLD[CHILD[b]])[:3, 3] - mat(WORLD[b])[:3, 3]


def resolve(pose):
    """pose -> bone -> FK-relative body rotation R_b (so the bone's total turn = product of its chain's R)"""
    R, tot = {}, {}
    for b in ORDER:
        par = tot[PARENT[b]] if PARENT[b] else np.eye(3)
        e = pose.get(b, (0, 0, 0))
        if isinstance(e[0], str):
            kind, v = e
            want = body_rot(v) if kind == 'abs' else min_rot(rest_dir(b), v)
            R[b] = par.T @ want
        else:
            R[b] = body_rot(e)
        tot[b] = par @ R[b]
    return R


def mirror(pose):
    out = {}
    for k, e in pose.items():
        n = k.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')
        if isinstance(e[0], str):
            kind, v = e
            out[n] = (kind, (-v[0], v[1], v[2]) if kind == 'aim' else (v[0], -v[1], -v[2]))
        else:
            out[n] = (e[0], -e[1], -e[2])
    return out


def P(base, **kw):
    p = dict(base); p.update(kw); return p


FLAT = ('abs', (0, 0, 0))
# ------------------------------------------------------------------ BossCataclysmTell (2.3 s, not looped)
STAND = {'Spine02': (-4, 0, 0), 'Spine': (-4, 0, 0), 'Head': ('abs', (0, 0, 0)),
         'LeftArm': ('aim', (-0.35, -0.92, -0.18)), 'RightArm': ('aim', (0.35, -0.92, -0.18)),
         'LeftForeArm': ('aim', (-0.2, -0.9, -0.38)), 'RightForeArm': ('aim', (0.2, -0.9, -0.38)),
         'LeftUpLeg': (0, 0, -4), 'RightUpLeg': (0, 0, 4), 'LeftFoot': FLAT, 'RightFoot': FLAT}


def legs(thigh, shin, spread, side_feet=FLAT):
    return {'LeftUpLeg': (thigh, 0, -spread), 'RightUpLeg': (thigh, 0, spread),
            'LeftLeg': (shin, 0, 0), 'RightLeg': (shin, 0, 0), 'LeftFoot': side_feet, 'RightFoot': side_feet}


def arms(arm, fore):
    """left-side world directions; the right side mirrors them"""
    return {'LeftArm': ('aim', arm), 'RightArm': ('aim', (-arm[0], arm[1], arm[2])),
            'LeftForeArm': ('aim', fore), 'RightForeArm': ('aim', (-fore[0], fore[1], fore[2]))}


CROUCH = P(STAND, Spine02=(-16, 0, 0), Spine01=(-12, 0, 0), Spine=(-10, 0, 0), Head=('abs', (6, 0, 0)),
           **legs(52, -88, 16), **arms((-0.3, -0.86, -0.42), (-0.08, -0.8, -0.6)))
SWING = P(STAND, Spine02=(-2, 0, 0), Spine01=(2, 0, 0), Spine=(4, 0, 0), Head=('abs', (18, 0, 0)),
          **legs(26, -44, 15), **arms((-0.32, 0.25, -0.91), (-0.12, 0.55, -0.83)))
HIGH = P(STAND, Spine02=(6, 0, 0), Spine01=(8, 0, 0), Spine=(10, 0, 0), neck=(6, 0, 0), Head=('abs', (34, 0, 0)),
         **legs(8, -14, 14), **arms((0.22, 0.95, 0.2), (0.55, 0.82, 0.12)))
TENSE = P(HIGH, Spine02=(8, 0, 0), Spine01=(10, 0, 0), Spine=(13, 0, 0), Head=('abs', (38, 0, 0)),
          **arms((0.2, 0.92, 0.33), (0.55, 0.8, 0.24)))
SLAM = P(STAND, Spine02=(-26, 0, 0), Spine01=(-22, 0, 0), Spine=(-18, 0, 0), Head=('abs', (-4, 0, 0)),
         **legs(56, -92, 17), **arms((0.05, -0.87, -0.49), (0.12, -0.99, -0.05)))
RISING = P(STAND, Spine02=(-20, 0, 0), Spine01=(-16, 0, 0), Spine=(-12, 0, 0), Head=('abs', (4, 0, 0)),
           **legs(44, -72, 16), **arms((0.0, -0.82, -0.57), (0.08, -0.97, -0.22)))
# (time, pose, easing INTO this key)
CATACLYSM = [(0.0, STAND, 's'), (0.4, CROUCH, 's'), (0.95, SWING, 'in'), (1.5, HIGH, 'out'), (1.78, TENSE, 's'),
             (1.9, SLAM, 'in'), (2.3, RISING, 's')]


def cataclysm_layer(t):
    """tremble while it rises and holds (0.9-1.78, growing), then the impact shake after the slam (1.9-2.3)"""
    out = {}
    if 0.9 <= t <= 1.8:
        k = min(1.0, (t - 0.9) / 0.6) * 1.6 * math.sin(2 * math.pi * 13 * t)
        for b, s in (('Spine', 1), ('Head', -1), ('LeftArm', 1), ('RightArm', -1), ('LeftForeArm', -1), ('RightForeArm', 1)):
            out[b] = (k * s, 0, 0.6 * k * s)
    if t >= 1.9:
        d = t - 1.9; k = 6.0 * math.exp(-d / 0.11) * math.sin(2 * math.pi * 8 * d + math.pi / 2)
        for b, s in (('Spine02', 0.6), ('Spine', -0.8), ('Head', 1.0), ('LeftArm', 0.7), ('RightArm', 0.7),
                     ('LeftUpLeg', 0.5), ('RightUpLeg', 0.5)):
            out[b] = (k * s, 0, 0)
    return out


# ------------------------------------------------------------------ BossHeavyWalk (1.6 s loop, 2 steps)
# A walking hill: wide steps, bent knees, the upper body hunched forward, head low and steady, arms loose and low.
# Not human: the arms move WITH their own side's shoulder (forward with the leading leg), they don't counter-swing.
HUNCH = {'Spine02': (-14, 0, 0), 'Spine01': (-12, 0, 0), 'Spine': (-10, 0, 0), 'Head': ('abs', (-6, 0, 0))}
CONTACT_L = P(HUNCH, Hips=(0, -7, 0), Spine01=(-12, 9, 5),
              LeftUpLeg=(32, 0, -10), LeftLeg=(-16, 0, 0), LeftFoot=('abs', (6, 0, 0)),
              RightUpLeg=(-18, 0, 10), RightLeg=(-8, 0, 0), RightFoot=('abs', (-16, 0, 0)),
              LeftShoulder=(0, -9, 9), RightShoulder=(0, -6, 5),
              **{**arms((-0.28, -0.82, -0.5), (-0.1, -0.78, -0.62)),
                 'RightArm': ('aim', (0.34, -0.93, -0.08)), 'RightForeArm': ('aim', (0.16, -0.93, -0.33))})
DOWN_L = P(CONTACT_L, Spine02=(-16, 0, 0), Spine=(-12, 0, 0), LeftUpLeg=(36, 0, -10), LeftLeg=(-30, 0, 0),
           LeftFoot=FLAT, RightLeg=(-14, 0, 0), Head=('abs', (-8, 0, 0)))
PASS_R = P(HUNCH, Hips=(0, -2, 0), Spine01=(-12, 2, -2),
           LeftUpLeg=(4, 0, -10), LeftLeg=(-12, 0, 0), LeftFoot=FLAT,
           RightUpLeg=(46, 0, 12), RightLeg=(-74, 0, 0), RightFoot=('abs', (-8, 0, 0)),
           LeftShoulder=(0, -3, 3), RightShoulder=(0, 2, 0),
           **arms((-0.32, -0.9, -0.3), (-0.14, -0.86, -0.48)))
REACH_R = P(HUNCH, Hips=(0, 4, 0), Spine01=(-12, -6, -3),
            LeftUpLeg=(-14, 0, -10), LeftLeg=(-6, 0, 0), LeftFoot=('abs', (-10, 0, 0)),
            RightUpLeg=(40, 0, 10), RightLeg=(-26, 0, 0), RightFoot=('abs', (8, 0, 0)),
            LeftShoulder=(0, 3, -1), RightShoulder=(0, 6, -6),
            **{**arms((-0.33, -0.92, -0.2), (-0.15, -0.9, -0.4)),
               'RightArm': ('aim', (0.3, -0.84, -0.45)), 'RightForeArm': ('aim', (0.12, -0.8, -0.58))})
# half cycle: contact (hard landing), compress + short pause, the other leg passes with a high knee, reaches, drops
HALF = [(0.0, CONTACT_L, 's'), (0.12, DOWN_L, 'out'), (0.22, DOWN_L, 's'), (0.48, PASS_R, 's'), (0.66, REACH_R, 's')]
WALK = HALF + [(t + 0.8, mirror(p), 'in' if t == 0 else e) for t, p, e in HALF] + [(1.6, CONTACT_L, 'in')]


# ------------------------------------------------------------------ BossHeavyWalkLong (Nir 4.12: Hoarfang, Cindervault)
# Same 1.6 s loop and beats, steps ~30% longer: every leg swing (thigh / shin / foot pitch) scaled by 1.3.
def stride(pose, k):
    q = dict(pose)
    for b in ('LeftUpLeg', 'RightUpLeg', 'LeftLeg', 'RightLeg'):
        if b in q and not isinstance(q[b][0], str):
            q[b] = (q[b][0] * k, q[b][1], q[b][2])
    for b in ('LeftFoot', 'RightFoot'):
        if b in q and q[b][0] == 'abs':
            v = q[b][1]; q[b] = ('abs', (v[0] * k, v[1], v[2]))
    for b in ('Hips',):
        if b in q:
            q[b] = (q[b][0], q[b][1] * 1.15, q[b][2])
    return q


HALF_LONG = [(t, stride(p, 1.3), e) for t, p, e in HALF]
WALK_LONG = (HALF_LONG + [(t + 0.8, mirror(p), 'in' if t == 0 else e) for t, p, e in HALF_LONG]
             + [(1.6, HALF_LONG[0][1], 'in')])

# ------------------------------------------------------------------ fighting stance (end of the roar) and idle
FIGHT = P(STAND, Spine02=(-14, 0, 0), Spine01=(-12, 0, 0), Spine=(-10, 0, 0), Head=('abs', (4, 0, 0)),
          LeftShoulder=(0, -4, 4), RightShoulder=(0, 4, -4),
          **legs(30, -52, 15), **arms((-0.3, -0.78, -0.55), (-0.02, -0.55, -0.83)))
IDLE = P(STAND, Spine02=(-16, 0, 0), Spine01=(-12, 0, 0), Spine=(-10, 0, 0), Head=('abs', (2, 0, 0)),
         LeftShoulder=(0, -6, 8), RightShoulder=(0, 6, -8),
         **legs(26, -46, 12), **arms((-0.12, -0.9, -0.42), (0.1, -0.93, -0.35)))
IDLE_LOOK = P(IDLE, Head=('abs', (0, 38, 0)), Spine=(-10, 8, 0))

# ------------------------------------------------------------------ BossRoar (2.4 s)
REAR = P(STAND, Spine02=(8, 0, 0), Spine01=(10, 0, 0), Spine=(12, 0, 0), neck=(8, 0, 0), Head=('abs', (34, 0, 0)),
         LeftShoulder=(0, 6, -6), RightShoulder=(0, -6, 6),
         **legs(30, -50, 15), **arms((-0.86, -0.45, -0.24), (-0.72, -0.55, -0.42)))
ROAR = P(STAND, Spine02=(-22, 0, 0), Spine01=(2, 0, 0), Spine=(10, 0, 0), neck=(-16, 0, 0), Head=('abs', (18, 0, 0)),
         LeftShoulder=(0, 8, -10), RightShoulder=(0, -8, 10),
         **legs(24, -38, 16), **arms((-0.42, -0.91, -0.02), (-0.3, -0.92, 0.22)))
ROAR_PEAK = P(ROAR, Spine02=(-26, 0, 0), Spine=(13, 0, 0), neck=(-20, 0, 0), Head=('abs', (22, 0, 0)),
              **arms((-0.46, -0.89, 0.02), (-0.32, -0.9, 0.28)))
ROAR_KEYS = [(0.0, FIGHT, 's'), (0.5, REAR, 's'), (0.78, ROAR, 'out'), (1.35, ROAR_PEAK, 's'), (1.9, ROAR, 's'),
             (2.4, FIGHT, 's')]


def roar_layer(t):
    """the whole body shakes while it roars (0.7-1.9), strongest in the middle"""
    if not 0.7 <= t <= 1.95:
        return {}
    env = math.sin(math.pi * min(1.0, (t - 0.7) / 1.25)); k = 1.8 * env * math.sin(2 * math.pi * 14 * t)
    return {'Spine02': (0.5 * k, 0, 0.6 * k), 'Spine': (-0.6 * k, 0, -0.5 * k), 'Head': (k, 0.8 * k, 0),
            'LeftArm': (0, 0, 0.8 * k), 'RightArm': (0, 0, 0.8 * k)}


# ------------------------------------------------------------------ MonsterIdle (3.0 s loop)
IDLE_KEYS = [(0.0, IDLE, 's'), (1.55, IDLE, 's'), (1.85, IDLE_LOOK, 'out'), (2.2, IDLE_LOOK, 's'), (2.65, IDLE, 's'),
             (3.0, IDLE, 's')]


def idle_layer(t):
    """two slow heavy breaths: chest lifts, shoulders rise, the head stays almost still"""
    b = (1 - math.cos(2 * math.pi * t / 1.5)) / 2
    return {'Spine01': (3 * b, 0, 0), 'Spine': (3.5 * b, 0, 0), 'LeftShoulder': (0, 0, -5 * b),
            'RightShoulder': (0, 0, 5 * b), 'neck': (-4 * b, 0, 0), 'LeftArm': (-1.5 * b, 0, 0), 'RightArm': (-1.5 * b, 0, 0)}


# ------------------------------------------------------------------ BossDeath (2.6 s, holds the last pose)
# The exception to the bob-only rule: the Hips bone turns and moves. The body is kept on the floor by a ground lock
# over every joint (with a rough body radius per bone), and pinned horizontally: first by the feet (stagger, knees
# buckle), then from the moment the knees land by the knees (it tips forward over them onto the chest).
STAGGER = P(STAND, Hips=(6, 0, 0), Spine02=(12, 0, 0), Spine01=(10, 0, 0), Spine=(10, 0, 0), neck=(8, 0, 0),
            Head=('abs', (40, -10, 0)), **legs(18, -30, 14),
            **arms((-0.9, 0.25, 0.35), (-0.85, 0.45, 0.25)))
BUCKLE = P(STAND, Hips=(-6, 0, 0), Spine02=(-10, 0, 0), Spine01=(-8, 0, 0), Spine=(-6, 0, 0), Head=('abs', (-10, 0, 0)),
           **legs(48, -95, 14), **arms((-0.5, -0.82, 0.2), (-0.35, -0.9, 0.1)))
KNEEL = P(STAND, Hips=(-8, 0, 0), Spine02=(-12, 0, 0), Spine01=(-10, 0, 0), Spine=(-8, 0, 0), neck=(-10, 0, 0),
          Head=('abs', (-45, 0, 0)),
          LeftUpLeg=('aim', (-0.12, -0.99, -0.08)), RightUpLeg=('aim', (0.12, -0.99, -0.08)),
          LeftLeg=('aim', (-0.05, -0.12, 0.99)), RightLeg=('aim', (0.05, -0.12, 0.99)),
          LeftFoot=('aim', (0, -0.25, 0.97)), RightFoot=('aim', (0, -0.25, 0.97)),
          **arms((-0.22, -0.97, -0.05), (-0.05, -0.98, -0.18)))
TIP = P(KNEEL, Hips=(-40, 0, 0), Spine02=(-14, 0, 0), Head=('abs', (-70, 10, 0)),
        LeftUpLeg=('aim', (-0.12, -0.8, 0.58)), RightUpLeg=('aim', (0.12, -0.8, 0.58)),
        **{**arms((-0.25, -0.6, -0.76), (-0.1, -0.7, -0.7)),
           'RightArm': ('aim', (0.3, -0.25, -0.92)), 'RightForeArm': ('aim', (0.15, -0.2, -0.97))})
PRONE = P(STAND, Hips=(-84, 0, 0), Spine02=(-3, 0, 0), Spine01=(-2, 0, 0), Spine=(0, 0, 0), neck=(4, 0, 0),
          Head=('abs', (-84, 42, 0)),
          LeftUpLeg=('aim', (-0.14, -0.2, 0.97)), RightUpLeg=('aim', (0.18, -0.2, 0.96)),
          LeftLeg=('aim', (-0.08, -0.12, 0.99)), RightLeg=('aim', (0.1, -0.3, 0.95)),
          LeftFoot=('aim', (0, -0.75, 0.66)), RightFoot=('aim', (0, -0.75, 0.66)),
          LeftArm=('aim', (-0.55, -0.25, 0.8)), LeftForeArm=('aim', (-0.1, -0.2, 0.97)),
          RightArm=('aim', (0.28, -0.12, -0.95)), RightForeArm=('aim', (0.12, -0.1, -0.99)))
DEATH_KEYS = [(0.0, FIGHT, 's'), (0.25, STAGGER, 'out'), (0.5, BUCKLE, 's'), (0.95, KNEEL, 'in'), (1.3, KNEEL, 's'),
              (1.75, TIP, 'in'), (2.05, PRONE, 'in'), (2.6, PRONE, 's')]
RADIUS = {'Hips': 0.3, 'Spine02': 0.32, 'Spine01': 0.34, 'Spine': 0.34, 'neck': 0.26, 'Head': 0.22,
          'LeftShoulder': 0.2, 'RightShoulder': 0.2, 'LeftArm': 0.14, 'RightArm': 0.14, 'LeftForeArm': 0.12,
          'RightForeArm': 0.12, 'LeftHand': 0.1, 'RightHand': 0.1, 'LeftUpLeg': 0.16, 'RightUpLeg': 0.16,
          'LeftLeg': 0.12, 'RightLeg': 0.12, 'LeftFoot': 0, 'RightFoot': 0, 'LeftToeBase': 0,
          'RightToeBase': 0}


def death_layer(t):
    """the knees and the chest land with a jolt; a last twitch of the reaching arm and a leg at 2.3, then still"""
    out = {}
    for t0, amp in ((0.95, 4.0), (2.05, 5.0)):
        if t >= t0:
            d = t - t0; k = amp * math.exp(-d / 0.08) * math.sin(2 * math.pi * 9 * d + math.pi / 2)
            out['Spine01'] = (k, 0, 0); out['Head'] = (0.8 * k, 0, 0)
    if 2.22 <= t <= 2.45:
        k = 9 * math.sin(math.pi * (t - 2.22) / 0.23) * math.sin(2 * math.pi * 11 * (t - 2.22))
        out['RightForeArm'] = (0, k * 0.6, 0); out['RightHand'] = (k, 0, 0); out['LeftLeg'] = (-0.5 * k, 0, 0)
    return out


DEATH_KNEE_T = 0.95

CLIPS = {
    'BossCataclysmTell': dict(keys=CATACLYSM, loop=False, layer=cataclysm_layer, hit=1.9,
                              times=sorted(set([i / 30 for i in range(0, 70)] + [1.7 + i / 60 for i in range(25)]
                                               + [2.1 + i / 30 for i in range(7)]))),
    'BossHeavyWalk': dict(keys=WALK, loop=True, layer=None, hit=None, times=[i / 30 for i in range(49)]),
    'BossHeavyWalkLong': dict(keys=WALK_LONG, loop=True, layer=None, hit=None, times=[i / 30 for i in range(49)]),
    'BossRoar': dict(keys=ROAR_KEYS, loop=False, layer=roar_layer, hit=None, marks=[(0.78, 'Roar')],
                     times=[i / 30 for i in range(73)]),
    'MonsterIdle': dict(keys=IDLE_KEYS, loop=True, layer=idle_layer, hit=None, times=[i / 30 for i in range(91)]),
    'BossDeath': dict(keys=DEATH_KEYS, loop=False, layer=death_layer, hit=None, lock='death',
                      marks=[(0.95, 'Hit'), (2.05, 'Hit')], times=[i / 30 for i in range(79)]),
}
ONLY = os.environ.get('BRUTE_ONLY')


# ------------------------------------------------------------------ sampling
EASE = {'s': lambda f: f * f * (3 - 2 * f), 'in': lambda f: f * f, 'out': lambda f: 1 - (1 - f) * (1 - f)}


def quat(R):
    w = math.sqrt(max(0.0, 1 + R[0, 0] + R[1, 1] + R[2, 2])) / 2
    x = math.copysign(math.sqrt(max(0.0, 1 + R[0, 0] - R[1, 1] - R[2, 2])) / 2, R[2, 1] - R[1, 2])
    y = math.copysign(math.sqrt(max(0.0, 1 - R[0, 0] + R[1, 1] - R[2, 2])) / 2, R[0, 2] - R[2, 0])
    z = math.copysign(math.sqrt(max(0.0, 1 - R[0, 0] - R[1, 1] + R[2, 2])) / 2, R[1, 0] - R[0, 1])
    return np.array([w, x, y, z])


def qmat(q):
    w, x, y, z = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp(a, b, t):
    d = float(np.dot(a, b))
    if d < 0:
        b, d = -b, -d
    if d > 0.9995:
        q = a + (b - a) * t; return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


_RES = {}


def local_quats(pose):
    k = id(pose)
    if k not in _RES:
        R = resolve(pose)
        _RES[k] = {b: quat(RW[b].T @ R[b] @ RW[b]) for b in ORDER}
    return _RES[k]


def fk(T):
    W = {}
    for b in ORDER:
        par = PARENT[b]
        W[b] = (W[par] if par else mat(ROOT['cf'])) @ mat(LOCAL[b]) @ T[b]
    return W


def frame(clip, t):
    keys = clip['keys']
    for (t0, p0, _), (t1, p1, e1) in zip(keys, keys[1:]):
        if t0 <= t <= t1 + 1e-9:
            f = EASE[e1](min(1.0, (t - t0) / (t1 - t0))); break
    else:
        p0 = p1 = keys[-1][1]; f = 0.0
    q0, q1 = local_quats(p0), local_quats(p1)
    add = clip['layer'](t) if clip['layer'] else {}
    T = {}
    for b in ORDER:
        M = np.eye(4); M[:3, :3] = qmat(slerp(q0[b], q1[b], f))
        if b in add:
            M[:3, :3] = M[:3, :3] @ (RW[b].T @ body_rot(add[b]) @ RW[b])
        T[b] = M
    W = fk(T)
    if clip.get('lock') != 'death':
        low = min(W[b][1, 3] for b in FEET)               # Hips straight down / up: lowest foot on the ground
        T['Hips'][:3, 3] = RW['Hips'].T @ np.array([0, GROUND - low, 0])
        return T
    low = min(W[b][1, 3] - RADIUS.get(b, 0) for b in ORDER)
    if t < DEATH_KNEE_T - 1e-9:
        ref = (W['LeftFoot'][:3, 3] + W['RightFoot'][:3, 3]) / 2
        if 'feet0' not in clip:
            if t > 1e-9:
                frame(clip, 0.0)                           # pin the feet where the clip starts
            else:
                clip['feet0'] = ref.copy()
        target = clip['feet0']
    else:
        ref = (W['LeftLeg'][:3, 3] + W['RightLeg'][:3, 3]) / 2
        if 'knee0' not in clip:
            K = fk(frame(clip, DEATH_KNEE_T - 1e-6))    # where the knees are, already pinned, as they land
            clip['knee0'] = (K['LeftLeg'][:3, 3] + K['RightLeg'][:3, 3]) / 2
        target = clip['knee0']
    off = np.array([target[0] - ref[0], GROUND - low, target[2] - ref[2]])
    T['Hips'][:3, 3] = RW['Hips'].T @ off
    return T


# ------------------------------------------------------------------ export
def f6(v):
    return ('%.6f' % v).rstrip('0').rstrip('.') if abs(v) > 1e-9 else '0'


REF = [0]


def ref():
    REF[0] += 1; return 'RBX%08X' % REF[0]


def cfxml(M):
    keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    vals = [M[0, 3], M[1, 3], M[2, 3]] + [M[i, j] for i in range(3) for j in range(3)]
    return '<CoordinateFrame name="CFrame">' + ''.join('<%s>%s</%s>' % (k, f6(v), k) for k, v in zip(keys, vals)) + '</CoordinateFrame>'


def pose_xml(name, T, weight):
    kids = ''.join(pose_xml(c, T, 1) for c in ORDER if PARENT[c] == (None if name == ROOT['n'] else name))
    M = T.get(name, np.eye(4))
    return ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>%s</Item>'
            % (ref(), name, cfxml(M), weight, kids))


def marks(clip):
    return ([(clip['hit'], 'Hit')] if clip['hit'] is not None else []) + list(clip.get('marks', []))


def export(name, clip, out_dir):
    clip['times'] = sorted(set([round(x, 6) for x in clip['times']] + [m[0] for m in marks(clip)]))
    kf = []
    for t in clip['times']:
        T = frame(clip, t)
        mk = ''.join('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
                     '<string name="Value"></string></Properties></Item>' % (ref(), n) for mt, n in marks(clip) if abs(t - mt) < 1e-6)
        kf.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                  '<float name="Time">%s</float></Properties>%s%s</Item>' % (ref(), f6(t), pose_xml(ROOT['n'], T, 0), mk))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" '
           'referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">%s</bool>'
           '<token name="Priority">%d</token><float name="AuthoredHipHeight">0</float></Properties>%s</Item></roblox>'
           % (ref(), name, 'true' if clip['loop'] else 'false', 1 if clip['loop'] else 2, ''.join(kf)))
    open(os.path.join(out_dir, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)


def strips(name, clip, out_dir, samples):
    import cv2
    H, W = 300, 190; rows = []
    for view in ('front', 'side'):
        row = []
        for t in samples:
            Wd = fk(frame(clip, t))
            img = np.full((H, W, 3), 235, np.uint8)
            cx = W / 2; cz = mat(WORLD['Hips'])[2, 3]
            pt = lambda p: (int(cx + (-p[0] if view == 'front' else -(p[2] - cz)) * 78), int(H - 22 - (p[1] - GROUND) * 78))
            cv2.line(img, (0, H - 22), (W, H - 22), (150, 150, 150), 1)
            for b in ORDER:
                if PARENT[b]:
                    col = (60, 160, 60) if 'Toe' in b else ((200, 90, 40) if 'Left' in b else ((40, 60, 200) if 'Right' in b else (40, 40, 40)))
                    cv2.line(img, pt(Wd[PARENT[b]][:3, 3]), pt(Wd[b][:3, 3]), col, 3)
            for h in ('LeftHand', 'RightHand'):
                cv2.circle(img, pt(Wd[h][:3, 3]), 6, (40, 40, 40), -1)
            cv2.circle(img, pt(Wd['Head'][:3, 3] + np.array([0, 0.1, 0])), 13, (40, 40, 40), 2)
            cv2.putText(img, '%s %.2fs' % (view, t), (6, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 0, 0), 1)
            row.append(img)
        rows.append(np.hstack(row))
    cv2.imwrite(os.path.join(out_dir, 'strip_%s.jpg' % name), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 88])


def stats(name, clip):
    ts = clip['times']; prev = None; worst = (0, 0, '')
    hands = []
    for t in ts:
        T = frame(clip, t); Wd = fk(T)
        if t in (1.9,) or abs(t - (clip['hit'] or -1)) < 1e-6:
            hands = [round(Wd[h][1, 3] - GROUND, 3) for h in ('LeftHand', 'RightHand')]
        if prev is not None:
            for b in ORDER:
                q0, q1 = quat(prev[b][:3, :3]), quat(T[b][:3, :3])
                a = math.degrees(2 * math.acos(min(1.0, abs(float(np.dot(q0, q1))))))
                if a > worst[0]:
                    worst = (a, t, b)
        prev = T
    f0, fl = frame(clip, ts[0]), frame(clip, ts[-1])
    seam = max(math.degrees(2 * math.acos(min(1.0, abs(float(np.dot(quat(f0[b][:3, :3]), quat(fl[b][:3, :3]))))))) for b in ORDER)
    print('%s keys %d length %.2f loop %s | max step %.1f deg @%.3f %s | loop seam %.2f deg | hands above ground at Hit %s'
          % (name, len(ts), ts[-1], clip['loop'], worst[0], worst[1], worst[2], seam, hands))


if __name__ == '__main__':
    out = os.path.join(HERE, 'kfs'); ren = os.path.join(HERE, 'renders')
    os.makedirs(out, exist_ok=True); os.makedirs(ren, exist_ok=True)
    W0 = fk({b: np.eye(4) for b in ORDER})
    print('rest FK vs dump, max error %.1e' % max(np.abs(W0[b] - mat(WORLD[b])).max() for b in ORDER))
    SAMPLES = {'BossCataclysmTell': [0, 0.4, 0.95, 1.5, 1.78, 1.85, 1.9, 2.0, 2.3],
               'BossRoar': [0, 0.25, 0.5, 0.78, 1.1, 1.35, 1.9, 2.15, 2.4],
               'MonsterIdle': [0, 0.75, 1.5, 1.85, 2.2, 2.45, 2.65, 3.0],
               'BossDeath': [0, 0.25, 0.5, 0.75, 0.95, 1.3, 1.6, 1.85, 2.05, 2.6]}
    for name, clip in CLIPS.items():
        if ONLY and name not in ONLY.split(','):
            continue
        export(name, clip, out)
        stats(name, clip)
        strips(name, clip, ren, SAMPLES.get(name, [0, 0.12, 0.22, 0.48, 0.66, 0.8, 0.92, 1.28, 1.46]))

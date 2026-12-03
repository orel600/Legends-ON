# Tank attack and state clips (MAX 2.12.2026, plan C of docs/art/character-animation-gap.md): authored on the in-game
# tank rig (assets/char/tank/char_tank_rig.fbx, armature R15Rig, Blender front -Y, up +Z, character right -X).
# Reuses the warrior pipeline: exec anim_tools.py, warrior_clips.py (pose_from / params_at / build_action / P / ease)
# and export_kfs.py first, then this file (it replaces CLIPS and has no weapon: the maces stay crossed on the back,
# Orel's standing order, so the tank fights with fists and forearms).
# Format (MAX 2.12): ONE Full clip per attack + two split numbers per clip (WindupEnd, ActiveEnd, clip-local seconds),
# written to splits.json next to the clips. Phase times = TankKitConfig (read-only):
#   Combo ThreeAlternating Windup {0.2, 0.2, 0.35}, Active 0.1, Recovery {0.2, 0.2, 0.5}
#   EarthBreaker (InPlace) charge 1.2 s, Windup 0.15, Active 0.1, Recovery 0.6
#   Hook Windup 0.3, Active 0.1, Recovery 0.3;  Throw Windup 0.1, Active 0.4 (= flight Seconds), Recovery 0.4
#   Guard X RaiseSeconds 0.15 (upper body only, the walk plays under it)
import json
import os

from mathutils import Vector


def blade_dir():          # no held weapon: a fixed dummy so warrior_clips' blade term is inert
    return Vector((0, 0, 1))


def blade_to(direction, roll_bone='RightLowerArm', wrist='RightHand', wrist_max=35.0):
    return None


def M(p):
    """mirror a pose left <-> right (Blender x flips; yaw / roll / weight shift change sign; arms swap)"""
    q = dict(p)
    for k in ('hip', 'chest', 'head', 'spin', 'stance', 'tilt'):
        q[k] = -p[k]
    flip = lambda v: None if v is None else (-v[0], v[1], v[2])
    q['rua'], q['lua'] = flip(p['lua']), flip(p['rua'])
    q['rla'], q['lla'] = flip(p['lla']), flip(p['rla'])
    return q


# ------------------------------------------------------------------ combo hits 1-2: right hook, left hook
# Weight back and the chest coiled away on the windup, fist cocked by the ear, off hand up as a guard; the hook
# drives round flat at head height on the strike, the hips and chest uncoil, then settle back to the idle.
HOOK_R = [
    (0.00, P()),
    (0.20, P(hip=-16, chest=-26, dip=-0.12, bend=0.9, stance=0.6, tilt=4, head=18,
             rua=(-0.85, 0.35, 0.05), rla=(-0.15, -0.35, 0.92),
             lua=(0.40, -0.55, -0.55), lla=(-0.15, -0.45, 0.88)), 'lin'),
    (0.30, P(hip=14, chest=30, dip=-0.16, bend=1.0, stance=-0.3, tilt=-3, lean=8, head=-12,
             rua=(-0.20, -0.95, 0.12), rla=(0.45, -0.88, 0.10),
             lua=(0.45, -0.40, -0.60), lla=(0.05, -0.55, 0.83))),
    (0.38, P(hip=8, chest=16, dip=-0.10, bend=0.7, stance=-0.1, lean=4, head=-6,
             rua=(-0.45, -0.70, -0.30), rla=(-0.05, -0.80, 0.55),
             lua=(0.45, -0.20, -0.85), lla=(0.30, -0.30, -0.70))),
    (0.50, P()),
]
HOOK_L = [(k[0], M(k[1])) + tuple(k[2:]) for k in HOOK_R]

# ------------------------------------------------------------------ combo hit 3: two-fist hammer (knockdown)
# Windup 0.35: fists locked together high above the head, leaning back. Strike 0.1: smashes straight down into a
# deep crouch. Recovery 0.5: a short impact hold, then up.
HAMMER_UP = dict(dip=-0.05, bend=0.6, lean=-12, hlean=-4, head=-8,
                 rua=(-0.22, 0.10, 0.97), rla=(0.25, 0.25, 0.94), lua=(0.22, 0.10, 0.97), lla=(-0.25, 0.25, 0.94))
HAMMER_DOWN = dict(dip=-0.45, bend=1.8, lean=24, hlean=12, head=-4,
                   rua=(-0.18, -0.85, -0.50), rla=(0.20, -0.55, -0.81), lua=(0.18, -0.85, -0.50), lla=(-0.20, -0.55, -0.81))
HAMMER = [
    (0.00, P()),
    (0.18, P(**dict(HAMMER_UP, lean=-6, dip=-0.03, rua=(-0.40, -0.20, 0.89), lua=(0.40, -0.20, 0.89)))),
    (0.35, P(**HAMMER_UP), 'lin'),
    (0.45, P(**HAMMER_DOWN)),
    (0.62, P(**dict(HAMMER_DOWN, dip=-0.40, lean=20))),
    (0.95, P()),
]

# ------------------------------------------------------------------ Earth Breaker (charge, InPlace)
# Charging: crouch and raise both fists high, body leaning back (the hold breathes). Release: a short rise
# (windup 0.15), both fists slam the ground (strike 0.1), the slam holds, then rest.
BRK_COIL = dict(dip=-0.18, bend=1.1, lean=-14, hlean=-4, head=-10,
                rua=(-0.30, 0.20, 0.93), rla=(0.20, 0.30, 0.93), lua=(0.30, 0.20, 0.93), lla=(-0.20, 0.30, 0.93))
BRK_SLAM = dict(dip=-0.62, bend=2.2, lean=26, hlean=20, head=-6,
                rua=(-0.15, -0.60, -0.79), rla=(0.05, -0.30, -0.95), lua=(0.15, -0.60, -0.79), lla=(-0.05, -0.30, -0.95))
BRK_START = [(0.00, P()), (0.20, P(**BRK_COIL))]
BRK_HOLD = [
    (0.00, P(**BRK_COIL)),
    (0.40, P(**dict(BRK_COIL, dip=-0.22, lean=-16))),
    (0.80, P(**BRK_COIL)),
]
BRK_RELEASE = [
    (0.00, P(**BRK_COIL)),
    (0.15, P(**dict(BRK_COIL, dip=-0.04, bend=0.5, lean=-18, rua=(-0.25, 0.30, 0.92), lua=(0.25, 0.30, 0.92))), 'lin'),
    (0.25, P(**BRK_SLAM)),
    (0.45, P(**dict(BRK_SLAM, dip=-0.58))),
    (0.85, P()),
]

# ------------------------------------------------------------------ Chain Hook (Long, pulls the enemy in)
# Windup 0.3: the right arm winds back and up (a sling throw), weight on the back foot. Strike 0.1: the arm whips
# straight out at the target. Recovery 0.3: a hard yank, elbow back to the ribs, leaning back, then rest.
CHAIN = [
    (0.00, P()),
    (0.30, P(hip=-20, chest=-30, dip=-0.10, bend=0.8, stance=0.7, tilt=4, lean=-6, head=22,
             rua=(-0.55, 0.65, 0.52), rla=(-0.20, 0.10, 0.97),
             lua=(0.55, -0.60, -0.40), lla=(0.30, -0.85, -0.30)), 'lin'),
    (0.40, P(hip=14, chest=24, dip=-0.14, bend=0.9, stance=-0.3, lean=8, head=-10,
             rua=(-0.12, -0.96, 0.22), rla=(-0.08, -0.97, 0.20),
             lua=(0.60, 0.30, -0.70), lla=(0.40, 0.55, -0.70))),
    (0.55, P(hip=-6, chest=-10, dip=-0.16, bend=1.1, stance=0.5, lean=-10, head=6,
             rua=(-0.55, 0.55, -0.60), rla=(-0.05, -0.55, 0.84),
             lua=(0.50, -0.30, -0.80), lla=(0.20, -0.60, -0.70))),
    (0.70, P()),
]

# ------------------------------------------------------------------ Throw (the lifted enemy, over the head)
# Windup 0.1: both arms up overhead, leaning back (the enemy is held above). Active 0.4 (its flight): a heave
# forward and down that lands at 0.25 and follows through. Recovery 0.4: back to rest.
THROW_UP = dict(dip=-0.08, bend=0.8, lean=-14, hlean=-4, head=-10,
                rua=(-0.35, 0.15, 0.92), rla=(0.10, 0.25, 0.96), lua=(0.35, 0.15, 0.92), lla=(-0.10, 0.25, 0.96))
THROW_OUT = dict(dip=-0.24, bend=1.2, lean=16, hlean=8, head=-4, stance=-0.3,
                 rua=(-0.28, -0.90, 0.33), rla=(-0.10, -0.97, -0.20), lua=(0.28, -0.90, 0.33), lla=(0.10, -0.97, -0.20))
THROW = [
    (0.00, P()),
    (0.10, P(**THROW_UP), 'lin'),
    (0.25, P(**THROW_OUT)),
    (0.50, P(**dict(THROW_OUT, dip=-0.20, lean=12, rua=(-0.30, -0.80, -0.52), lua=(0.30, -0.80, -0.52)))),
    (0.90, P()),
]

# ------------------------------------------------------------------ Guard X (upper body only)
# Forearms crossed in front of the face, elbows forward, chin down. Raise 0.15 s, then a breathing loop.
GUARD = dict(lean=6, head=0,
             rua=(-0.35, -0.80, -0.48), rla=(0.60, -0.35, 0.72), lua=(0.35, -0.80, -0.48), lla=(-0.60, -0.40, 0.70))
GUARD_RAISE = [(0.00, P()), (0.15, P(**GUARD))]
GUARD_LOOP = [(0.00, P(**GUARD)), (0.60, P(**dict(GUARD, lean=8))), (1.20, P(**GUARD))]

UPPER = ('UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand')

# name: keys; split = (WindupEnd, ActiveEnd) for attacks (None = a state clip); loop / bones optional.
CLIPS = {
    'Combo1': dict(keys=HOOK_R, split=(0.20, 0.30)),
    'Combo2': dict(keys=HOOK_L, split=(0.20, 0.30)),
    'Combo3': dict(keys=HAMMER, split=(0.35, 0.45)),
    'EarthBreaker_ChargeStart': dict(keys=BRK_START, split=None),
    'EarthBreaker_ChargeHold': dict(keys=BRK_HOLD, split=None, loop=True),
    'EarthBreaker_Release': dict(keys=BRK_RELEASE, split=(0.15, 0.25)),
    'Hook': dict(keys=CHAIN, split=(0.30, 0.40)),
    'Throw': dict(keys=THROW, split=(0.10, 0.50)),
    'Guard_Raise': dict(keys=GUARD_RAISE, split=None, bones=UPPER),
    'Guard_Loop': dict(keys=GUARD_LOOP, split=None, loop=True, bones=UPPER),
}
for _s in CLIPS.values():   # build_action (warrior_clips) reads 'phases'; markers only, nothing depends on them
    _s['phases'] = None if _s['split'] is None else (_s['split'][0], _s['split'][1], _s['keys'][-1][0])


def export_tank(rest_path, out_dir):
    """one Full clip per action (markers StrikeStart / RecoverStart for authoring only) + splits.json"""
    rest = json.load(open(rest_path, encoding='utf-8')); os.makedirs(out_dir, exist_ok=True); splits = {}
    for name, spec in CLIPS.items():
        arm().animation_data.action = bpy.data.actions[name]
        keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
        n = round(clip_length(name) * FPS); nm = f'Tank_{name}'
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

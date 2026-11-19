# Warrior attack clips: key poses as PARAMETERS, interpolated per frame and keyed on every frame (60 fps).
# Why: interpolating bone rotations between sparse keys let the blade flip through the floor/sky (takes 2-4);
# here the sword's own direction is interpolated along a great circle, so its arc is exactly what is authored.
# Needs anim_tools.py exec'd first. Blender frame: front -Y, up +Z, character right -X; yaw +Z = chest to the LEFT.
# Timings (WarriorKitConfig, read-only): Combo Three Windup {0.15,0.15,0.25}, Active 0.1, Recovery {0.15,0.15,0.35}.
# Each hit is ONE action; export splits it into windup / strike / recover clips at the phase times.
import math
from mathutils import Vector

REST = {}   # filled by measure_rest(): rest directions of the posed bones + the blade


def measure_rest():
    reset_pose(); a = arm()
    for b in ('RightUpperArm', 'RightLowerArm', 'LeftUpperArm', 'LeftLowerArm'):
        pb = a.pose.bones[b]; REST[b] = (pb.tail - pb.head).normalized()
    REST['blade'] = blade_dir()
    return REST


def P(**kw):
    base = dict(hip=0.0, chest=0.0, lean=0.0, head=0.0, dip=0.0, bend=0.0, stance=0.0, tilt=0.0, lunge=0.0, spin=0.0,
                hlean=0.0,
                rua=None, rla=None, blade=None, wmax=50.0, lua=None, lla=None)
    base.update(kw)
    return base


def _dir(p, k, rest_key):
    v = p[k]
    return Vector(v).normalized() if v is not None else REST[rest_key].copy()


def slerp_dir(a, b, t):
    d = max(-1.0, min(1.0, a.dot(b))); ang = math.acos(d)
    if ang < 1e-4:
        return a.copy()
    if abs(ang - math.pi) < 1e-3:
        return (a.lerp(b, t)).normalized()
    s = math.sin(ang)
    return (a * (math.sin((1 - t) * ang) / s) + b * (math.sin(t * ang) / s)).normalized()


def lerp_params(p, q, t):
    out = {}
    for k in ('hip', 'chest', 'lean', 'head', 'dip', 'bend', 'stance', 'tilt', 'lunge', 'spin', 'hlean', 'wmax'):
        out[k] = p[k] + (q[k] - p[k]) * t
    for k, rk in (('rua', 'RightUpperArm'), ('rla', 'RightLowerArm'), ('lua', 'LeftUpperArm'), ('lla', 'LeftLowerArm'), ('blade', 'blade')):
        out[k] = slerp_dir(_dir(p, k, rk), _dir(q, k, rk), t)
    return out


def legs(bend=1.0, stance=0.0, lunge=0.0):
    """knees soft (bend); stance > 0 = right foot back / < 0 = left foot back (weight shift);
    lunge = long stride, left leg forward and bent, right leg back and straight (in place: the root never moves).
    +X rotation on an upper leg swings its foot BACK."""
    rot('LeftUpperLeg', (1, 0, 0), 10 * bend - 14 * stance - 48 * lunge)
    rot('RightUpperLeg', (1, 0, 0), 10 * bend + 16 * stance + 30 * lunge)
    rot('LeftLowerLeg', (1, 0, 0), -18 * bend + 6 * min(stance, 0) + 50 * lunge)
    rot('RightLowerLeg', (1, 0, 0), -18 * bend - 8 * max(stance, 0) - 8 * lunge)
    rot('LeftFoot', (1, 0, 0), 8 * bend - 10 * lunge); rot('RightFoot', (1, 0, 0), 8 * bend + 12 * stance + 20 * lunge)


def pose_from(p):
    reset_pose()
    if p['hip']: rot('LowerTorso', (0, 0, 1), p['hip'])
    if p['tilt']: rot('LowerTorso', (0, 1, 0), p['tilt'])            # weight shift: + = hips drop to the RIGHT side
    if p['hlean']: rot('LowerTorso', (1, 0, 0), p['hlean'])          # whole-body forward lean from the hips
    if p['dip']: dip(p['dip'])
    if p['bend'] or p['stance'] or p['lunge']: legs(p['bend'], p['stance'], p['lunge'])
    if p['chest']: rot('UpperTorso', (0, 0, 1), p['chest'])
    if p['lean']: rot('UpperTorso', (1, 0, 0), p['lean'])
    if p['head']: rot('Head', (0, 0, 1), p['head'])
    aim('RightUpperArm', _dir(p, 'rua', 'RightUpperArm')); aim('RightLowerArm', _dir(p, 'rla', 'RightLowerArm'))
    blade_to(_dir(p, 'blade', 'blade'), wrist_max=p['wmax'])
    aim('LeftUpperArm', _dir(p, 'lua', 'LeftUpperArm')); aim('LeftLowerArm', _dir(p, 'lla', 'LeftLowerArm'))
    if p['tilt']: rot('UpperTorso', (0, 1, 0), -0.6 * p['tilt']); rot('Head', (0, 1, 0), -0.4 * p['tilt'])
    if p['spin']: rot('LowerTorso', (0, 0, 1), p['spin'])          # whole body (everything is under LowerTorso)
    return snapshot()


def ease(t):
    return t * t * (3 - 2 * t)


# Keys: (seconds, params[, 'lin']) - 'lin' = the segment FROM this key is linear (strike momentum), else eased.
# Combo hits start and end at rest (the idle), so they chain in any order inside the combo window.

# ------------------------------------------------------------------ combo hit 1: forehand slash, right -> left
# Sword path: rises up the outside (lift), cocked over the right shoulder tip-back (windup), swings round the
# right side level (whip), flat across the front at chest height (contact), wraps round to the left
# (follow-through), comes down to a low guard (settle), rest. Body: weight back on the right foot and coiled
# right in the windup, drives through onto the left foot as the chest uncoils.
H1 = [
    (0.00, P()),
    (0.06, P(hip=-10, dip=-0.08, bend=0.6, stance=0.4, tilt=4, chest=-16, head=14,
             rua=(-0.80, 0.10, -0.25), rla=(-0.55, -0.10, 0.60), blade=(-0.15, 0.25, 0.95), lua=(0.35, -0.35, -0.85))),
    (0.15, P(hip=-24, dip=-0.16, bend=1.2, stance=0.9, tilt=7, chest=-42, lean=-4, head=44,
             rua=(-0.90, 0.30, 0.18), rla=(-0.25, 0.20, 0.95), blade=(-0.30, 0.92, -0.20),
             lua=(0.45, -0.55, -0.70), lla=(0.15, -0.95, -0.25)), 'lin'),
    (0.18, P(hip=-8, dip=-0.18, bend=1.3, stance=0.5, tilt=2, chest=-14, lean=3, head=14, wmax=55,
             rua=(-0.80, -0.50, 0.15), rla=(-0.55, -0.83, 0.10), blade=(-0.85, -0.50, 0.05),
             lua=(0.55, -0.35, -0.75), lla=(0.30, -0.70, -0.65)), 'lin'),
    (0.21, P(hip=8, dip=-0.20, bend=1.35, stance=0.0, tilt=-3, chest=12, lean=8, head=-10, wmax=55,
             rua=(-0.40, -0.88, 0.10), rla=(-0.10, -0.99, 0.05), blade=(0.45, -0.89, 0.0),
             lua=(0.60, -0.10, -0.80), lla=(0.45, 0.30, -0.85)), 'lin'),
    (0.25, P(hip=26, dip=-0.20, bend=1.35, stance=-0.5, tilt=-7, chest=46, lean=10, head=-46,
             rua=(0.40, -0.90, 0.02), rla=(0.85, -0.50, 0.0), blade=(0.70, 0.68, 0.10),
             lua=(0.55, 0.35, -0.75), lla=(0.40, 0.55, -0.70))),
    (0.32, P(hip=12, dip=-0.10, bend=0.8, stance=-0.2, tilt=-3, chest=16, head=-16,
             rua=(0.05, -0.55, -0.83), rla=(0.30, -0.85, -0.40), blade=(0.35, -0.75, -0.55), lua=(0.45, 0.10, -0.89))),
    (0.40, P()),
]

# ------------------------------------------------------------------ combo hit 2: backhand slash, left -> right
# Mirror idea of hit 1: the sword arm crosses the chest and cocks over the LEFT shoulder (tip back), the tip
# swings round the left side level, flat across the front, wraps out to the right-back. Weight on the left foot
# in the windup, drives onto the right.
H2 = [
    (0.00, P()),
    (0.06, P(hip=10, dip=-0.08, bend=0.6, stance=-0.4, tilt=-4, chest=16, head=-14,
             rua=(0.10, -0.75, -0.40), rla=(0.60, -0.45, 0.45), blade=(0.25, 0.10, 0.95), lua=(0.55, 0.10, -0.80))),
    (0.15, P(hip=24, dip=-0.16, bend=1.2, stance=-0.9, tilt=-7, chest=42, lean=-3, head=-44,
             rua=(0.55, -0.55, 0.45), rla=(0.70, 0.30, 0.65), blade=(0.30, 0.92, -0.20),
             lua=(0.70, 0.40, -0.60), lla=(0.30, 0.80, -0.50)), 'lin'),
    (0.18, P(hip=8, dip=-0.18, bend=1.3, stance=-0.5, tilt=-2, chest=14, lean=3, head=-14, wmax=55,
             rua=(0.30, -0.90, 0.20), rla=(0.65, -0.75, 0.12), blade=(0.85, -0.50, 0.05),
             lua=(0.60, 0.25, -0.75), lla=(0.40, 0.40, -0.80)), 'lin'),
    (0.21, P(hip=-8, dip=-0.20, bend=1.35, stance=0.0, tilt=3, chest=-12, lean=8, head=10, wmax=55,
             rua=(-0.35, -0.90, 0.12), rla=(-0.60, -0.78, 0.10), blade=(-0.45, -0.89, 0.05),
             lua=(0.55, -0.30, -0.78), lla=(0.25, -0.70, -0.65)), 'lin'),
    (0.25, P(hip=-26, dip=-0.20, bend=1.35, stance=0.5, tilt=7, chest=-46, lean=10, head=46,
             rua=(-0.88, -0.40, 0.22), rla=(-0.95, 0.05, 0.28), blade=(-0.60, 0.75, 0.22),
             lua=(0.50, -0.65, -0.55), lla=(0.10, -0.95, -0.25))),
    (0.32, P(hip=-12, dip=-0.10, bend=0.8, stance=0.2, tilt=3, chest=-16, head=16,
             rua=(-0.45, -0.40, -0.80), rla=(-0.40, -0.75, -0.50), blade=(-0.30, -0.70, -0.65), lua=(0.40, -0.20, -0.89))),
    (0.40, P()),
]

# ------------------------------------------------------------------ combo hit 3: overhead finisher (wider)
# Windup 0.25: rear back, sword raised high behind the head (tip down the back), off hand up for balance.
# Strike 0.1: chops straight down the centre line into a deep crouch, tip to the ground in front.
# Recovery 0.35: a short impact hold, then up to rest.
H3 = [
    (0.00, P()),
    (0.10, P(dip=-0.05, bend=0.5, stance=0.4, chest=-8, lean=-4,
             rua=(-0.45, -0.55, 0.70), rla=(-0.20, -0.30, 0.93), blade=(0.0, -0.20, 0.98),
             lua=(0.50, -0.60, 0.20), lla=(0.10, -0.40, 0.91))),
    (0.25, P(dip=-0.04, bend=0.6, stance=0.8, tilt=3, chest=-10, lean=-14, hlean=-4, head=-4,
             rua=(-0.30, 0.15, 0.94), rla=(-0.05, 0.55, 0.83), blade=(0.0, 0.70, -0.71),
             lua=(0.45, -0.30, 0.84), lla=(0.10, 0.20, 0.97)), 'lin'),
    (0.29, P(dip=-0.18, bend=1.1, stance=0.6, chest=-4, lean=6, hlean=4,
             rua=(-0.25, -0.70, 0.67), rla=(-0.10, -0.95, 0.30), blade=(0.0, -0.45, 0.89), wmax=55,
             lua=(0.45, -0.75, 0.30), lla=(0.20, -0.95, -0.10)), 'lin'),
    (0.35, P(dip=-0.42, bend=1.9, stance=0.6, chest=0, lean=22, hlean=12, head=-6,
             rua=(-0.20, -0.90, -0.38), rla=(-0.08, -0.72, -0.69), blade=(0.0, -0.50, -0.87), wmax=55,
             lua=(0.50, -0.55, -0.67), lla=(0.30, -0.30, -0.90))),
    (0.48, P(dip=-0.36, bend=1.7, stance=0.5, lean=18, hlean=10, head=-6,
             rua=(-0.22, -0.88, -0.42), rla=(-0.10, -0.70, -0.71), blade=(0.0, -0.45, -0.89), wmax=55,
             lua=(0.50, -0.50, -0.70), lla=(0.30, -0.30, -0.90))),
    (0.70, P()),
]

# ------------------------------------------------------------------ special: Piercing Lunge (14-stud dash)
# Server: Windup = the dash (Lunge.Seconds 0.25) during which the ROOT is moved by the server; Active 0.1;
# Recovery 0.3. Clip: snaps into a long thrusting stride in 0.06 s and holds it (leaning into the dash, sword
# level forward, off arm back), drives the arm fully out on the hit, then recovers. Legs stride in place.
LUNGE = [
    (0.00, P()),
    (0.06, P(hip=10, chest=18, hlean=14, lean=8, dip=-0.30, lunge=0.8, head=-12,
             rua=(-0.30, -0.85, 0.10), rla=(-0.05, -0.99, 0.10), blade=(0.05, -0.99, 0.05), wmax=60,
             lua=(0.55, 0.55, -0.62), lla=(0.40, 0.75, -0.50))),
    (0.25, P(hip=12, chest=22, hlean=16, lean=10, dip=-0.34, lunge=0.95, head=-14,
             rua=(-0.25, -0.92, 0.12), rla=(-0.03, -0.99, 0.08), blade=(0.04, -0.99, 0.04), wmax=60,
             lua=(0.55, 0.60, -0.58), lla=(0.40, 0.80, -0.45)), 'lin'),
    (0.30, P(hip=16, chest=30, hlean=18, lean=12, dip=-0.38, lunge=1.0, head=-20,
             rua=(-0.08, -0.99, 0.08), rla=(0.02, -0.99, 0.05), blade=(0.02, -0.99, 0.02), wmax=60,
             lua=(0.50, 0.65, -0.57), lla=(0.40, 0.82, -0.42))),
    (0.35, P(hip=16, chest=30, hlean=18, lean=12, dip=-0.38, lunge=1.0, head=-20,
             rua=(-0.08, -0.99, 0.08), rla=(0.02, -0.99, 0.05), blade=(0.02, -0.99, 0.02), wmax=60,
             lua=(0.50, 0.65, -0.57), lla=(0.40, 0.82, -0.42))),
    (0.50, P(hip=6, chest=10, hlean=6, dip=-0.14, lunge=0.4, bend=0.5, head=-6,
             rua=(-0.30, -0.70, -0.65), rla=(-0.20, -0.85, -0.45), blade=(0.0, -0.75, -0.66), lua=(0.45, 0.20, -0.87))),
    (0.65, P()),
]

# ------------------------------------------------------------------ charge: Whirlwind (Spin, the default)
# Charging (ChargeSeconds 0.8): coil right, crouched, sword held out low behind on the right, level.
# Release: Windup 0.1 + Active 0.1 = one full turn in place (the body rotates about the hips; the root never moves),
# sword level and arm straight out to the right; Recovery 0.5 unwinds to rest.
COIL = dict(hip=-30, chest=-50, dip=-0.30, bend=1.6, stance=0.8, tilt=6, head=50, lean=4,
            rua=(-0.85, 0.45, -0.25), rla=(-0.55, 0.80, -0.20), blade=(-0.20, 0.97, 0.05), wmax=55,
            lua=(0.60, -0.55, -0.58), lla=(0.25, -0.95, -0.15))
OUT = dict(hip=-10, chest=-20, dip=-0.28, bend=1.5, stance=0.3, head=20, lean=6,
           rua=(-0.95, -0.25, 0.05), rla=(-0.98, -0.18, 0.05), blade=(-0.30, -0.95, 0.0), wmax=60,
           lua=(0.90, 0.20, -0.38), lla=(0.95, 0.25, -0.20))
CHARGE_START = [(0.00, P()), (0.15, P(**COIL))]
CHARGE_HOLD = [   # loop: the coil breathes and trembles slightly
    (0.00, P(**COIL)),
    (0.20, P(**dict(COIL, dip=-0.33, chest=-53, hip=-31))),
    (0.40, P(**COIL)),
    (0.60, P(**dict(COIL, dip=-0.33, chest=-53, hip=-31))),
    (0.80, P(**COIL)),
]
SPIN = [
    (0.00, P(**COIL), 'lin'),
    (0.10, P(**dict(OUT, spin=140)), 'lin'),
    (0.20, P(**dict(OUT, spin=330))),
    (0.32, P(**dict(OUT, spin=380, dip=-0.24, bend=1.3))),
    (0.70, P()),
]

# ------------------------------------------------------------------ guard (Partial: can still walk at half speed)
# Upper body only (UpperTorso, Head, arms, hands): the legs keep the walk/idle. Sword held across the face/chest,
# blade level pointing left, off forearm braced up behind it. Raise 0.15 s (RaiseSeconds), then a breathing loop.
GUARD = dict(chest=-10, lean=4, head=8,
             rua=(-0.35, -0.80, -0.10), rla=(0.45, -0.70, 0.55), blade=(0.98, -0.10, 0.15), wmax=60,
             lua=(0.40, -0.75, -0.20), lla=(-0.35, -0.60, 0.70))
GUARD_RAISE = [(0.00, P()), (0.15, P(**GUARD))]
GUARD_LOOP = [
    (0.00, P(**GUARD)),
    (0.60, P(**dict(GUARD, chest=-12, lean=6))),
    (1.20, P(**GUARD)),
]

UPPER = ('UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand')

CLIPS = {
    # name: keys, phases = (windup_end, strike_end, total) for 3-part attacks; loop / bones optional.
    'Combo3_Hit1': dict(keys=H1, phases=(0.15, 0.25, 0.40)),
    'Combo3_Hit2': dict(keys=H2, phases=(0.15, 0.25, 0.40)),
    'Combo3_Hit3': dict(keys=H3, phases=(0.25, 0.35, 0.70)),
    'Lunge': dict(keys=LUNGE, phases=(0.25, 0.35, 0.65)),
    'Whirlwind_ChargeStart': dict(keys=CHARGE_START, phases=None),
    'Whirlwind_ChargeHold': dict(keys=CHARGE_HOLD, phases=None, loop=True),
    'Whirlwind_Release': dict(keys=SPIN, phases=(0.10, 0.20, 0.70)),
    'Guard_Raise': dict(keys=GUARD_RAISE, phases=None, bones=UPPER),
    'Guard_Loop': dict(keys=GUARD_LOOP, phases=None, loop=True, bones=UPPER),
}


def params_at(keys, t):
    for k0, k1 in zip(keys, keys[1:]):
        t0, p0 = k0[0], k0[1]; t1, p1 = k1[0], k1[1]
        if t0 <= t <= t1:
            f = (t - t0) / (t1 - t0) if t1 > t0 else 1.0
            return lerp_params(p0, p1, f if (len(k0) > 2 and k0[2] == 'lin') else ease(f))
    return lerp_params(keys[-1][1], keys[-1][1], 1.0)


def clip_length(name):
    return CLIPS[name]['keys'][-1][0]


def build_action(name):
    if not REST:
        measure_rest()
    a = arm(); spec = CLIPS[name]
    old = bpy.data.actions.get(name)
    if old:
        old.name = name + '_old'                       # superseded take kept in the file (never deleted)
    act = bpy.data.actions.new(name); act.use_fake_user = True
    a.animation_data_create(); a.animation_data.action = act
    n = round(clip_length(name) * FPS); bones = spec.get('bones')
    for f in range(n + 1):
        key(pose_from(params_at(spec['keys'], f / FPS)), f, bones)
    sc = bpy.context.scene; sc.frame_start = 0; sc.frame_end = n
    for m in list(sc.timeline_markers):
        sc.timeline_markers.remove(m)
    if spec.get('phases'):
        for lbl, t in zip(('windup_end', 'strike_end', 'end'), spec['phases']):
            sc.timeline_markers.new(lbl, frame=round(t * FPS))
    return dict(action=act.name, frames=n)

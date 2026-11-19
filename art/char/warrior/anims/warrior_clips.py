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
    base = dict(hip=0.0, chest=0.0, lean=0.0, head=0.0, dip=0.0, bend=0.0, stance=0.0,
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
    for k in ('hip', 'chest', 'lean', 'head', 'dip', 'bend', 'stance', 'wmax'):
        out[k] = p[k] + (q[k] - p[k]) * t
    for k, rk in (('rua', 'RightUpperArm'), ('rla', 'RightLowerArm'), ('lua', 'LeftUpperArm'), ('lla', 'LeftLowerArm'), ('blade', 'blade')):
        out[k] = slerp_dir(_dir(p, k, rk), _dir(q, k, rk), t)
    return out


def legs(bend=1.0, stance=0.0):
    """knees soft, hips back a touch; stance > 0 = right foot back (weight shift)"""
    rot('LeftUpperLeg', (1, 0, 0), 10 * bend - 6 * stance); rot('RightUpperLeg', (1, 0, 0), 10 * bend + 10 * stance)
    rot('LeftLowerLeg', (1, 0, 0), -18 * bend); rot('RightLowerLeg', (1, 0, 0), -18 * bend)
    rot('LeftFoot', (1, 0, 0), 8 * bend); rot('RightFoot', (1, 0, 0), 8 * bend)


def pose_from(p):
    reset_pose()
    if p['hip']: rot('LowerTorso', (0, 0, 1), p['hip'])
    if p['dip']: dip(p['dip'])
    if p['bend'] or p['stance']: legs(p['bend'], p['stance'])
    if p['chest']: rot('UpperTorso', (0, 0, 1), p['chest'])
    if p['lean']: rot('UpperTorso', (1, 0, 0), p['lean'])
    if p['head']: rot('Head', (0, 0, 1), p['head'])
    aim('RightUpperArm', _dir(p, 'rua', 'RightUpperArm')); aim('RightLowerArm', _dir(p, 'rla', 'RightLowerArm'))
    blade_to(_dir(p, 'blade', 'blade'), wrist_max=p['wmax'])
    aim('LeftUpperArm', _dir(p, 'lua', 'LeftUpperArm')); aim('LeftLowerArm', _dir(p, 'lla', 'LeftLowerArm'))
    return snapshot()


def ease(t):
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ combo hit 1: forehand slash, right -> left
# Sword path: rises up the outside (lift), cocked over the right shoulder tip-back (windup), swings round the
# right side level (whip), flat across the front at chest height (contact), wraps round to the left
# (follow-through), comes down to a low guard (settle), rest.
H1 = [
    (0.00, P()),
    (0.06, P(hip=-6, dip=-0.05, bend=0.5, stance=0.2, chest=-12, head=12,
             rua=(-0.80, 0.10, -0.25), rla=(-0.55, -0.10, 0.60), blade=(-0.15, 0.25, 0.95), lua=(0.35, -0.35, -0.85))),
    (0.15, P(hip=-14, dip=-0.10, bend=1.0, stance=0.4, chest=-28, lean=-3, head=32,
             rua=(-0.90, 0.30, 0.18), rla=(-0.25, 0.20, 0.95), blade=(-0.30, 0.92, -0.20),
             lua=(0.45, -0.55, -0.70), lla=(0.15, -0.95, -0.25))),
    (0.18, P(hip=-6, dip=-0.11, bend=1.05, stance=0.3, chest=-12, lean=2, head=12, wmax=55,
             rua=(-0.80, -0.50, 0.15), rla=(-0.55, -0.83, 0.10), blade=(-0.85, -0.50, 0.05),
             lua=(0.55, -0.35, -0.75), lla=(0.30, -0.70, -0.65))),
    (0.21, P(hip=4, dip=-0.12, bend=1.1, stance=0.2, chest=6, lean=6, head=-6, wmax=55,
             rua=(-0.40, -0.88, 0.10), rla=(-0.10, -0.99, 0.05), blade=(0.45, -0.89, 0.0),
             lua=(0.60, -0.10, -0.80), lla=(0.45, 0.30, -0.85))),
    (0.25, P(hip=16, dip=-0.12, bend=1.1, chest=30, lean=8, head=-32,
             rua=(0.40, -0.90, 0.02), rla=(0.85, -0.50, 0.0), blade=(0.70, 0.68, 0.10),
             lua=(0.55, 0.35, -0.75), lla=(0.40, 0.55, -0.70))),
    (0.32, P(hip=8, dip=-0.06, bend=0.6, chest=12, head=-12,
             rua=(0.05, -0.55, -0.83), rla=(0.30, -0.85, -0.40), blade=(0.35, -0.75, -0.55), lua=(0.45, 0.10, -0.89))),
    (0.40, P()),
]

CLIPS = {
    # name: keys [(seconds, params)], phases = (windup_end_s, strike_end_s, total_s)
    'Combo3_Hit1': dict(keys=H1, phases=(0.15, 0.25, 0.40)),
}


def params_at(keys, t):
    for (t0, p0), (t1, p1) in zip(keys, keys[1:]):
        if t0 <= t <= t1:
            return lerp_params(p0, p1, ease((t - t0) / (t1 - t0)) if t1 > t0 else 1.0)
    return lerp_params(keys[-1][1], keys[-1][1], 1.0)


def build_action(name):
    if not REST:
        measure_rest()
    a = arm(); spec = CLIPS[name]
    old = bpy.data.actions.get(name)
    if old:
        old.name = name + '_old'                       # superseded take kept in the file (never deleted)
    act = bpy.data.actions.new(name); act.use_fake_user = True
    a.animation_data_create(); a.animation_data.action = act
    n = round(spec['phases'][2] * FPS)
    for f in range(n + 1):
        key(pose_from(params_at(spec['keys'], f / FPS)), f)
    sc = bpy.context.scene; sc.frame_start = 0; sc.frame_end = n
    for m in list(sc.timeline_markers):
        sc.timeline_markers.remove(m)
    for lbl, t in zip(('windup_end', 'strike_end', 'end'), spec['phases']):
        sc.timeline_markers.new(lbl, frame=round(t * FPS))
    return dict(action=act.name, frames=n)

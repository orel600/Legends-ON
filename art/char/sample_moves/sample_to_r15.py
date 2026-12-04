"""Class-preview sample moves -> R15 KeyframeSequences, 1:1 (ARI, 4.12.2026; Orel: the picks in game exactly like the
samples). Input: the JSON that dump_poses.mjs writes from a class module's own pose(t, st) at 60 fps
(art/vfx/class-preview-3d/<class>.js @ a110dbe, with its motion layer). Output per move:
  kfs/<Class>_<ID>.rbxmx  - Motor6D R15 clip, 60 keys / s, Linear (the sample's own easing is in pose(t)),
                            Action priority, a "Hit" marker on every HITS time;
  root/<Class>_<ID>.json  - the root path the GAME must move the HumanoidRootPart along (studs, the hero's
                            start frame: right +X, up +Y, forward -Z) plus the hide flags; the clip never moves the root.
Posing replicates engine.js poseHero() on the R15 joint layout (art/char/gather/gather_clips.py's block rig):
  root  = pos + crouch drop (crouch * H * 0.13, H = 5 studs), turned Ry(yaw) Rx(pitch) Rz(roll) about the feet point;
  aims  = UpperTorso->Head lean, twist, legs (crouch / lift), arms armDir(pitch, spread, yaw), each a minimal
          rotation of the bone's current direction onto the target, children following, exactly as aim() does;
  hands = turned so their long axis (-Y) runs along the blade (forearm bent toward forward by bR / bL, placeWeapons).
In the clip the vertical part of pos and every turn stay (relative to the move's first frame: the yaw is measured from
the starting facing); the horizontal part of pos goes to root/*.json for the code.
The sample's frame is three.js (forward +Z, right -X); Roblox's is forward -Z, right +X: M = diag(-1, 1, -1).
Usage: python sample_to_r15.py <dump.json> <ClassName> [IDs,...]"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
V = lambda *a: np.array(a, float)
M = np.diag([-1.0, 1.0, -1.0])
H = 5.0
# Refit 4.12 to QUINN's measured game hero (HipHeight 2.10, HRP centre 3.06 and LowerTorso centre 2.22 above the floor,
# UpperLeg 1.30 / LowerLeg 1.05 / Foot 0.65 tall): hips 2.0 above the floor, ankles 0.45 (was 2.0 / 0.15 on a
# 3.0 floor: the old legs were 0.3 studs too long, so bent knees left the real feet in the air).
JOINT = {'LowerTorso': V(0, -0.84, 0), 'UpperTorso': V(0, -0.575, 0), 'Head': V(0, 1.0, 0),
         'RightUpperArm': V(1.0, 0.76, 0), 'RightLowerArm': V(1.5, -0.06, 0), 'RightHand': V(1.5, -0.95, 0),
         'LeftUpperArm': V(-1.0, 0.76, 0), 'LeftLowerArm': V(-1.5, -0.06, 0), 'LeftHand': V(-1.5, -0.95, 0),
         'RightUpperLeg': V(0.5, -1.06, 0), 'RightLowerLeg': V(0.5, -1.86, 0), 'RightFoot': V(0.5, -2.61, 0),
         'LeftUpperLeg': V(-0.5, -1.06, 0), 'LeftLowerLeg': V(-0.5, -1.86, 0), 'LeftFoot': V(-0.5, -2.61, 0)}
TIPS = {'Head': V(0, 2.0, 0), 'RightHand': V(1.5, -1.25, 0), 'LeftHand': V(-1.5, -1.25, 0),
        'RightFoot': V(0.5, -3.06, -0.3), 'LeftFoot': V(-0.5, -3.06, -0.3)}     # for the strips only
PARENT = {'LowerTorso': None, 'UpperTorso': 'LowerTorso', 'Head': 'UpperTorso',
          'RightUpperArm': 'UpperTorso', 'RightLowerArm': 'RightUpperArm', 'RightHand': 'RightLowerArm',
          'LeftUpperArm': 'UpperTorso', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
          'RightUpperLeg': 'LowerTorso', 'RightLowerLeg': 'RightUpperLeg', 'RightFoot': 'RightLowerLeg',
          'LeftUpperLeg': 'LowerTorso', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg'}
ORDER = list(PARENT)
O_R = V(0, -3.06, 0)                                        # the feet point under the HumanoidRootPart (Roblox)
JS = {b: M @ (JOINT[b] - O_R) for b in ORDER}              # joints in the sample's hero frame, from the feet point
DEF = dict(pos=[0, 0, 0], yaw=0, crouch=0, lean=0, twist=0, R=[.2, .12, .35, .1], L=[.2, .12, .35, .1], spinRoll=0, pitch=0)


def rot(axis, a):
    axis = np.asarray(axis, float); n = np.linalg.norm(axis)
    if n < 1e-12:
        return np.eye(3)
    x, y, z = axis / n; c, s = math.cos(a), math.sin(a)
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def from_unit(a, b):
    """three.js Quaternion.setFromUnitVectors as a matrix"""
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); d = float(np.dot(a, b))
    if d < -0.999999:
        ax = np.cross(V(1, 0, 0), a)
        if np.linalg.norm(ax) < 1e-6:
            ax = np.cross(V(0, 1, 0), a)
        return rot(ax, math.pi)
    return rot(np.cross(a, b), math.atan2(np.linalg.norm(np.cross(a, b)), d))


def unit(v):
    return v / np.linalg.norm(v)


def arm_dir(s, pitch, spread, yaw=0.0):
    d = V(0, -math.cos(pitch), math.sin(pitch)) * math.cos(spread) + V(-s, 0, 0) * math.sin(spread)
    return unit(rot(V(0, 1, 0), yaw) @ d)


class Rig:
    def __init__(self, R0, root):
        self.R0, self.root = R0, root
        self.L = {b: np.eye(3) for b in ORDER}
        self.fk()

    def fk(self):
        self.W, self.P = {}, {}
        for b in ORDER:
            p = PARENT[b]
            if p is None:
                self.W[b] = self.R0 @ self.L[b]; self.P[b] = self.root + self.R0 @ JS[b]
            else:
                self.W[b] = self.W[p] @ self.L[b]; self.P[b] = self.P[p] + self.W[p] @ (JS[b] - JS[p])

    def set_world(self, b, Wn):
        p = PARENT[b]; self.L[b] = (self.W[p] if p else self.R0).T @ Wn; self.fk()

    def aim(self, b, child, dir_local):
        cur = self.P[child] - self.P[b]; tgt = unit(self.R0 @ dir_local)
        self.set_world(b, from_unit(cur, tgt) @ self.W[b])


HIP_H = 2.2          # the LowerTorso pivot above the feet point: flips turn about it (not about the feet)


def pose_rig(o, yaw0, blades=False):
    o = {**DEF, **o}
    R0 = rot(V(0, 1, 0), o['yaw'] - yaw0) @ rot(V(1, 0, 0), o.get('pitch') or 0) @ rot(V(0, 0, 1), o.get('spinRoll') or 0)
    drop = -o['crouch'] * H * .13
    # natural pass (Orel 4.12): a flip turns about the hips, not about the feet point as in the sample, so the
    # head never goes through the floor; upright poses are unchanged (the blend starts at 20 deg of tilt)
    tilt = math.acos(max(-1.0, min(1.0, R0[1, 1])))
    wp = min(1.0, max(0.0, (tilt - 0.35) / 0.85)); wp = wp * wp * (3 - 2 * wp)
    c = V(0, HIP_H * wp, 0)
    rig = Rig(R0, V(0, o['pos'][1] + drop, 0) + c - R0 @ c)
    rig.aim('UpperTorso', 'Head', unit(V(0, 1, math.sin(o['lean']) * 1.2)))
    if o.get('twist'):
        rig.set_world('UpperTorso', rot(R0 @ V(0, 1, 0), o['twist']) @ rig.W['UpperTorso'])
    for s, U, L2, F, lift in ((1, 'RightUpperLeg', 'RightLowerLeg', 'RightFoot', o.get('liftR') or 0),
                              (-1, 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', o.get('liftL') or 0)):
        c = min(1.6, max(0.0, o['crouch'] + lift * 1.2)); w = .12 + o['crouch'] * .12
        rig.aim(U, L2, unit(V(-s * w, -1, .25 + c * .9)))
        rig.aim(L2, F, unit(V(-s * .05, -1, -.15 - c * .55 + lift * .8)))
    tw = o.get('twist') or 0
    for s, U, Lo, Hd, k in ((1, 'RightUpperArm', 'RightLowerArm', 'RightHand', o['R']), (-1, 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', o['L'])):
        k = list(k) + [0] * (6 - len(k))
        rig.aim(U, Lo, arm_dir(s, k[0], k[1], (k[4] or 0) * -s + tw))
        rig.aim(Lo, Hd, arm_dir(s, k[2], k[3], (k[5] or 0) * -s + tw))
    if not blades:
        return rig                                    # other classes: the hands follow the forearms, as in poseHero
    # the Assassin's hands: long axis along the blade (its placeWeapons: the forearm bent toward forward by bR / bL)
    fwd = R0 @ V(0, 0, 1); up = R0 @ V(0, 1, 0)
    for s, Hd, Lo, wb in ((1, 'RightHand', 'RightLowerArm', o.get('bR', .9)), (-1, 'LeftHand', 'LeftLowerArm', o.get('bL', .9))):
        if wb is None:
            wb = .9
        fa = unit(rig.P[Hd] - rig.P[Lo]); perp = fwd - np.dot(fwd, fa) * fa
        perp = up.copy() if np.dot(perp, perp) < 1e-8 else unit(perp)
        blade = unit(fa * math.cos(wb) + perp * math.sin(wb))
        rig.set_world(Hd, from_unit(fa, blade) @ rig.W[Hd])
    return rig


def to_roblox(rig):
    """Motor6D Transforms (Roblox frame) from a posed rig"""
    T = {}
    Wr = {b: M @ rig.W[b] @ M for b in ORDER}
    for b in ORDER:
        p = PARENT[b]; A = np.eye(4)
        A[:3, :3] = (Wr[p].T @ Wr[b]) if p else Wr[b]
        if p is None:
            A[:3, 3] = (M @ rig.P[b] + O_R) - JOINT[b]
        T[b] = A
    return T


# ------------------------------------------------------------------ export
def f6(x):
    return ('%.6f' % x).rstrip('0').rstrip('.') if abs(x) > 1e-9 else '0'


REF = [0]


def ref():
    REF[0] += 1; return 'RBX%08X' % REF[0]


def cfxml(A):
    keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    vals = [A[0, 3], A[1, 3], A[2, 3]] + [A[i, j] for i in range(3) for j in range(3)]
    return '<CoordinateFrame name="CFrame">' + ''.join('<%s>%s</%s>' % (k, f6(x), k) for k, x in zip(keys, vals)) + '</CoordinateFrame>'


RREST = None      # visual rig bones' rest rotations (RootPart space): set -> export in BONE space


def bone_space(T):
    """Motor6D-style Transforms -> Bone.Transform for a rig whose bones rest rotated: T_bone = Rr^T T Rr"""
    out = {}
    for b, A in T.items():
        Rr = RREST[b]; B = np.eye(4); B[:3, :3] = Rr.T @ A[:3, :3] @ Rr; B[:3, 3] = Rr.T @ A[:3, 3]; out[b] = B
    return out


def pose_xml_visual(T):
    """the visual rigs' pose tree (as the Warrior / Tank v2 clips): RootPart > Root > HumanoidRootNode > LowerTorso ..."""
    inner = pose_xml('HumanoidRootPart', T)
    inner = inner[inner.find('</Properties>') + len('</Properties>'):inner.rfind('</Item>')]
    wrap = lambda n, k: ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">0</float>'
                         '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>%s</Item>' % (ref(), n, cfxml(np.eye(4)), k))
    return wrap('RootPart', wrap('Root', wrap('HumanoidRootNode', inner)))


def pose_xml(name, T):
    kids = ''.join(pose_xml(c, T) for c in ORDER if PARENT[c] == (None if name == 'HumanoidRootPart' else name))
    A = T.get(name, np.eye(4))
    return ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>%s</Item>'
            % (ref(), name, cfxml(A), 0 if name == 'HumanoidRootPart' else 1, kids))


# ------------------------------------------------------------------ the natural pass (Orel 4.12, after the WB video)
# "Longer and a bit slower, more natural (weight, anticipation, follow-through); the feet must plant, step and shift
# weight (no sliding / floating, no stiff legs)." It overrides strict 1:1 timing for the body only:
SLOW = 1.2            # every move plays 20% longer (markers move with it)
STEP_T = 0.22         # a step takes this long
STEP_H = 0.32         # foot lift at the middle of a step (studs)
STEP_DIST = 0.55      # a planted foot steps when its natural spot drifts this far (studs) ...
STEP_YAW = math.radians(35)   # ... or the body turns this far from the foot
DROP_CAP = float(os.environ.get('DROP_CAP', '0.3'))   # any-body safety: max pelvis drop while a foot stands (studs)
KNEE_MAX = 0.93       # legs never straighter than this share of their length (soft knees: the pelvis drops instead)
SHIFT = 0.16          # the pelvis moves toward the standing foot while the other steps
ANT, ANT_T = 0.35, (0.30, 0.04)    # anticipation: a counter-move before each hit (weight, window before the hit)
FOL, FOL_T = 0.30, (0.03, 0.36)    # follow-through: the motion carries past the hit
UPPER = ('UpperTorso', 'Head', 'RightUpperArm', 'RightLowerArm', 'RightHand', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand')
ANKLE_H = float(JS['RightFoot'][1])


def lerp_pose(a, b, k):
    out = {}
    for key in set(a) | set(b):
        va, vb = a.get(key, b.get(key)), b.get(key, a.get(key))
        if isinstance(va, bool) or isinstance(vb, bool) or va is None or vb is None:
            out[key] = va if k < .5 else vb
        elif isinstance(va, (int, float)) and isinstance(vb, (int, float)):
            out[key] = va + (vb - va) * k
        elif isinstance(va, list) and isinstance(vb, list) and len(va) == len(vb):
            out[key] = [(x if x is not None else 0) + ((y if y is not None else 0) - (x if x is not None else 0)) * k for x, y in zip(va, vb)]
        else:
            out[key] = va if k < .5 else vb
    return out


def unwrap(frames):
    out = []; prev = None
    for o in frames:
        o = dict(o)
        for key in ('yaw', 'pitch', 'spinRoll', 'twist'):
            if isinstance(o.get(key), (int, float)) and prev is not None and isinstance(prev.get(key), (int, float)):
                while o[key] - prev[key] > math.pi:
                    o[key] -= 2 * math.pi
                while o[key] - prev[key] < -math.pi:
                    o[key] += 2 * math.pi
        out.append(o); prev = o
    return out


def sample_at(frames, t0):
    f = min(len(frames) - 1.0, max(0.0, t0 * 60)); i = int(math.floor(f)); j = min(len(frames) - 1, i + 1)
    return lerp_pose(frames[i], frames[j], f - i)


def body_yaw(R0):
    f = R0 @ V(0, 0, 1); return math.atan2(f[0], f[2])


def smooth(x, sigma):
    x = np.asarray(x, float)
    if sigma <= 0 or len(x) < 3:
        return x
    r = int(3 * sigma); k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2); k /= k.sum()
    pad = np.pad(x, (r, r), mode='edge'); return np.convolve(pad, k, mode='valid')


def leg_ik(rig, side, target, yaw=None, w=1.0):
    U, L2, F = side + 'UpperLeg', side + 'LowerLeg', side + 'Foot'
    Wf0 = rig.W[F].copy(); target = rig.P[F] + (target - rig.P[F]) * w      # w < 1: blending from / to the sample's leg
    l1 = np.linalg.norm(JS[L2] - JS[U]); l2 = np.linalg.norm(JS[F] - JS[L2])
    hip = rig.P[U]; d = target - hip; dist = min(np.linalg.norm(d), (l1 + l2) * 0.999); dn = unit(d)
    s = 1 if side == 'Right' else -1
    pole = rig.R0 @ V(-s * 0.25, 0, 1)                      # knees forward, a little out (sample frame: right = -X)
    a = max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)))
    p = pole - np.dot(pole, dn) * dn; p = unit(p) if np.linalg.norm(p) > 1e-6 else rig.R0 @ V(0, 0, 1)
    knee = hip + dn * l1 * a + p * l1 * math.sqrt(1 - a * a)
    rig.set_world(U, from_unit(rig.P[L2] - rig.P[U], knee - hip) @ rig.W[U])
    rig.set_world(L2, from_unit(rig.P[F] - rig.P[L2], (hip + dn * dist) - knee) @ rig.W[L2])
    if yaw is not None:
        flat = rot(V(0, 1, 0), yaw)
        rig.set_world(F, flat if w >= 1 else mof(slerp_x(qof(Wf0), qof(flat), w)))


def footwork(rigs, trk, n):
    """plan the feet: plant, step (arc), or follow the sample in the air; returns per frame {side: (mode, world target, yaw)}"""
    step_n = max(6, round(STEP_T * 60)); sides = ('Left', 'Right')
    nat = [{s: rg.P[s + 'Foot'] + V(trk[i][0], 0, trk[i][1]) for s in sides} for i, rg in enumerate(rigs)]
    yaws = [body_yaw(rg.R0) for rg in rigs]
    tilt = [math.acos(max(-1.0, min(1.0, rg.R0[1, 1]))) for rg in rigs]
    # a foot can only stand while the root moves slowly: dashes, blinks and teleports are airborne (the code moves the root)
    spd = [math.hypot(trk[min(n - 1, i + 2)][0] - trk[max(0, i - 2)][0], trk[min(n - 1, i + 2)][1] - trk[max(0, i - 2)][1])
           / ((min(n - 1, i + 2) - max(0, i - 2)) / 60) for i in range(n)]
    grounded = [{s: nat[i][s][1] < ANKLE_H + 0.3 and tilt[i] < 0.35 and spd[i] < 6.0 for s in sides} for i in range(n)]
    # QUINN in game 5.12 (WB finisher follow-through: both feet rose to 1.14 with no hop): unless the clip really
    # leaves the ground (its pelvis rises, it flips, or the root dashes), the lower foot always stands.
    for i, rg in enumerate(rigs):
        if not any(grounded[i].values()) and rg.root[1] < 0.2 and tilt[i] < 0.35 and spd[i] < 6.0:
            grounded[i][min(sides, key=lambda s: nat[i][s][1])] = True
    gw = {s: 1.0 for s in sides}; last = {s: (V(nat[0][s][0], ANKLE_H, nat[0][s][2]), yaws[0]) for s in sides}
    st = {s: dict(mode='planted', at=nat[0][s].copy(), yaw=yaws[0]) for s in sides}
    plan = []
    for i in range(n):
        for s in sides:
            f = st[s]
            if not grounded[i][s]:
                f.update(mode='air'); continue
            if f['mode'] == 'air':
                f.update(mode='planted', at=nat[i][s].copy(), yaw=yaws[i])
            if f['mode'] == 'step' and i >= f['t0'] + step_n:
                f.update(mode='planted', at=f['to'], yaw=f['yaw_to'])
        order = sorted(sides, key=lambda s: -np.linalg.norm((nat[min(n - 1, i + 6)][s] - st[s].get('at', nat[i][s]))[[0, 2]]))
        for s in order:
            f = st[s]; o = st['Right' if s == 'Left' else 'Left']
            if f['mode'] != 'planted':
                continue
            look = min(n - 1, i + step_n)
            err = np.linalg.norm((nat[min(n - 1, i + 6)][s] - f['at'])[[0, 2]])
            yerr = abs((yaws[i] - f['yaw'] + math.pi) % (2 * math.pi) - math.pi)
            end = i >= n - step_n - 2 and np.linalg.norm((nat[n - 1][s] - f['at'])[[0, 2]]) > 0.12
            if (err > STEP_DIST or yerr > STEP_YAW or end) and (o['mode'] != 'step' or err > 2.2 * STEP_DIST):
                tgt = nat[n - 1][s] if end else nat[look][s]
                f.update(mode='step', t0=i, fr=f['at'].copy(), to=V(tgt[0], ANKLE_H, tgt[2]), yaw_fr=f['yaw'],
                         yaw_to=yaws[n - 1] if end else yaws[look])
        row = {}
        for s in sides:
            f = st[s]
            gw[s] = min(1.0, gw[s] + 1 / 6) if f['mode'] != 'air' else max(0.0, gw[s] - 1 / 6)
            if f['mode'] == 'air':
                row[s] = ('air', last[s][0], last[s][1], 0.0, gw[s])
            elif f['mode'] == 'planted':
                row[s] = ('planted', V(f['at'][0], ANKLE_H, f['at'][2]), f['yaw'], 0.0, gw[s]); last[s] = (row[s][1], row[s][2])
            else:
                k = min(1.0, (i - f['t0']) / step_n); e = k * k * (3 - 2 * k)
                p = f['fr'] + (f['to'] - f['fr']) * e; p = V(p[0], ANKLE_H + STEP_H * math.sin(math.pi * k), p[2])
                dy = (f['yaw_to'] - f['yaw_fr'] + math.pi) % (2 * math.pi) - math.pi
                row[s] = ('step', p, f['yaw_fr'] + dy * e, math.sin(math.pi * k), gw[s]); last[s] = (p, row[s][2])
        plan.append(row)
    return plan


def qof(Rm):
    q = np.array([math.sqrt(max(0.0, 1 + Rm[0, 0] + Rm[1, 1] + Rm[2, 2])) / 2,
                  math.copysign(math.sqrt(max(0.0, 1 + Rm[0, 0] - Rm[1, 1] - Rm[2, 2])) / 2, Rm[2, 1] - Rm[1, 2]),
                  math.copysign(math.sqrt(max(0.0, 1 - Rm[0, 0] + Rm[1, 1] - Rm[2, 2])) / 2, Rm[0, 2] - Rm[2, 0]),
                  math.copysign(math.sqrt(max(0.0, 1 - Rm[0, 0] - Rm[1, 1] + Rm[2, 2])) / 2, Rm[1, 0] - Rm[0, 1])])
    return q / np.linalg.norm(q)


def mof(q):
    w, x, y, z = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp_raw(a, b, t):
    """slerp / extrapolation along the given path (no shortest-arc flip)"""
    d = max(-1.0, min(1.0, float(np.dot(a, b))))
    if abs(d) > 0.9999:
        q = a + (b - a) * t; return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


def slerp_x(a, b, t):
    """slerp that also extrapolates (t < 0 or > 1)"""
    if np.dot(a, b) < 0:
        b = -b
    d = min(1.0, float(np.dot(a, b)))
    if d > 0.9999:
        q = a + (b - a) * t; return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


def upper_pass(Ts, hits):
    """anticipation before and follow-through after each hit, then a light smoothing away from the hits (upper body)"""
    n = len(Ts); dts = round(0.08 * 60)
    Q = {b: [qof(T[b][:3, :3]) for T in Ts] for b in UPPER}
    out = {b: list(v) for b, v in Q.items()}
    for i in range(n):
        t = i / 60; wa = wf = 0.0
        for h in hits:
            a0, a1 = h - ANT_T[0], h - ANT_T[1]
            if a0 <= t <= a1:
                wa = max(wa, ANT * math.sin(math.pi * (t - a0) / (a1 - a0)))
            f0, f1 = h + FOL_T[0], h + FOL_T[1]
            if f0 <= t <= f1:
                wf = max(wf, FOL * math.sin(math.pi * (t - f0) / (f1 - f0)))
        for b in UPPER:
            q = Q[b][i]
            if wa > 0:
                q = slerp_x(q, Q[b][min(n - 1, i + dts)], -wa)       # lean back against the coming motion
            if wf > 0:
                q = slerp_x(q, Q[b][max(0, i - dts)], -wf)           # keep going the way it was moving
            out[b][i] = q
    near = [any(abs(i / 60 - h) < 0.05 for h in hits) for i in range(n)]
    for b in UPPER:
        arr = np.array(out[b])
        for j in range(1, n):
            if np.dot(arr[j], arr[j - 1]) < 0:
                arr[j] = -arr[j]
        sm_ = np.stack([smooth(arr[:, c], 1.3) for c in range(4)], 1)
        for i in range(n):
            q = arr[i] if near[i] else sm_[i]
            Ts[i][b][:3, :3] = mof(q)
    return Ts


ARM_K = float(os.environ.get('ARM_K', '1.0'))     # (first try: scaling the arm's own motion; too weak, replaced by swing_arms)
SWING = os.environ.get('SWING', '1') == '1'       # Orel 4.12: "his hand must really do the motion"
COIL, UNCOIL, LEAN = 35.0, 22.0, 10.0              # chest turn away for the wind-up / into the hit, forward lean at the hit (deg)


def arm_ik(rig, side, target):
    U, Lo, Hd = side + 'UpperArm', side + 'LowerArm', side + 'Hand'
    l1 = np.linalg.norm(JS[Lo] - JS[U]); l2 = np.linalg.norm(JS[Hd] - JS[Lo])
    sh = rig.P[U]; d = target - sh; dist = min(np.linalg.norm(d), (l1 + l2) * 0.995); dn = unit(d)
    s = 1 if side == 'Right' else -1
    pole = rig.R0 @ V(-s * 0.7, -1.0, -0.3)                  # elbow out, down, a little back (sample frame)
    a = max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)))
    p = pole - np.dot(pole, dn) * dn; p = unit(p) if np.linalg.norm(p) > 1e-6 else rig.R0 @ V(0, -1, 0)
    elbow = sh + dn * l1 * a + p * l1 * math.sqrt(1 - a * a)
    rig.set_world(U, from_unit(rig.P[Lo] - rig.P[U], elbow - sh) @ rig.W[U])
    rig.set_world(Lo, from_unit(rig.P[Hd] - rig.P[Lo], (sh + dn * dist) - elbow) @ rig.W[Lo])


def swing_arms(rigs, hits):
    """a real arm swing into every hit: the striking hand winds up high and back over its shoulder, then whips
    along a big arc (ease-in, the hand leading) to full reach toward where the sample's hand strikes, lands there
    exactly on the Hit frame, carries on past it (follow-through) and blends back into the sample's pose.
    The striking arm = the one whose hand moves most into the hit."""
    n = len(rigs); prev_end = 0; winds = []
    arm_len = {s: np.linalg.norm(JS[s + 'LowerArm'] - JS[s + 'UpperArm']) + np.linalg.norm(JS[s + 'Hand'] - JS[s + 'LowerArm']) + 0.27
               for s in ('Right', 'Left')}
    for h in hits:
        ih = min(n - 1, round(h * 60)); iw = max(prev_end, ih - 21, 1); ia = max(prev_end, iw - 12); ie = min(n - 1, ih + 20)
        if ih - iw < 5:
            winds.append(None); continue
        winds.append(ia / 60)                                         # the Windup marker: where the arm starts to rise
        move = {s: sum(np.linalg.norm(rigs[i][s + 'Hand'] - rigs[i - 1][s + 'Hand']) if False else
                       np.linalg.norm(rigs[i].P[s + 'Hand'] - rigs[i - 1].P[s + 'Hand']) for i in range(iw, ih + 1))
                for s in ('Right', 'Left')}
        side = max(move, key=move.get); sg = 1 if side == 'Right' else -1
        rg = rigs[ih]; fwd = rg.R0 @ V(0, 0, 1); up = rg.R0 @ V(0, 1, 0); out = rg.R0 @ V(-sg, 0, 0)
        sh = rg.P[side + 'UpperArm']
        dh = unit(rg.P[side + 'Hand'] - sh)
        d_hit = unit(dh * 0.6 + fwd * 1.0)                            # the strike reaches out in front
        d_wind = unit(up * 1.0 - fwd * 0.8 + out * 0.3 - d_hit * 0.3)    # high and back over the shoulder
        axis = np.cross(d_wind, d_hit); axis = unit(axis) if np.linalg.norm(axis) > 1e-6 else out
        span = math.acos(max(-1.0, min(1.0, float(np.dot(d_wind, d_hit)))))
        L = arm_len[side]
        def dir_at(k):                                                # k: 0 = wind-up, 1 = hit, >1 = follow-through
            return rot(axis, span * k) @ d_wind
        for i in range(ia, ie + 1):
            rgi = rigs[i]; nat = unit(rgi.P[side + 'Hand'] - rgi.P[side + 'UpperArm'])
            if i < iw:                                                # anticipation: rise into the wind-up
                f = (i - ia) / max(1, iw - ia); w = f * f * (3 - 2 * f); k = 0.0; r = 0.82
            elif i <= ih:                                             # the whip: ease-in, fastest at the hit
                f = (i - iw) / max(1, ih - iw); w = 1.0; k = f ** 2.2; r = 0.82 + 0.16 * k
            else:                                                     # follow-through past the hit, then let go
                f = (i - ih) / max(1, ie - ih); k = 1 + 0.28 * math.sin(min(1.0, f * 1.6) * math.pi / 2); w = 1 - max(0.0, (f - 0.35) / 0.65) ** 2; r = 0.98
            # the body drives the arm: the chest coils away (striking shoulder back) for the wind-up, uncoils
            # through the hit (shoulder forward) and leans into it, then settles
            if i < iw:
                yaw_d, lean_d = -COIL * w, 0.0
            elif i <= ih:
                yaw_d, lean_d = -COIL + (COIL + UNCOIL) * k, LEAN * k
            else:
                yaw_d, lean_d = UNCOIL * w, LEAN * w
            upb = rgi.R0 @ V(0, 1, 0); leftb = rgi.R0 @ V(1, 0, 0)
            # sample frame: +yaw about up turns the chest to its left; the right shoulder goes back with -sg
            rgi.set_world('UpperTorso', rot(leftb, math.radians(lean_d)) @ rot(upb, math.radians(sg * yaw_d)) @ rgi.W['UpperTorso'])
            nat = unit(rgi.P[side + 'Hand'] - rgi.P[side + 'UpperArm'])
            dd = dir_at(k)
            if w < 1:
                dd = unit(nat * (1 - w) + dd * w)
            arm_ik(rgi, side, rgi.P[side + 'UpperArm'] + dd * L * r)
        prev_end = ih + 6
    return rigs, winds
TORSO_K = 1.4


def arm_pass(Ts, hits, winds):
    """the striking arm really swings: from its Windup pose, the shoulder / elbow / wrist motion into each hit is
    scaled up (ARM_K) so the arc is big and the hand leads, reaching the hit pose exactly on the Hit frame; the torso
    turn is scaled a little (TORSO_K). The arm that moves most into the hit strikes (both if they are close)."""
    n = len(Ts)
    if ARM_K <= 1.0:
        return Ts
    def ang(A, B):
        Mx = A[:3, :3].T @ B[:3, :3]; return math.acos(max(-1, min(1, (np.trace(Mx) - 1) / 2)))
    for h, w in zip(hits, winds):
        ih = min(n - 1, round(h * 60)); iw = max(0, min(round(w * 60), ih - 18))   # at least 0.3 s of swing
        if ih <= iw:
            continue
        work = {}
        for s in ('Right', 'Left'):
            work[s] = sum(ang(Ts[i - 1][s + p], Ts[i][s + p]) for i in range(iw + 1, ih + 1) for p in ('UpperArm', 'LowerArm'))
        top = max(work.values()); arms = [s for s in work if work[s] >= 0.7 * top and top > 0]
        joints = {s + p: ARM_K for s in arms for p in ('UpperArm', 'LowerArm', 'Hand')}
        joints['UpperTorso'] = TORSO_K
        a, e = max(0, iw - 3), min(n - 1, ih + 18)
        rise = iw + max(1, round((ih - iw) * 0.3))
        ref = {b: qof(Ts[iw][b][:3, :3]) for b in joints}
        prev = dict(ref)
        for i in range(a, e + 1):
            if i < rise:
                f = (i - a) / max(1, rise - a); env = f * f * (3 - 2 * f)
            elif i <= ih + 3:
                env = 1.0
            else:
                f = (i - ih - 3) / max(1, e - ih - 3); env = 1 - f * f * (3 - 2 * f)
            for b, k in joints.items():
                q = qof(Ts[i][b][:3, :3])
                if np.dot(q, prev[b]) < 0:                # keep the quaternion path continuous (no hemisphere flips)
                    q = -q
                prev[b] = q
                th = 2 * math.acos(min(1.0, abs(float(np.dot(ref[b], q)))))
                want = min(th * (1 + (k - 1) * env), th + math.radians(55) * env, max(th, math.radians(150)))
                Ts[i][b][:3, :3] = mof(slerp_raw(ref[b], q, want / th if th > 1e-4 else 1.0))
    return Ts


def windups(Ts, hits):
    """a Windup marker per hit: the stillest upper-body moment before it (where the swing starts to build)"""
    n = len(Ts); spd = np.zeros(n)
    for i in range(1, n):
        for b in UPPER[:1] + UPPER[2:]:
            Mx = Ts[i - 1][b][:3, :3].T @ Ts[i][b][:3, :3]
            spd[i] += math.acos(max(-1, min(1, (np.trace(Mx) - 1) / 2)))
    spd = smooth(spd, 2); out = []; prev = 0.0
    for h in hits:
        lo = max(prev + 0.08, h - 0.9); hi = h - 0.08
        idx = [i for i in range(n) if lo <= i / 60 <= hi]
        w = (min(idx, key=lambda i: spd[i]) / 60) if idx else max(0.0, h - 0.2)
        out.append(round(w * 60) / 60); prev = h
    return out


# QUINN in game 5.12: the Mage's staff combo held both feet ~1 stud up (the sample's levitation) and the Tank's moves
# hopped: those classes stay on the ground (the sample's vertical root is dropped), except the listed real leaps.
GROUNDED = {'Mage': set(), 'Tank': {'TN8'}}


def sanitize(frames):
    """some samples hide the hero by parking it far below the floor (MG5 teleport: y = -49): treat those frames as
    hidden at the last visible spot, so the clip doesn't fly underground"""
    out = []; good = None
    for o in frames:
        o = dict(o); p = o.get('pos', [0, 0, 0])
        if p[1] < -5:
            o['hide'] = True; o['pos'] = list(good) if good is not None else [p[0], 0, p[2]]
        else:
            good = p
        out.append(o)
    return out


def retime_map(L0, src_hits, targets, hold=0.05):
    """DANA's plan d (docs/concept/clip-hit-timing.md): each sample hit (src_hits, sample time) lands at its target
    time (the first = the server windup); every hit frame holds `hold` s; the time before the first hit is squeezed,
    the time between hits follows the targets, the tail after the last hit is stretched (follow-through and settle)
    so the clip keeps at least its natural length (L0 * SLOW). Returns (length, new time -> sample time)."""
    A = [(0.0, 0.0)]
    for h, w in zip(src_hits, targets):
        A.append((w, h)); A.append((w + hold, h))
    tail = L0 - src_hits[-1]
    L = max(L0 * SLOW, A[-1][0] + tail * 1.25)
    A.append((L, L0))

    def tmap(t):
        for (t0, s0), (t1, s1) in zip(A, A[1:]):
            if t <= t1 + 1e-9:
                return s0 if t1 - t0 < 1e-9 else s0 + (s1 - s0) * (t - t0) / (t1 - t0)
        return L0
    return L, tmap

def build(mv, cls, retime=None):
    fr0 = unwrap(sanitize(mv['frames']))
    if GROUNDED.get(cls) is not None and mv.get('id') not in GROUNDED[cls]:
        fr0 = [dict(o, pos=[o.get('pos', [0, 0, 0])[0], 0.0, o.get('pos', [0, 0, 0])[2]]) for o in fr0]
    yaw0 = fr0[0].get('yaw', 0) or 0; p0 = np.array(fr0[0].get('pos', [0, 0, 0]), float)
    if retime:
        tg = retime if isinstance(retime, (list, tuple)) else [retime]
        src = [h[0] for h in mv['hits']][:len(tg)]
        L, tmap = retime_map(mv['L'], src, tg)
    else:
        L, tmap = mv['L'] * SLOW, (lambda t: t / SLOW)
    n = round(L * 60) + 1
    poses = [sample_at(fr0, tmap(i / 60)) for i in range(n)]
    rigs = [pose_rig(o, yaw0, cls == 'Assassin') for o in poses]
    trk = []
    for o in poses:
        d = rot(V(0, 1, 0), -yaw0) @ (np.array(o.get('pos', [0, 0, 0]), float) - p0); trk.append((d[0], d[2]))
    plan = footwork(rigs, trk, n)
    # the pelvis: soft knees (drop where a planted leg would be too straight), weight onto the standing foot,
    # and no body part through the floor (flips)
    drop, shx, shz, lift = np.zeros(n), np.zeros(n), np.zeros(n), np.zeros(n)
    for i, rg in enumerate(rigs):
        w = V(trk[i][0], 0, trk[i][1])
        for s in ('Left', 'Right'):
            mode, tgt, _, ph, gwi = plan[i][s]
            if mode == 'air':
                continue
            l = np.linalg.norm(JS[s + 'LowerLeg'] - JS[s + 'UpperLeg']) + np.linalg.norm(JS[s + 'Foot'] - JS[s + 'LowerLeg'])
            hip = rg.P[s + 'UpperLeg'] + w; d = tgt - hip; hz = math.hypot(d[0], d[2]); want = KNEE_MAX * l
            if np.linalg.norm(d) > want and hz < want:
                drop[i] = max(drop[i], -d[1] - math.sqrt(want * want - hz * hz))
            o = 'Right' if s == 'Left' else 'Left'
            if mode == 'step' and plan[i][o][0] == 'planted':
                v = plan[i][o][1] - (rg.P['LowerTorso'] + w); v[1] = 0
                if np.linalg.norm(v) > 1e-6:
                    v = unit(v) * min(1.0, np.linalg.norm(v)) * SHIFT * ph; shx[i] += v[0]; shz[i] += v[2]
        low = min(min(p[1] for p in rg.P.values()), (rg.P['Head'] + rg.W['Head'] @ (JS['Head'] * 0 + M @ V(0, 1.0, 0)))[1])
        lift[i] = max(0.0, 0.05 - low) if any(plan[i][s][0] == 'air' for s in ('Left', 'Right')) else 0.0
    from_max = lambda x, r: np.array([max(x[max(0, i - r):i + r + 1]) for i in range(len(x))])
    drop = smooth(from_max(drop, 4), 3); lift = smooth(from_max(lift, 4), 3); shx = smooth(shx, 3); shz = smooth(shz, 3)
    # any-body safety (Orel 4.12, "he walks in the air"): the heroes are the players' own avatars, so a crouch made by
    # lowering LowerTorso floats the feet on longer legs. While a foot stands, the pelvis stays within
    # [-DROP_CAP, 0] of its rest height (the knees bend only that much), blended by how grounded the feet are.
    fix = np.zeros(n)
    for i, rg in enumerate(rigs):
        g = max(plan[i][s][4] for s in ('Left', 'Right'))
        if g <= 0:
            continue
        y = rg.root[1] + lift[i] - drop[i]                    # the pelvis offset from rest this frame would have
        fix[i] = g * (min(0.0, max(-DROP_CAP, y)) - y)
    fix = smooth(fix, 2)
    feet_err = 0.0
    for i, rg in enumerate(rigs):
        rg.root = rg.root + V(shx[i], lift[i] - drop[i] + fix[i], shz[i]); rg.fk()
        w = V(trk[i][0], 0, trk[i][1])
        for s in ('Left', 'Right'):
            mode, tgt, yaw, _, gwi = plan[i][s]
            if gwi > 0:
                leg_ik(rg, s, tgt - w, yaw, gwi)
                if mode != 'air' and gwi >= 1:
                    feet_err = max(feet_err, np.linalg.norm(rg.P[s + 'Foot'] + w - tgt))
    if retime:                                   # later hits: their place on the new timeline
        inv = lambda h: min(range(n), key=lambda i: abs(tmap(i / 60) - h)) / 60
        hits = [round(w * 60) / 60 for w in tg] + [inv(h[0]) for h in mv['hits'][len(tg):]]
    else:
        hits = [round(h[0] * SLOW * 60) / 60 for h in mv['hits']]
    swing_w = None
    if SWING:
        rigs, swing_w = swing_arms(rigs, hits)
    Ts = [to_roblox(rg) for rg in rigs]
    Ts = upper_pass(Ts, hits)
    wind = windups(Ts, hits)
    if swing_w:
        wind = [round((sw if sw is not None else w) * 60) / 60 for sw, w in zip(swing_w, wind)]
    Ts = arm_pass(Ts, hits, wind)
    track = []
    for i, o in enumerate(poses):
        dr = M @ V(trk[i][0], 0, trk[i][1])
        track.append([round(i / 60, 4), round(dr[0], 4), round(dr[2], 4), bool(o.get('hide', False))])
    return dict(tmap=tmap, L=L, n=n, rigs=rigs, Ts=Ts, hits=hits, wind=wind, track=track, plan=plan, feet_err=feet_err,
                maxdrop=float(drop.max()), maxlift=float(lift.max()))


# Archer: the code releases the arrow on "Hit" (MAX 4.12), so Hit = the sample's release(t, ..) frames; the sample's
# HITS (arrival on the target) become "Impact" markers.
ARCHER_RELEASE = {'AR1': [.32, .68, 1.38], 'AR2': [1.25], 'AR3': [.4], 'AR4': [.32], 'AR5': [.48], 'AR6': [.45], 'AR7': [.7],
                  'AR8': [.4]}


def marker(name):
    return ('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
            '<string name="Value"></string></Properties></Item>' % (ref(), name))


# Orel 4.12 picked DANA's plan d (docs/concept/clip-hit-timing.md): the first Hit lands on the SERVER windup (a number:
# later hits keep the sample's own spacing; a list: every hit's time), the extra length goes after the hit.
# ('charge', w): split into <ID>_Charge (the sample up to the release, held at its end by the code) + <ID> (the
# release, hit at w). None / missing: not re-timed (natural pass only). Exceptions (cap +0.15, CD >= 15 s): AS7,
# AR8, MG8 use their new windups 0.45 / 0.45 / 0.50.
RELEASE_LEAD = 0.12      # the release clip starts this long (sample time) before the sample's first hit
PLAN_D = {
    'Assassin': {'AS1': [.10, .35, .60, .85], 'AS2': ('charge', .10), 'AS3': .10, 'AS4': .20, 'AS5': .18, 'AS6': .15,
                 'AS7': .45},
    'Warrior': {'WB': .15},
    'Archer': {'AR1': .15, 'AR2': ('charge', .10), 'AR3': .20, 'AR4': .25, 'AR5': .25, 'AR6': .20, 'AR7': .25,
               'AR8': .45},
    'Mage': {'MG1': .20, 'MG2': ('charge', .20), 'MG3': .25, 'MG4': ('charge', 0.0), 'MG5': .15, 'MG6': .25,
             'MG7': .30, 'MG8': .50},
    'Tank': {'TN1': .20, 'TN2': .15, 'TN3': None, 'TN4': ('charge', .15), 'TN5': .30, 'TN6': .35, 'TN7': .15,
             'TN8': .55},
}


# In game every class wears its RIGGED visual (ModelSwapConfig.HeroVisuals all on): the clip drives the visual's
# R15-named Bones, so the legs that must reach the floor are the visual's, not the avatar's (QUINN 4.12: the
# Stormguard Warrior floated; SwordFighterRig hip -> ankle is 2.53 studs, the avatar's 1.55). Each class is fitted to
# its own rig's rest bones (Studio dumps), the floor ANKLE_ABOVE * (leg / 2.53) under the ankles (Warrior measured 0.37).
RIG_FILES = {'Warrior': 'warrior/anims/kfs/rest_frames_SwordFighterRig.json', 'Tank': 'tank/anims/rest_frames_TankRig.json',
             'Archer': 'archer/anims/rest_frames_ArcherRig.json', 'Mage': 'mage/anims/rest_frames_MageRig.json',
             'Assassin': 'assassin/anims/rest_frames_AssassinRig.json'}
ANKLE_ABOVE = 0.37
ANKLE_BY = {'Tank': 0.57}      # QUINN in game 5.12: the Tank's standing ankle idles 0.57 over the floor      # QUINN in game 4.12: the Tank's boots dipped 0.13 below the floor at 0.34
VISUAL = os.environ.get('VISUAL', '1') == '1'


def set_rig(cls):
    """rebind the joint layout (JOINT / O_R / JS / ANKLE_H) to the class's visual rig"""
    global JOINT, O_R, JS, ANKLE_H
    path = os.path.join(HERE, '..', RIG_FILES.get(cls, ''))
    if not VISUAL or cls not in RIG_FILES or not os.path.exists(path):
        print(cls, 'rig: plain R15 (measured avatar)'); return
    bones = json.load(open(path, encoding='utf-8'))['bones']
    J = {b: V(*bones[b]['cf'][:3]) for b in ORDER if b in bones}
    if len(J) != len(ORDER):
        print(cls, 'rig: missing bones', set(ORDER) - set(J), '- plain R15'); return
    leg = np.linalg.norm(J['LeftFoot'] - J['LeftUpperLeg'])
    floor = min(J['LeftFoot'][1], J['RightFoot'][1]) - ANKLE_BY.get(cls, ANKLE_ABOVE * leg / 2.53)
    JOINT = J; O_R = V(0, floor, 0)
    global RREST
    RREST = {b: np.array(bones[b]['cf'][3:12], float).reshape(3, 3) for b in ORDER}
    JS = {b: M @ (JOINT[b] - O_R) for b in ORDER}
    ANKLE_H = float(JS['RightFoot'][1])
    print(cls, 'rig: %s  hip->ankle %.2f, ankle %.2f above the floor' % (os.path.basename(path), leg, ANKLE_H))


def convert(dump, cls, ids=None, retime=None, suffix='', plan_d=False):
    set_rig(cls)
    kfs = os.path.join(HERE, 'kfs'); rootd = os.path.join(HERE, 'root'); ren = os.path.join(HERE, 'renders')
    for d in (kfs, rootd, ren):
        os.makedirs(d, exist_ok=True)
    out = []
    for mid, mv in dump['moves'].items():
        if ids and mid not in ids:
            continue
        if 'error' in mv:
            print(mid, 'ERROR', mv['error']); continue
        src_imp = []
        if cls == 'Archer' and mid in ARCHER_RELEASE:
            src_imp = [h[0] for h in mv['hits']]
            mv = dict(mv, hits=[[r, 0] for r in ARCHER_RELEASE[mid]])
        jobs = [(mid, mv, retime)]
        if plan_d:
            spec = PLAN_D.get(cls, {}).get(mid)
            h0 = mv['hits'][0][0] if mv['hits'] else 0
            if isinstance(spec, tuple):                       # charge loop + release, as signed
                rs = max(0.0, h0 - RELEASE_LEAD); k = round(rs * 60)
                ch = dict(mv, frames=mv['frames'][:k + 1], L=k / 60, hits=[])
                rel = dict(mv, frames=mv['frames'][k:], L=mv['L'] - k / 60, hits=[[h[0] - k / 60] + list(h[1:]) for h in mv['hits']])
                w = max(1 / 60, spec[1]); rh0 = rel['hits'][0][0]
                jobs = [(mid + '_Charge', ch, None), (mid, rel, [w + (h[0] - rh0) for h in rel['hits']])]
                src_imp = [s - k / 60 for s in src_imp]
            elif isinstance(spec, list):
                jobs = [(mid, mv, spec)]
            elif isinstance(spec, (int, float)):
                jobs = [(mid, mv, [spec + (h[0] - h0) for h in mv['hits']])]
        for jid, jmv, jrt in jobs:
            jmv = dict(jmv, id=mid)
            convert_one(jid, jmv, jrt, cls, suffix, src_imp if jid == mid else [], dump, kfs, rootd, ren, out)
    return out


def convert_one(mid, mv, retime, cls, suffix, src_imp, dump, kfs, rootd, ren, out):
    if True:
        b = build(mv, cls, retime); name = '%s_%s%s' % (cls, mid, suffix); kf = []; worst = (0, 0, '')
        inv = lambda s: min(range(b['n']), key=lambda i: abs(b['tmap'](i / 60) - s)) / 60
        impacts = [round(inv(s) * 60) / 60 for s in src_imp]
        for i, T in enumerate(b['Ts']):
            t = i / 60
            if i:
                for bn in ORDER:
                    Mx = b['Ts'][i - 1][bn][:3, :3].T @ T[bn][:3, :3]
                    a = math.degrees(math.acos(max(-1, min(1, (np.trace(Mx) - 1) / 2))))
                    if a > worst[0]:
                        worst = (a, t, bn)
            mk = ''.join(marker('Windup') for w in b['wind'] if abs(w - t) < 1e-6) + ''.join(marker('Hit') for h in b['hits'] if abs(h - t) < 1e-6) + ''.join(marker('Impact') for h in impacts if abs(h - t) < 1e-6)
            kf.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                      '<float name="Time">%s</float></Properties>%s%s</Item>' % (ref(), f6(t), (pose_xml_visual(bone_space(T)) if RREST is not None else pose_xml('HumanoidRootPart', T)), mk))
        xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" '
               'referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">false</bool>'
               '<token name="Priority">2</token><float name="AuthoredHipHeight">2</float></Properties>%s</Item></roblox>'
               % (ref(), name, ''.join(kf)))
        open(os.path.join(kfs, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)
        # y (MAX / QUINN 4.12): the clip's own LowerTorso height offset from rest, per frame. The clip already applies
        # it (and the legs are solved to the floor for this class's rig); it is listed for the code's information.
        track = [list(r) + [round(float(b['Ts'][i]['LowerTorso'][1, 3]), 4)] for i, r in enumerate(b['track'])]
        json.dump({'clip': name, 'source': '%s.js pose(t, "%s") @ a110dbe, natural pass x%.2f' % (dump['cls'], dump['st'], SLOW),
                   'frame': 'studs from the start point, in the hero start facing: x = right, z = forward is -z; '
                            'y = the LowerTorso offset from rest that the clip itself applies (do NOT add it to the root too)',
                   'rig': RIG_FILES.get(cls, 'R15') if VISUAL else 'R15',
                   'hits': b['hits'], 'windups': b['wind'], 'impacts': impacts, 'columns': ['t', 'x', 'z', 'hide', 'y'], 'track': track},
                  open(os.path.join(rootd, name + '.json'), 'w'), indent=0)
        steps = sum(1 for i in range(1, b['n']) for s in ('Left', 'Right') if b['plan'][i][s][0] == 'step' and b['plan'][i - 1][s][0] != 'step')
        print('%s L %.2f | hits %s windups %s | steps %d, feet off target %.3f, pelvis drop max %.2f, flip lift max %.2f | max step %.1f deg @%.2f %s'
              % (name, b['L'], [round(h, 2) for h in b['hits']], [round(w, 2) for w in b['wind']], steps, b['feet_err'],
                 b['maxdrop'], b['maxlift'], worst[0], worst[1], worst[2]))
        strips(name, b['rigs'], b['L'], b['hits'], ren, track=b['track'])
        out.append(name)
    return out


def strips(name, rigs, L, hits, ren, n=10, track=None):
    import cv2
    Hh, Ww = 300, 190; rows = []
    ts = sorted(set([round(L * i / (n - 1), 3) for i in range(n - len(hits))] + hits))
    for view in ('front', 'side'):
        row = []
        for t in ts:
            rg = rigs[min(len(rigs) - 1, round(t * 60))]
            P = {b: M @ rg.P[b] for b in ORDER}; W = {b: M @ rg.W[b] @ M for b in ORDER}
            img = np.full((Hh, Ww, 3), 235, np.uint8); sc = 30
            pt = lambda p: (int(Ww / 2 + (-p[0] if view == 'front' else -p[2]) * sc), int(Hh - 40 - p[1] * sc))
            cv2.line(img, (0, Hh - 40), (Ww, Hh - 40), (150, 150, 150), 1)
            for b in ORDER:
                col = (200, 90, 40) if 'Left' in b else ((40, 60, 200) if 'Right' in b else (40, 40, 40))
                if PARENT[b]:
                    cv2.line(img, pt(P[PARENT[b]]), pt(P[b]), col, 3)
                if b in TIPS:
                    tip = P[b] + W[b] @ (TIPS[b] - JOINT[b])
                    cv2.line(img, pt(P[b]), pt(tip), col, 3)
                    if b == 'Head':
                        cv2.circle(img, pt(P[b] + W[b] @ V(0, 0.5, 0)), 13, (40, 40, 40), 2)
            cv2.putText(img, '%s %.2f%s' % (view, t, ' HIT' if any(abs(t - h) < 1e-3 for h in hits) else ''), (5, 15),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 0, 200) if any(abs(t - h) < 1e-3 for h in hits) else (0, 0, 0), 1)
            row.append(img)
        rows.append(np.hstack(row))
    cv2.imwrite(os.path.join(ren, 'strip_%s.jpg' % name), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 85])


if __name__ == '__main__':
    dump = json.load(open(sys.argv[1], encoding='utf-8'))
    ids = sys.argv[3].split(',') if len(sys.argv) > 3 else None
    rt = float(os.environ['RETIME']) if os.environ.get('RETIME') else None     # plan d: first Hit at this server windup
    print(convert(dump, sys.argv[2], ids, rt, os.environ.get('SUFFIX', ''), os.environ.get('PLAN_D') == '1'))

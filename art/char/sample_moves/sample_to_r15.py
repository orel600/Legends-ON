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
JOINT = {'LowerTorso': V(0, -0.8, 0), 'UpperTorso': V(0, -0.6, 0), 'Head': V(0, 1.0, 0),
         'RightUpperArm': V(1.0, 0.76, 0), 'RightLowerArm': V(1.5, -0.06, 0), 'RightHand': V(1.5, -0.95, 0),
         'LeftUpperArm': V(-1.0, 0.76, 0), 'LeftLowerArm': V(-1.5, -0.06, 0), 'LeftHand': V(-1.5, -0.95, 0),
         'RightUpperLeg': V(0.5, -1.0, 0), 'RightLowerLeg': V(0.5, -1.92, 0), 'RightFoot': V(0.5, -2.85, 0),
         'LeftUpperLeg': V(-0.5, -1.0, 0), 'LeftLowerLeg': V(-0.5, -1.92, 0), 'LeftFoot': V(-0.5, -2.85, 0)}
TIPS = {'Head': V(0, 2.0, 0), 'RightHand': V(1.5, -1.25, 0), 'LeftHand': V(-1.5, -1.25, 0),
        'RightFoot': V(0.5, -3.0, -0.3), 'LeftFoot': V(-0.5, -3.0, -0.3)}     # for the strips only
PARENT = {'LowerTorso': None, 'UpperTorso': 'LowerTorso', 'Head': 'UpperTorso',
          'RightUpperArm': 'UpperTorso', 'RightLowerArm': 'RightUpperArm', 'RightHand': 'RightLowerArm',
          'LeftUpperArm': 'UpperTorso', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
          'RightUpperLeg': 'LowerTorso', 'RightLowerLeg': 'RightUpperLeg', 'RightFoot': 'RightLowerLeg',
          'LeftUpperLeg': 'LowerTorso', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg'}
ORDER = list(PARENT)
O_R = V(0, -3.0, 0)                                         # the feet point under the HumanoidRootPart (Roblox)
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


def pose_rig(o, yaw0, blades=False):
    o = {**DEF, **o}
    R0 = rot(V(0, 1, 0), o['yaw'] - yaw0) @ rot(V(1, 0, 0), o.get('pitch') or 0) @ rot(V(0, 0, 1), o.get('spinRoll') or 0)
    drop = -o['crouch'] * H * .13
    rig = Rig(R0, V(0, o['pos'][1] + drop, 0))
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


def pose_xml(name, T):
    kids = ''.join(pose_xml(c, T) for c in ORDER if PARENT[c] == (None if name == 'HumanoidRootPart' else name))
    A = T.get(name, np.eye(4))
    return ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>%s</Item>'
            % (ref(), name, cfxml(A), 0 if name == 'HumanoidRootPart' else 1, kids))


def convert(dump, cls, ids=None):
    kfs = os.path.join(HERE, 'kfs'); rootd = os.path.join(HERE, 'root'); ren = os.path.join(HERE, 'renders')
    for d in (kfs, rootd, ren):
        os.makedirs(d, exist_ok=True)
    out = []
    for mid, mv in dump['moves'].items():
        if ids and mid not in ids:
            continue
        if 'error' in mv:
            print(mid, 'ERROR', mv['error']); continue
        fr = mv['frames']; yaw0 = fr[0].get('yaw', 0) or 0; p0 = np.array(fr[0].get('pos', [0, 0, 0]), float)
        hits = [round(h[0] * 60) / 60 for h in mv['hits']]
        name = '%s_%s' % (cls, mid); kf = []; track = []; rigs = []; prevT = None; worst = (0, 0, '')
        for i, o in enumerate(fr):
            t = i / 60; rig = pose_rig(o, yaw0, cls == 'Assassin'); rigs.append(rig); T = to_roblox(rig)
            if prevT is not None:
                for b in ORDER:
                    Mx = prevT[b][:3, :3].T @ T[b][:3, :3]
                    a = math.degrees(math.acos(max(-1, min(1, (np.trace(Mx) - 1) / 2))))
                    if a > worst[0]:
                        worst = (a, t, b)
            prevT = T
            mk = ''.join('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">Hit</string>'
                         '<string name="Value"></string></Properties></Item>' % ref() for h in hits if abs(h - t) < 1e-6)
            kf.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                      '<float name="Time">%s</float></Properties>%s%s</Item>' % (ref(), f6(t), pose_xml('HumanoidRootPart', T), mk))
            d = np.array(o.get('pos', [0, 0, 0]), float) - p0
            dl = rot(V(0, 1, 0), -yaw0) @ d                     # into the start facing (sample hero frame)
            dr = M @ dl
            track.append([round(t, 4), round(dr[0], 4), round(dr[2], 4), bool(o.get('hide', False))])
        xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" '
               'referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">false</bool>'
               '<token name="Priority">2</token><float name="AuthoredHipHeight">2</float></Properties>%s</Item></roblox>'
               % (ref(), name, ''.join(kf)))
        open(os.path.join(kfs, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)
        json.dump({'clip': name, 'source': '%s.js pose(t, "%s") @ a110dbe' % (dump['cls'], dump['st']),
                   'frame': 'studs from the start point, in the hero start facing: x = right, z = forward is -z',
                   'hits': hits, 'columns': ['t', 'x', 'z', 'hide'], 'track': track},
                  open(os.path.join(rootd, name + '.json'), 'w'), indent=0)
        moved = max(math.hypot(r[1], r[2]) for r in track)
        lowest = min(min((M @ rg.P[f])[1] for f in ('LeftFoot', 'RightFoot')) for rg in rigs)
        print('%s keys %d L %.2f hits %s | max step %.1f deg/60th @%.2f %s | root path max %.1f studs | hidden %s'
              % (name, len(fr), mv['L'], hits, worst[0], worst[1], worst[2], moved, any(r[3] for r in track)))
        strips(name, rigs, mv['L'], hits, ren)
        out.append(name)
    return out


def strips(name, rigs, L, hits, ren, n=10):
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
    print(convert(dump, sys.argv[2], ids))

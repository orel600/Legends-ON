"""Hero gather clips for Nir (ARI, 4.12.2026): GatherChopL, GatherChopR, GatherMine on the STANDARD R15 rig.

One clip fits every plain R15 hero: Motor6D names, poses = Motor6D.Transform. The rig is the default R15 block
layout with every C0 / C1 axis-aligned, so a joint's Transform rotation = parent total^-1 * child total
(HumanoidRootPart center at the origin, facing -Z, its right = +X; the joint positions are the default block rig's,
close enough for any R15 body; the clip is rotations plus a small LowerTorso offset).

The tool: as GatherFx welds it (src/client/GatherFx.luau holdInHand): tool space = RightGripAttachment * (0, -0.5, 0);
the handle runs +Y (= the hand's -Z, forward when the arm hangs), the striking side faces tool -Z (= the hand's -Y).
The axe head centre is 2.5 studs up the handle from the grip, the pick bar 2.8 with its points 1.35 to either side.
So the right hand is welded 0.5 from the handle's end: the left hand closes on the handle next to it (chops) or up
near the head (mine), placed by the same two-bone IK.

Built per frame (30 keys / s plus the impact and hold frames): the tool's swing angle and the grip point follow
eased curves; the arms reach them by two-bone IK (elbows out and down), the legs keep the feet planted by IK while
LowerTorso drops and slides back, the head keeps looking at the target. Every key is written with Cubic InOut easing;
the motion's own easing is in how the keys are spaced. The last key equals the first, so swings chain.
Usage: python art/char/gather/gather_clips.py   (tools-lab venv: numpy + cv2)"""
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
V = lambda *a: np.array(a, float)

# ------------------------------------------------------------------ rest rig (HRP-relative joint pivots)
JOINT = {'LowerTorso': V(0, -0.8, 0), 'UpperTorso': V(0, -0.6, 0), 'Head': V(0, 1.0, 0),
         'RightUpperArm': V(1.0, 0.76, 0), 'RightLowerArm': V(1.5, -0.06, 0), 'RightHand': V(1.5, -0.95, 0),
         'LeftUpperArm': V(-1.0, 0.76, 0), 'LeftLowerArm': V(-1.5, -0.06, 0), 'LeftHand': V(-1.5, -0.95, 0),
         'RightUpperLeg': V(0.5, -1.0, 0), 'RightLowerLeg': V(0.5, -1.92, 0), 'RightFoot': V(0.5, -2.85, 0),
         'LeftUpperLeg': V(-0.5, -1.0, 0), 'LeftLowerLeg': V(-0.5, -1.92, 0), 'LeftFoot': V(-0.5, -2.85, 0)}
PARENT = {'LowerTorso': 'HumanoidRootPart', 'UpperTorso': 'LowerTorso', 'Head': 'UpperTorso',
          'RightUpperArm': 'UpperTorso', 'RightLowerArm': 'RightUpperArm', 'RightHand': 'RightLowerArm',
          'LeftUpperArm': 'UpperTorso', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
          'RightUpperLeg': 'LowerTorso', 'RightLowerLeg': 'RightUpperLeg', 'RightFoot': 'RightLowerLeg',
          'LeftUpperLeg': 'LowerTorso', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg'}
ORDER = list(PARENT)
GRIP = V(0, -0.27, 0)          # Right/LeftGripAttachment from the wrist pivot, hand space
HEAD_EYE = V(0, 0.5, -0.3)
GROUND = -3.0


def rot(axis, deg):
    axis = np.asarray(axis, float); axis = axis / np.linalg.norm(axis)
    a = math.radians(deg); c, s = math.cos(a), math.sin(a); x, y, z = axis
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def body_rot(x=0, y=0, z=0):
    """+x tips the top back, +y yaws to its left, +z rolls the top to its left"""
    return rot((1, 0, 0), x) @ rot((0, 1, 0), y) @ rot((0, 0, 1), z)


def unit(v):
    return v / np.linalg.norm(v)


def frame_map(a0, f0, a1, f1):
    """rotation taking the orthonormal frame (a0, f0) to (a1, f1)"""
    def basis(a, f):
        a = unit(a); f = unit(f - np.dot(f, a) * a); return np.column_stack([a, f, np.cross(a, f)])
    return basis(a1, f1) @ basis(a0, f0).T


def two_bone(root, target, l1, l2, pole):
    """joint position of a two-bone chain reaching for target (clamped), bending toward pole"""
    d = target - root; dist = min(np.linalg.norm(d), (l1 + l2) * 0.999); dn = unit(d)
    a = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist); a = max(-1.0, min(1.0, a))
    p = unit(pole - np.dot(pole, dn) * dn)
    mid = root + dn * (l1 * a) + p * (l1 * math.sqrt(1 - a * a))
    return mid, root + dn * dist


def limb(upper, lower, end, root_pos, target, pole, fold0):
    """totals of a two-bone limb: upper / lower part rotations from where the joints must go.
    fold0 = the rest direction the lower bone folds toward (forward for arms, back for legs)"""
    a0 = unit(JOINT[lower] - JOINT[upper]); b0 = unit(JOINT[end] - JOINT[lower])
    l1 = np.linalg.norm(JOINT[lower] - JOINT[upper]); l2 = np.linalg.norm(JOINT[end] - JOINT[lower])
    mid, endp = two_bone(root_pos, target, l1, l2, pole)
    a1 = unit(mid - root_pos); b1 = unit(endp - mid)
    fold1 = -(pole - np.dot(pole, a1) * a1)                  # the lower bone folds away from the pole (stable)
    Ru = frame_map(a0, fold0, a1, fold1)
    # the lower bone: the upper's frame, then the hinge turn that takes the (turned) rest lower direction to b1
    b_after = Ru @ b0
    hinge = np.cross(b_after, b1)
    Rl = Ru if np.linalg.norm(hinge) < 1e-6 else rot(hinge, math.degrees(math.acos(max(-1, min(1, np.dot(b_after, b1)))))) @ Ru
    return Ru, Rl, mid, endp


def hand_rot(u, v):
    """hand total: its -Z along the handle (u, grip -> head), its -Y toward the striking side (v)"""
    z = -unit(u); y = -unit(v - np.dot(v, u) * u); x = np.cross(y, z)
    return np.column_stack([x, y, z])


def look_rot(fwd):
    """a total turn whose -Z looks along fwd, upright"""
    z = -unit(fwd); x = unit(np.cross(V(0, 1, 0), z)); y = np.cross(z, x)
    return np.column_stack([x, y, z])


# ------------------------------------------------------------------ one frame of a swing
def solve(s):
    """s: dict(root=(dx,dy,dz), pelvis=(x,y,z), waist=(x,y,z), grip=pos, u=handle dir, v=striking side,
    left=handle offset of the left grip along u, feet=(Lpos, Rpos), look=world point)
    -> totals R, joint positions P (both per part)"""
    R, P = {}, {}
    R['HumanoidRootPart'] = np.eye(3); P['HumanoidRootPart'] = V(0, 0, 0)
    R['LowerTorso'] = body_rot(*s['pelvis']); P['LowerTorso'] = JOINT['LowerTorso'] + V(*s['root'])
    def child_pos(name):
        par = PARENT[name]; return P[par] + R[par] @ (JOINT[name] - JOINT[par])
    P['UpperTorso'] = child_pos('UpperTorso'); R['UpperTorso'] = R['LowerTorso'] @ body_rot(*s['waist'])
    P['Head'] = child_pos('Head')
    R['Head'] = look_rot(s['look'] - (P['Head'] + R['UpperTorso'] @ HEAD_EYE))
    u = unit(s['u']); v = s['v']
    for side, grip in (('Right', s['grip']), ('Left', s['grip'] + s['left'] * u)):
        up, lo, hd = side + 'UpperArm', side + 'LowerArm', side + 'Hand'
        P[up] = child_pos(up)
        Rh = hand_rot(u, v)
        wrist = grip - Rh @ GRIP
        sx = 1 if side == 'Right' else -1
        pole = R['UpperTorso'] @ V(sx * 1.0, -0.9, -0.1)          # elbows out and down
        Ru, Rl, mid, endp = limb(up, lo, hd, P[up], wrist, pole, V(0, 0, -1))
        R[up], R[lo], R[hd] = Ru, Rl, Rh
        P[lo], P[hd] = mid, endp
    for side, foot in (('Left', s['feet'][0]), ('Right', s['feet'][1])):
        up, lo, ft = side + 'UpperLeg', side + 'LowerLeg', side + 'Foot'
        P[up] = child_pos(up)
        Ru, Rl, mid, endp = limb(up, lo, ft, P[up], foot, V(0, 0, -1), V(0, 0, 1))
        R[up], R[lo] = Ru, Rl; P[lo], P[ft] = mid, endp
        R[ft] = body_rot(y=s.get('foot_yaw', {}).get(side, 0))
    return R, P


def transforms(R, s):
    """Motor6D.Transform per part: parent total^-1 * child total (+ the LowerTorso offset)"""
    T = {}
    for b in ORDER:
        M = np.eye(4); M[:3, :3] = R[PARENT[b]].T @ R[b]
        if b == 'LowerTorso':
            M[:3, 3] = V(*s['root'])
        T[b] = M
    return T


# ------------------------------------------------------------------ swing curves
def smooth(f):
    return f * f * (3 - 2 * f)


EASE = {'s': smooth, 'in': lambda f: f ** 2.4, 'out': lambda f: 1 - (1 - f) ** 2.2, 'lin': lambda f: f}


def lerp(a, b, f):
    if isinstance(a, tuple):
        return tuple(x + (y - x) * f for x, y in zip(a, b))
    return a + (b - a) * f


def sample(keys, t):
    """keys: [(t, dict, ease_into)] -> the dict at t (numbers, tuples and arrays interpolate)"""
    for (t0, k0, _), (t1, k1, e) in zip(keys, keys[1:]):
        if t0 - 1e-9 <= t <= t1 + 1e-9:
            f = EASE[e](min(1.0, max(0.0, (t - t0) / (t1 - t0))))
            return {k: lerp(k0[k], k1[k], f) if not isinstance(k0[k], (str, dict)) else k0[k] for k in k0}
    return dict(keys[-1][1])


def swing_state(clip, t):
    k = sample(clip['keys'], t)
    F = unit(clip['F']); S = unit(clip['S'] - np.dot(clip['S'], F) * F)
    if 'tilt' in k:                                           # the swing plane turns about F (chops: 0 = vertical)
        S = rot(F, clip['side'] * k['tilt']) @ S
    th = math.radians(k['theta'])
    u = math.cos(th) * F + math.sin(th) * S
    v = math.sin(th) * F - math.cos(th) * S                   # the head's leading side (toward the impact)
    grip = clip['pivot'] + V(*k['grip'])
    return dict(root=k['root'], pelvis=k['pelvis'], waist=k['waist'], grip=grip, u=u, v=v, left=k['left'],
                feet=clip['feet'], look=clip['look'], foot_yaw=clip.get('foot_yaw', {}))


def tool_points(clip, s):
    u = unit(s['u']); v = unit(s['v'] - np.dot(s['v'], u) * u)
    end = s['grip'] - 0.7 * u
    if clip['kind'] == 'axe':
        head = s['grip'] + 2.5 * u
        return end, head, head + 0.55 * v                       # the blade edge leads
    head = s['grip'] + 2.8 * u
    return end, head, head + 1.3 * v                            # the pick point leads


# ------------------------------------------------------------------ the clips
FWD, UP, RIGHT = V(0, 0, -1), V(0, 1, 0), V(1, 0, 0)


def chop(side):
    """side = -1: from its upper LEFT (ChopL), +1: from its upper right (ChopR). The axe comes down a plane tilted
    45 deg; the cut lands at chest height on the trunk in front (a V notch when the game alternates them)."""
    S = UP                                                     # tilted per key: 0 = straight overhead, 45 = the cut
    lean = side * 6                                            # the body leans with the swing a little
    ready = dict(theta=70, tilt=22, grip=(side * 0.12, 0.35, -0.6), left=-0.42, root=(0, -0.12, 0.12),
                 pelvis=(-4, -side * 4, 0), waist=(-2, -side * 3, 0))
    wind = dict(theta=128, tilt=0, grip=(0.0, 1.75, 0.15), left=-0.42, root=(0, -0.02, 0.05),
                pelvis=(4, 0, 0), waist=(10, side * 2, 0))
    pre = dict(theta=95, tilt=25, grip=(side * 0.1, 1.2, -0.45), left=-0.42, root=(0, -0.2, 0.2),
               pelvis=(-6, 0, 0), waist=(-4, -side * 2, 0))
    hit = dict(theta=8, tilt=45, grip=(-side * 0.05, -0.15, -1.05), left=-0.42, root=(0, -0.42, 0.4),
               pelvis=(-16, -side * 6, 0), waist=(-14, -side * 6, lean * 0.5))
    recoil = dict(hit, theta=20, grip=(-side * 0.04, -0.06, -0.98), root=(0, -0.38, 0.37))
    keys = [(0.0, ready, 's'), (0.2, wind, 'out'), (0.24, pre, 'in'), (0.28, hit, 'in'), (0.305, recoil, 'out'),
            (0.33, dict(hit, theta=14, grip=(-side * 0.05, -0.1, -1.02), root=(0, -0.4, 0.39)), 's'),
            (0.45, ready, 's')]
    return dict(kind='axe', side=side, F=FWD, S=S, pivot=V(0, 0.6, -0.4), keys=keys, hit=0.28, look=V(0, 0.6, -3.4),
                feet=(V(-0.6, -2.85, 0.05), V(0.6, -2.85, 0.05)))


def mine():
    """pickaxe into a rock face at knee-waist height: left foot forward, hinge at the hips with a straight back,
    a big overhead lift with the chest open, then a straight drive down"""
    S = UP
    F = unit(V(0, -0.15, -1))
    ready = dict(theta=40, grip=(0.3, -0.2, -0.55), left=0.7, root=(0, -0.3, 0.3), pelvis=(-24, 0, 0), waist=(-4, 0, 0))
    lift = dict(theta=140, grip=(0.0, 1.7, 0.3), left=0.2, root=(0, -0.1, 0.1), pelvis=(2, 0, 0), waist=(12, 0, 0))
    drive = dict(theta=80, grip=(0.05, 0.75, -0.6), left=0.45, root=(0, -0.38, 0.35), pelvis=(-22, 0, 0),
                 waist=(-4, 0, 0))
    hit = dict(theta=-12, grip=(0.0, -0.3, -0.85), left=0.7, root=(0, -0.55, 0.5), pelvis=(-40, 0, 0),
               waist=(-6, 0, 0))
    bounce = dict(hit, theta=2, grip=(0.1, -0.27, -0.92), root=(0, -0.52, 0.48))
    keys = [(0.0, ready, 's'), (0.2, lift, 'out'), (0.245, drive, 'in'), (0.28, hit, 'in'), (0.305, bounce, 'out'),
            (0.33, dict(hit, theta=-6, grip=(0.1, -0.31, -0.94), root=(0, -0.54, 0.49)), 's'), (0.45, ready, 's')]
    return dict(kind='pick', side=1, F=F, S=S, pivot=V(0, 0.6, -0.4), keys=keys, hit=0.28, look=V(0, -1.4, -3.2),
                feet=(V(-0.55, -2.85, -0.6), V(0.6, -2.85, 0.55)), foot_yaw={'Right': -25})


CLIPS = {'GatherChopL': chop(-1), 'GatherChopR': chop(1), 'GatherMine': mine()}
LENGTH = 0.45


def times(clip):
    ts = set(round(i / 30, 6) for i in range(int(LENGTH * 30) + 1)) | {LENGTH}
    ts |= {round(k[0], 6) for k in clip['keys']}
    return sorted(ts)


# ------------------------------------------------------------------ export
def f6(x):
    return ('%.6f' % x).rstrip('0').rstrip('.') if abs(x) > 1e-9 else '0'


REF = [0]


def ref():
    REF[0] += 1; return 'RBX%08X' % REF[0]


def cfxml(M):
    keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    vals = [M[0, 3], M[1, 3], M[2, 3]] + [M[i, j] for i in range(3) for j in range(3)]
    return '<CoordinateFrame name="CFrame">' + ''.join('<%s>%s</%s>' % (k, f6(x), k) for k, x in zip(keys, vals)) + '</CoordinateFrame>'


def pose_xml(name, T):
    kids = ''.join(pose_xml(c, T) for c in ORDER if PARENT[c] == name)
    M = T.get(name, np.eye(4))
    # Cubic (3), InOut (2): every key eased
    return ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">%d</float>'
            '<token name="EasingStyle">3</token><token name="EasingDirection">2</token></Properties>%s</Item>'
            % (ref(), name, cfxml(M), 0 if name == 'HumanoidRootPart' else 1, kids))


def export(name, clip, out_dir):
    kf = []
    for t in times(clip):
        s = swing_state(clip, t); R, _ = solve(s); T = transforms(R, s)
        mk = ('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">Hit</string>'
              '<string name="Value"></string></Properties></Item>' % ref()) if abs(t - clip['hit']) < 1e-6 else ''
        kf.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                  '<float name="Time">%s</float></Properties>%s%s</Item>' % (ref(), f6(t), pose_xml('HumanoidRootPart', T), mk))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" '
           'referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">false</bool>'
           '<token name="Priority">2</token><float name="AuthoredHipHeight">2</float></Properties>%s</Item></roblox>'
           % (ref(), name, ''.join(kf)))
    open(os.path.join(out_dir, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)


# ------------------------------------------------------------------ checks + strips
def fk_check(R, s):
    """rebuild the joint positions from the exported Transforms (the game's own chain) and return the grips"""
    T = transforms(R, s); Rw = {'HumanoidRootPart': np.eye(3)}; Pw = {'HumanoidRootPart': V(0, 0, 0)}
    for b in ORDER:
        par = PARENT[b]
        base = JOINT[b] - (JOINT[par] if par != 'HumanoidRootPart' else V(0, 0, 0))
        Pw[b] = Pw[par] + Rw[par] @ base + (Rw[par] @ T[b][:3, 3] if b == 'LowerTorso' else 0)
        Rw[b] = Rw[par] @ T[b][:3, :3]
    return {sd: Pw[sd + 'Hand'] + Rw[sd + 'Hand'] @ GRIP for sd in ('Right', 'Left')}, Pw


def stats(name, clip):
    worst_grip = 0; worst_step = (0, 0, ''); prev = None; feet = 0
    for t in times(clip):
        s = swing_state(clip, t); R, P = solve(s)
        grips, Pw = fk_check(R, s)
        worst_grip = max(worst_grip, np.linalg.norm(grips['Right'] - s['grip']),
                         np.linalg.norm(grips['Left'] - (s['grip'] + s['left'] * unit(s['u']))))
        feet = max(feet, max(np.linalg.norm(Pw[sd + 'Foot'] - f) for sd, f in zip(('Left', 'Right'), s['feet'])))
        T = transforms(R, s)
        if prev is not None:
            for b in ORDER:
                M = prev[b][:3, :3].T @ T[b][:3, :3]
                a = math.degrees(math.acos(max(-1, min(1, (np.trace(M) - 1) / 2))))
                if a > worst_step[0]:
                    worst_step = (a, t, b)
        prev = T
    s0 = swing_state(clip, 0); sh = swing_state(clip, clip['hit'])
    _, head0, pt = tool_points(clip, sh)
    print('%s keys %d | hands off their grip (max) %.3f studs | feet off their marks %.3f | max step %.1f deg @%.3f %s'
          ' | tool %s at the Hit: (%.2f, %.2f, %.2f)' % (name, len(times(clip)), worst_grip, feet, worst_step[0],
                                                         worst_step[1], worst_step[2], 'edge' if clip['kind'] == 'axe' else 'point', *pt))


def strips(name, clip, out_dir, samples):
    import cv2
    H, W = 320, 230; rows = []
    for view in ('front', 'side'):
        row = []
        for t in samples:
            s = swing_state(clip, t); R, P = solve(s); grips, Pw = fk_check(R, s)
            img = np.full((H, W, 3), 235, np.uint8)
            sc = 38
            pt = lambda p: (int(W / 2 + (-p[0] if view == 'front' else -p[2] - 1.0) * sc), int(H - 18 - (p[1] - GROUND) * sc))
            cv2.line(img, (0, H - 18), (W, H - 18), (150, 150, 150), 1)
            for b in ORDER:
                par = PARENT[b]
                if par == 'HumanoidRootPart':
                    continue
                col = (200, 90, 40) if 'Left' in b else ((40, 60, 200) if 'Right' in b else (40, 40, 40))
                cv2.line(img, pt(Pw[par]), pt(Pw[b]), col, 3)
            for sd in ('Right', 'Left'):
                cv2.line(img, pt(Pw[sd + 'Hand']), pt(grips[sd]), (40, 40, 40), 2)
            end, head, lead = tool_points(clip, s)
            cv2.line(img, pt(end), pt(head), (30, 120, 160), 3)
            cv2.line(img, pt(head), pt(lead), (20, 20, 20), 4)
            hp = Pw['Head'] + R['Head'] @ V(0, 0.5, 0)
            cv2.circle(img, pt(hp), 16, (40, 40, 40), 2)
            cv2.putText(img, '%s %.3fs' % (view, t), (6, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (0, 0, 0), 1)
            row.append(img)
        rows.append(np.hstack(row))
    cv2.imwrite(os.path.join(out_dir, 'strip_%s.jpg' % name), np.vstack(rows), [cv2.IMWRITE_JPEG_QUALITY, 88])


if __name__ == '__main__':
    out = os.path.join(HERE, 'kfs'); ren = os.path.join(HERE, 'renders')
    os.makedirs(out, exist_ok=True); os.makedirs(ren, exist_ok=True)
    for name, clip in CLIPS.items():
        export(name, clip, out)
        stats(name, clip)
        strips(name, clip, ren, [0, 0.1, 0.2, 0.24, 0.28, 0.305, 0.33, 0.39, 0.45])

"""Gnarlhorn Walk + Roar clips, authored for ORELS place (ARI, 2.12.2026, MAX): Nir's GnarlhornWalk / GnarlhornRoar
are owned by his account and do not play in Orel's place, so these replace them. Local only, nothing uploaded.

Rig = rig_dump.json (read-only Studio dump of ServerStorage.Models.Creatures.Gnarlhorn: one MeshPart "char1",
23 Bones Hips -> Spine02 -> Spine01 -> Spine -> neck -> Head / shoulders / arms, Hips -> legs; faces -Z, right = +X).
No Blender needed: poses are rotations about the BODY axes (X = its right, Y = up, Z = back), applied per bone as
FK-relative rotations; each becomes Bone.Transform = Rrest^-1 * R * Rrest (Rrest = the bone's rest world rotation;
the model pivot is identity, so body = world at rest). Exported as KeyframeSequences with the root pose named
"Armature" (WildEliteConfig ClipRootName: BossAnimator renames it to the model's root part), 30 keys / s.
Sign guide (body axes; its LEFT is -X): +X rotation swings a down-pointing limb FORWARD and tips the spine BACK; +Y yaws to its
LEFT; +Z rolls the top to its LEFT; a left arm raises sideways with -Z, a right arm with +Z.
Usage: python art/creatures/gnarlhorn/gnarlhorn_clips.py   (tools-lab venv: numpy + cv2 for the strips)"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
FPS = 30
DUMP = json.load(open(os.path.join(HERE, 'rig_dump.json'), encoding='utf-8'))
BONES = [it for it in DUMP['items'] if it['c'] == 'Bone' and it['n'] != 'headfront']
PARENT = {b['n']: (b['p'] if b['pc'] == 'Bone' else None) for b in BONES}
LOCAL = {b['n']: b['cf'] for b in BONES}
WORLD = {b['n']: b['w'] for b in BONES}
ORDER = [b['n'] for b in BONES]                       # dump order is parents-first


def mat(c):
    M = np.eye(4); M[:3, 3] = c[:3]; M[:3, :3] = np.array(c[3:]).reshape(3, 3); return M


def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a); x, y, z = axis
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


AX = {'x': (1, 0, 0), 'y': (0, 1, 0), 'z': (0, 0, 1)}


def body_rot(spec):
    """spec = (x, y, z) degrees about the body axes, applied z then y then x (roll, yaw, pitch)"""
    x, y, z = spec
    return rot(AX['x'], x) @ rot(AX['y'], y) @ rot(AX['z'], z)


def transform(bone, spec):
    Rw = mat(WORLD[bone])[:3, :3]
    return Rw.T @ body_rot(spec) @ Rw


def mirror(pose):
    """Left <-> Right, yaw and roll change sign"""
    out = {}
    for k, v in pose.items():
        if k == 'HipsY':
            out[k] = v; continue
        n = k.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')
        out[n] = (v[0], -v[1], -v[2])
    return out


# ------------------------------------------------------------------ poses: bone -> (x, y, z) degrees; HipsY = bob
# The rig rests in an A-pose (arms ~35 deg out): poses that walk or stand drop the arms to the sides (DROP).
DROP = 35
BASE = {'Spine02': (-4, 0, 0), 'Spine': (-5, 0, 0), 'Head': (6, 0, 0), 'LeftArm': (0, 0, DROP), 'RightArm': (0, 0, -DROP),
        'LeftForeArm': (14, 0, 0), 'RightForeArm': (14, 0, 0)}          # heavy brute: hunched, arms soft


def P(**kw):
    p = dict(BASE)
    for k, v in kw.items():
        p[k] = v
    return p


# WALK (loop 1.2 s; the game plays it at 0.65 = 1.85 s per cycle): a heavy, rolling stomp.
CONTACT_L = P(LeftUpLeg=(28, 0, 0), LeftLeg=(-8, 0, 0), LeftFoot=(-10, 0, 0),
              RightUpLeg=(-20, 0, 0), RightLeg=(-22, 0, 0), RightFoot=(18, 0, 0),
              Hips=(0, -9, 3), Spine=(-5, 14, -2), LeftArm=(-22, 0, DROP), RightArm=(24, 0, -DROP),
              Head=(6, -6, 0), HipsY=-0.012)
PASS_R = P(LeftUpLeg=(2, 0, 0), LeftLeg=(-4, 0, 0), RightUpLeg=(12, 0, 0), RightLeg=(-52, 0, 0), RightFoot=(20, 0, 0),
           Hips=(0, -2, -5), Spine=(-5, 3, 4), LeftArm=(-4, 0, DROP), RightArm=(6, 0, -DROP), HipsY=0.018)
WALK = [(0.0, CONTACT_L), (0.3, PASS_R), (0.6, mirror(CONTACT_L)), (0.9, mirror(PASS_R)), (1.2, CONTACT_L)]

# ROAR (2.0 s): gathers into a crouch, rears back with arms flung wide and the head thrown up, a shaking hold,
# then it comes forward and settles.
CROUCH = P(Spine02=(-14, 0, 0), Spine=(-18, 0, 0), Head=(-12, 0, 0),
           LeftUpLeg=(22, 0, 0), RightUpLeg=(22, 0, 0), LeftLeg=(-38, 0, 0), RightLeg=(-38, 0, 0),
           LeftFoot=(16, 0, 0), RightFoot=(16, 0, 0),
           LeftArm=(28, 0, DROP + 14), RightArm=(28, 0, -DROP - 14), LeftForeArm=(40, 0, 0), RightForeArm=(40, 0, 0), HipsY=-0.05)
REAR = P(Spine02=(10, 0, 0), Spine=(16, 0, 0), neck=(10, 0, 0), Head=(26, 0, 0),
         LeftUpLeg=(6, 0, 0), RightUpLeg=(6, 0, 0), LeftLeg=(-10, 0, 0), RightLeg=(-10, 0, 0),
         LeftArm=(8, 0, -62), RightArm=(8, 0, 62), LeftForeArm=(-10, 0, -20), RightForeArm=(-10, 0, 20),
         LeftHand=(0, 0, -15), RightHand=(0, 0, 15), HipsY=0.02)


def shake(p, k):
    q = dict(p)
    q['Head'] = (p['Head'][0] + 3 * k, 2 * k, 0); q['Spine'] = (p['Spine'][0] - 1.5 * k, 0, 1.5 * k)
    q['LeftArm'] = (p['LeftArm'][0], 0, p['LeftArm'][2] - 4 * k); q['RightArm'] = (p['RightArm'][0], 0, p['RightArm'][2] + 4 * k)
    return q


ROAR = [(0.0, P()), (0.35, CROUCH), (0.7, REAR), (0.9, shake(REAR, 1)), (1.1, shake(REAR, -1)), (1.3, shake(REAR, 1)),
        (1.6, P(Spine=(-12, 0, 0), Head=(-4, 0, 0), LeftArm=(14, 0, DROP - 10), RightArm=(14, 0, -DROP + 10))), (2.0, P())]

CLIPS = {'GnarlhornWalk': (WALK, True), 'GnarlhornRoar': (ROAR, False)}


# ------------------------------------------------------------------ sampling
def ease(t):
    return t * t * (3 - 2 * t)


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


def frame_transforms(keys, t):
    """bone -> 4x4 Transform at time t (eased segments), plus the hips bob"""
    for (t0, p0), (t1, p1) in zip(keys, keys[1:]):
        if t0 <= t <= t1:
            f = ease((t - t0) / (t1 - t0)); break
    else:
        t0, p0 = keys[-1]; p1 = p0; f = 0
    out = {}
    for b in ORDER:
        q0 = quat(transform(b, p0.get(b, (0, 0, 0)))); q1 = quat(transform(b, p1.get(b, (0, 0, 0))))
        M = np.eye(4); M[:3, :3] = qmat(slerp(q0, q1, f)); out[b] = M
    bob = p0.get('HipsY', 0) + (p1.get('HipsY', 0) - p0.get('HipsY', 0)) * f
    out['Hips'][:3, 3] = mat(WORLD['Hips'])[:3, :3].T @ np.array([0, bob, 0])   # body-up bob in the bone's frame
    return out


def fk(T):
    W = {}
    for b in ORDER:
        par = PARENT[b]
        base = W[par] if par else mat(DUMP['items'][0]['cf'])        # char1 rest CFrame
        W[b] = base @ mat(LOCAL[b]) @ T[b]
    return W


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
    kids = ''.join(pose_xml(c, T, 1) for c in ORDER if PARENT[c] == (None if name == 'Armature' else name))
    M = T.get(name, np.eye(4))
    return ('<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>%s<float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>%s</Item>'
            % (ref(), name, cfxml(M), weight, kids))


def export(name, keys, loop, out_dir):
    n = round(keys[-1][0] * FPS); kf = []
    for i in range(n + 1):
        T = frame_transforms(keys, i / FPS)
        kf.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                  '<float name="Time">%s</float></Properties>%s</Item>' % (ref(), f6(i / FPS), pose_xml('Armature', T, 0)))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4"><Item class="KeyframeSequence" '
           'referent="%s"><Properties><string name="Name">%s</string><bool name="Loop">%s</bool>'
           '<token name="Priority">%d</token><float name="AuthoredHipHeight">0</float></Properties>%s</Item></roblox>'
           % (ref(), name, 'true' if loop else 'false', 1 if loop else 2, ''.join(kf)))
    open(os.path.join(out_dir, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)
    return n + 1


def strips(name, keys, out_dir, n=8):
    import cv2
    H = 260; W = 180; tiles = []
    for view in ('front', 'side'):
        row = []
        for i in range(n):
            t = keys[-1][0] * i / (n - 1); Wd = fk(frame_transforms(keys, t))
            img = np.full((H, W, 3), 235, np.uint8)
            pt = lambda p: (int(W / 2 + (-p[0] if view == 'front' else -p[2] - 4.87) * 110),
                            int(H - 20 - p[1] * 130))
            for b in ORDER:
                if PARENT[b]:
                    a, c = Wd[PARENT[b]][:3, 3], Wd[b][:3, 3]
                    col = (200, 90, 40) if 'Left' in b else ((40, 60, 200) if 'Right' in b else (40, 40, 40))   # BGR: left blue, right red
                    cv2.line(img, pt(a), pt(c), col, 3)
            hd = Wd['Head'][:3, 3]; cv2.circle(img, pt(hd + np.array([0, 0.12, 0])), 12, (40, 40, 40), 2)
            cv2.putText(img, '%s %.2fs  L=blue' % (view, t), (6, 16), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 0, 0), 1)
            row.append(img)
        tiles.append(np.hstack(row))
    cv2.imwrite(os.path.join(out_dir, 'strip_%s.jpg' % name), np.vstack(tiles))


def roundtrip(keys):
    """re-read our own Transforms and check the posed world rotation of each bone equals the authored FK target"""
    worst = 0.0
    for t in (keys[1][0], keys[len(keys) // 2][0]):
        p = dict(keys[[k[0] for k in keys].index(t)][1]); T = frame_transforms(keys, t); Wd = fk(T)
        for b in ORDER:
            chain = [b]
            while PARENT[chain[-1]]:
                chain.append(PARENT[chain[-1]])
            R = np.eye(3)
            for c in reversed(chain):
                R = R @ body_rot(p.get(c, (0, 0, 0)))
            want = R @ mat(WORLD[b])[:3, :3]
            got = Wd[b][:3, :3]
            worst = max(worst, math.degrees(math.acos(max(-1, min(1, (np.trace(want.T @ got) - 1) / 2)))))
    return worst


if __name__ == '__main__':
    out = os.path.join(HERE, 'kfs'); os.makedirs(out, exist_ok=True)
    ren = os.path.join(HERE, 'renders'); os.makedirs(ren, exist_ok=True)
    T0 = frame_transforms([(0, {}), (1, {})], 0); W0 = fk(T0)
    rest_err = max(np.abs(W0[b] - mat(WORLD[b])).max() for b in ORDER)
    print('rest FK vs Studio WorldCFrame, max component error: %.2e' % rest_err)
    for name, (keys, loop) in CLIPS.items():
        nk = export(name, keys, loop, out)
        print(name, 'keyframes', nk, 'length', keys[-1][0], 'loop', loop, 'FK roundtrip worst deg %.3f' % roundtrip(keys))
        if 'cv2' in sys.modules or True:
            try:
                strips(name, keys, ren)
            except ImportError:
                print('(no cv2: strips skipped)')

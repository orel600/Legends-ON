"""Remove rotation spikes from an attack's KeyframeSequences (ARI, 4.12.2026).
usage: py -3 kfs_despike.py <Prefix_Full.rbxmx> <windup_end_s> <strike_end_s> [max_step_deg=22] [--report] [--skip=Bone,..]
       py -3 kfs_despike.py <StateClip.rbxmx> [--report]   (no phase clips to re-cut)
Why: the clips are solved per frame (the weapon is aimed through the forearm roll + a limited wrist), and where the
aim passes the far side of the rest direction the forearm's roll can flip by 40-170 deg in one 1/60 s frame (Nir 4.12:
"a ~39 deg snap at the start of the first combo hit"). The weapon direction stays continuous, the arm mesh does not.
Fix: in the _Full clip, for every bone, each step above max_step is replaced by a slerp across the smallest window
around it whose steps all fall under the limit (eased by time). The first and last keyframes never move (seams with
the idle / the next hit). Then the _Windup, _Strike and _Recover clips are re-cut from the fixed _Full (same frames,
same markers), so all four stay identical where they overlap. Positions are untouched."""
import math
import os
import sys
import xml.etree.ElementTree as ET

KEYS = ('R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22')


def m2q(m):
    t = m[0][0] + m[1][1] + m[2][2]
    if t > 0:
        s = math.sqrt(t + 1) * 2; return [0.25 * s, (m[2][1] - m[1][2]) / s, (m[0][2] - m[2][0]) / s, (m[1][0] - m[0][1]) / s]
    i = max(range(3), key=lambda k: m[k][k])
    if i == 0:
        s = math.sqrt(1 + m[0][0] - m[1][1] - m[2][2]) * 2; return [(m[2][1] - m[1][2]) / s, 0.25 * s, (m[0][1] + m[1][0]) / s, (m[0][2] + m[2][0]) / s]
    if i == 1:
        s = math.sqrt(1 + m[1][1] - m[0][0] - m[2][2]) * 2; return [(m[0][2] - m[2][0]) / s, (m[0][1] + m[1][0]) / s, 0.25 * s, (m[1][2] + m[2][1]) / s]
    s = math.sqrt(1 + m[2][2] - m[0][0] - m[1][1]) * 2; return [(m[1][0] - m[0][1]) / s, (m[0][2] + m[2][0]) / s, (m[1][2] + m[2][1]) / s, 0.25 * s]


def q2m(q):
    w, x, y, z = q
    return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]


def norm(q):
    n = math.sqrt(sum(c * c for c in q)); return [c / n for c in q]


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def angle(a, b):
    return math.degrees(2 * math.acos(min(1.0, abs(dot(a, b)))))


def slerp(a, b, t):
    d = dot(a, b)
    if d < 0:
        b = [-c for c in b]; d = -d
    if d > 0.9995:
        return norm([x + (y - x) * t for x, y in zip(a, b)])
    th = math.acos(d); s = math.sin(th)
    return norm([x * math.sin((1 - t) * th) / s + y * math.sin(t * th) / s for x, y in zip(a, b)])


def ease(t):
    return t * t * (3 - 2 * t)


def load(path):
    tree = ET.parse(path); kfs = []
    for kf in tree.getroot().iter('Item'):
        if kf.get('class') != 'Keyframe':
            continue
        props = kf.find('Properties')
        t = float([p for p in props if p.get('name') == 'Time'][0].text)
        poses = {}
        for pose in kf.iter('Item'):
            if pose.get('class') == 'Pose':
                pp = pose.find('Properties')
                name = [p.text for p in pp if p.get('name') == 'Name'][0]
                poses[name] = [p for p in pp if p.get('name') == 'CFrame'][0]
        kfs.append((t, poses))
    kfs.sort(key=lambda k: k[0])
    return tree, kfs


def get_q(cf):
    v = {e.tag: float(e.text) for e in cf}
    return norm(m2q([[v['R00'], v['R01'], v['R02']], [v['R10'], v['R11'], v['R12']], [v['R20'], v['R21'], v['R22']]]))


def set_q(cf, q):
    m = q2m(q)
    for e in cf:
        if e.tag in KEYS:
            e.text = repr(round(m[int(e.tag[1])][int(e.tag[2])], 7))


def despike(qs, ts, limit):
    qs = [list(q) for q in qs]
    for i in range(1, len(qs)):
        if dot(qs[i - 1], qs[i]) < 0:
            qs[i] = [-c for c in qs[i]]
    n = len(qs); fixed = 0
    for _ in range(50):
        steps = [angle(qs[i], qs[i + 1]) for i in range(n - 1)]
        bad = [i for i, s in enumerate(steps) if s > limit]
        if not bad:
            break
        i = bad[0]
        for k in range(1, n):
            a, b = max(0, i - k), min(n - 1, i + 1 + k)
            span = ts[b] - ts[a]
            trial = [slerp(qs[a], qs[b], ease((ts[j] - ts[a]) / span)) for j in range(a, b + 1)]
            if all(angle(trial[j], trial[j + 1]) <= limit for j in range(len(trial) - 1)) or (a == 0 and b == n - 1):
                qs[a:b + 1] = trial; fixed += 1
                break
    return qs, fixed


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    skip = set()
    for a in sys.argv[1:]:
        if a.startswith('--skip='):
            skip = set(a[7:].split(','))     # bones that legitimately turn fast (a whole-body spin on LowerTorso)
    full = args[0]
    we, se = (float(args[1]), float(args[2])) if len(args) >= 3 else (None, None)   # no phases: a state clip
    limit = float(args[3]) if len(args) > 3 else 22.0
    tree, kfs = load(full)
    ts = [k[0] for k in kfs]; bones = sorted(set().union(*[set(k[1]) for k in kfs]))
    report = {}
    new = {}
    for bone in bones:
        if bone in skip:
            continue
        cfs = [k[1].get(bone) for k in kfs]
        if any(c is None for c in cfs):
            continue
        qs = [get_q(c) for c in cfs]
        before = max(angle(qs[i], qs[i + 1]) for i in range(len(qs) - 1))
        q2, fixed = despike(qs, ts, limit)
        after = max(angle(q2[i], q2[i + 1]) for i in range(len(q2) - 1))
        if fixed:
            report[bone] = (round(before, 1), round(after, 1))
            new[bone] = q2
    print(os.path.basename(full), 'limit', limit, report or 'no spikes')
    if '--report' in sys.argv or (not new and '--recut' not in sys.argv):
        return
    for bone, q2 in new.items():
        for (t, poses), q in zip(kfs, q2):
            set_q(poses[bone], q)
    tree.write(full, encoding='utf-8', xml_declaration=False)
    # re-cut the phase clips from the fixed Full: each phase keyframe at local time t is the Full's frame at t + offset
    if we is None:
        return
    byt = {round(t, 4): poses for t, poses in kfs}
    base = full[:-len('_Full.rbxmx')]
    recut = new or {b: None for b in bones}     # --recut: copy every bone from the Full
    for part, off in (('Windup', 0.0), ('Strike', round(we * 60) / 60), ('Recover', round(se * 60) / 60)):
        p = f'{base}_{part}.rbxmx'
        if not os.path.exists(p):
            continue
        ptree, pk = load(p)
        for t, poses in pk:
            src = byt.get(round(t + off, 4))
            if src is None:
                raise SystemExit(f'{p}: no Full frame at {t + off:.4f}')
            for bone in recut:
                if bone in poses and bone in src:
                    set_q(poses[bone], get_q(src[bone]))
        ptree.write(p, encoding='utf-8', xml_declaration=False)
        print('  re-cut', os.path.basename(p))


main()

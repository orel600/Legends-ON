# Warrior combo "wrist jump" fix (3.12). Orel's clips roll the right forearm 94-164 deg about its own axis
# in ONE frame inside some clips (strikes, hit 1-2 recovers). For every phase clip whose biggest per-key
# twist step is over LIMIT_DEG, the twist is made LINEAR across that clip, from the clip's first to its last
# twist (same direction and amount as the original, unwrapped). Swing is untouched, so where the arm goes is
# Orel's; only the roll is spread over the clip. Clip start/end poses are unchanged, so the clips still join.
# Then each hit's windup + strike + recover are joined into one clip (Warrior_Combo3_Hit<N>.rbxmx).
# Run from the repo root on the ORIGINAL phase clips: python3 art/char/warrior/anims/smooth_twist.py
import math
import re

import numpy as np
from scipy.spatial.transform import Rotation as Rot

KFS = "art/char/warrior/anims/kfs/"
BONE = "RightLowerArm"
LIMIT_DEG = 45
CF = re.compile(r'(<string name="Name">' + BONE + r'</string><CoordinateFrame name="CFrame">)(.*?)(</CoordinateFrame>)')


def read_cf(body):
    v = {m.group(1): float(m.group(2)) for m in re.finditer(r"<(\w+)>([^<]*)</\1>", body)}
    return v, np.array([[v[f"R{i}{j}"] for j in range(3)] for i in range(3)])


def write_cf(v, R):
    s = "".join(f"<{a}>{v[a]:g}</{a}>" for a in "XYZ")
    return s + "".join(f"<R{i}{j}>{R[i][j]:.6g}</R{i}{j}>" for i in range(3) for j in range(3))


def twist(R):
    x, y, z, w = Rot.from_matrix(R).as_quat()
    return 2 * math.atan2(y, w)


def fix_clip(path):
    t = open(path, encoding="utf-8").read()
    keys = []
    for m in re.finditer(r'<float name="Time">([^<]*)</float>', t):
        c = CF.search(t, m.end())
        keys.append((float(m.group(1)), c.start(2), t.index("</CoordinateFrame>", c.start(2))))
    keys.sort()
    vals, mats = zip(*[read_cf(t[a:b]) for _, a, b in keys])
    tw = np.unwrap([twist(R) for R in mats])
    step = np.max(np.abs(np.diff(tw))) * 180 / math.pi
    if step <= LIMIT_DEG:
        return step, step
    times = np.array([k[0] for k in keys])
    new = tw[0] + (tw[-1] - tw[0]) * (times - times[0]) / (times[-1] - times[0])
    for (tm, a, b), v, R, old, nw in sorted(zip(keys, vals, mats, tw, new), key=lambda x: -x[0][1]):
        t = t[:a] + write_cf(v, R @ Rot.from_rotvec([0, nw - old, 0]).as_matrix()) + t[b:]
    open(path, "w", encoding="utf-8", newline="").write(t)
    return step, np.max(np.abs(np.diff(new))) * 180 / math.pi


def items(t):
    i = t.index('<Item class="Keyframe"')
    j = t.rindex("</Item></roblox>")
    out, depth, st = [], 0, 0
    for m in re.finditer(r"<Item\b|</Item>", t[i:j]):
        if m.group(0).startswith("<Item"):
            if depth == 0:
                st = m.start()
            depth += 1
        else:
            depth -= 1
            if depth == 0:
                out.append(t[i:j][st : m.end()])
    return t[:i], out, t[j:]


def time_of(it):
    return float(re.search(r'<float name="Time">([^<]*)', it).group(1))


for h in (1, 2, 3):
    names = [f"Warrior_Combo3_Hit{h}_{p}" for p in ("Windup", "Strike", "Recover")]
    for n in names:
        before, after = fix_clip(KFS + n + ".rbxmx")
        print(f"{n}: max twist step {before:.0f} -> {after:.0f} deg")
    parts = [open(KFS + n + ".rbxmx", encoding="utf-8").read() for n in names]
    head, first, tail = items(parts[0])
    joined, offset, ends = sorted(first, key=time_of), max(map(time_of, first)), []
    ends.append(offset)
    for p in parts[1:]:
        _, its, _ = items(p)
        its = sorted(its, key=time_of)
        for it in its[1:]:  # the t=0 key repeats the previous clip's last pose
            joined.append(re.sub(r'<float name="Time">[^<]*', f'<float name="Time">{offset + time_of(it):.6g}', it, count=1))
        offset += time_of(its[-1])
        ends.append(offset)
    full = f"Warrior_Combo3_Hit{h}"
    head = head.replace(f'<string name="Name">{names[0]}</string>', f'<string name="Name">{full}</string>', 1)
    open(KFS + full + ".rbxmx", "w", encoding="utf-8", newline="").write(head + "".join(joined) + tail)
    print(f"{full}: splits {[round(e, 3) for e in ends]}")

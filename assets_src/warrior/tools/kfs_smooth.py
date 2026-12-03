"""Smooth one joint's rotation in a KeyframeSequence .rbxmx (ARI, 3.12.2026). Script-side animation polish.
usage: py -3 kfs_smooth.py <clip.rbxmx> <Joint> [passes=2] [--report]
Keeps the first and last keyframe exactly (so seams with the neighbouring phase clips never move) and replaces every
inner keyframe's rotation by the slerp-average of itself and its neighbours (weights 1/4, 1/2, 1/4), `passes` times.
Positions are untouched. Prints the largest per-frame step before and after."""
import sys, re, math
import xml.etree.ElementTree as ET

def mat(p): return [[p['R00'], p['R01'], p['R02']], [p['R10'], p['R11'], p['R12']], [p['R20'], p['R21'], p['R22']]]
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
def norm(q): n = math.sqrt(sum(c * c for c in q)); return [c / n for c in q]
def angle(a, b): return math.degrees(2 * math.acos(min(1, abs(sum(x * y for x, y in zip(a, b))))))

path, joint = sys.argv[1], sys.argv[2]
passes = int(sys.argv[3]) if len(sys.argv) > 3 and sys.argv[3].isdigit() else 2
tree = ET.parse(path); root = tree.getroot()
frames = []
for kf in root.iter('Item'):
    if kf.get('class') != 'Keyframe': continue
    t = float([p for p in kf.find('Properties') if p.get('name') == 'Time'][0].text)
    for pose in kf.iter('Item'):
        if pose.get('class') == 'Pose' and [p.text for p in pose.find('Properties') if p.get('name') == 'Name'][0] == joint:
            cf = [p for p in pose.find('Properties') if p.get('name') == 'CFrame'][0]
            frames.append((t, cf))
frames.sort(key=lambda f: f[0])
qs = [norm(m2q(mat({e.tag: float(e.text) for e in cf}))) for _, cf in frames]
for i in range(1, len(qs)):  # same hemisphere
    if sum(a * b for a, b in zip(qs[i - 1], qs[i])) < 0: qs[i] = [-c for c in qs[i]]
before = max(angle(qs[i - 1], qs[i]) for i in range(1, len(qs)))
for _ in range(passes):
    nq = [qs[0]] + [norm([0.25 * a + 0.5 * b + 0.25 * c for a, b, c in zip(qs[i - 1], qs[i], qs[i + 1])]) for i in range(1, len(qs) - 1)] + [qs[-1]]
    qs = nq
after = max(angle(qs[i - 1], qs[i]) for i in range(1, len(qs)))
print(f'{path} {joint}: {len(qs)} keys, max step {before:.1f} -> {after:.1f} deg')
if '--report' in sys.argv: sys.exit(0)
for (t, cf), q in zip(frames, qs):
    m = q2m(q)
    for e in cf:
        if e.tag.startswith('R'): e.text = repr(round(m[int(e.tag[1])][int(e.tag[2])], 7))
tree.write(path, encoding='utf-8', xml_declaration=False)

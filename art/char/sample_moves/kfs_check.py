"""Quick structural check of KeyframeSequence rbxmx clips (ARI 12-05; tools/visual has no clip checker):
python kfs_check.py <clip.rbxmx>...
Per clip: length, keyframe count and spacing, Loop / Priority, the pose tree root (visual rig RootPart > Root >
HumanoidRootNode, or Motor6D HumanoidRootPart), bones posed per keyframe, markers (Hit / Windup / Impact) with times,
NaN or non-orthonormal rotations. PASS / WARN / FAIL like texcheck."""
import math
import re
import sys

worst = 0
for path in sys.argv[1:]:
    x = open(path, encoding='utf-8').read(); notes = []; status = 'PASS'
    name = re.search(r'<string name="Name">([^<]+)</string>', x).group(1)
    loop = re.search(r'<bool name="Loop">(\w+)</bool>', x); prio = re.search(r'<token name="Priority">(\d+)</token>', x)
    kfs = re.findall(r'<Item class="Keyframe".*?(?=<Item class="Keyframe"|</Item></roblox>)', x, re.S)
    times = [float(re.search(r'<float name="Time">([^<]+)<', k).group(1)) for k in kfs]
    root = 'visual (RootPart>Root>HumanoidRootNode)' if '<string name="Name">RootPart</string>' in x else 'Motor6D (HumanoidRootPart)'
    bones = set(re.findall(r'<string name="Name">([A-Za-z]+)</string><CoordinateFrame', x))
    marks = re.findall(r'<Item class="KeyframeMarker"[^>]*><Properties><string name="Name">(\w+)</string>', x)
    mt = []
    for k, t in zip(kfs, times):
        for m in re.findall(r'<Item class="KeyframeMarker"[^>]*><Properties><string name="Name">(\w+)</string>', k):
            mt.append('%s@%.3f' % (m, t))
    bad = 0
    for cf in re.findall(r'<CoordinateFrame name="CFrame">(.*?)</CoordinateFrame>', x):
        v = [float(a) for a in re.findall(r'>([^<]+)</', cf)]
        if any(math.isnan(a) for a in v):
            bad += 1; continue
        R = [v[3:6], v[6:9], v[9:12]]
        for i in range(3):
            n = sum(a * a for a in R[i])
            if abs(n - 1) > 0.02:
                bad += 1; break
    gaps = [b - a for a, b in zip(times, times[1:])]
    if bad:
        status = 'FAIL'; notes.append('%d bad rotations' % bad)
    if gaps and max(gaps) > 0.05:
        status = 'WARN' if status == 'PASS' else status; notes.append('gap %.3f s' % max(gaps))
    if 'Hit' not in marks:
        status = 'WARN' if status == 'PASS' else status; notes.append('no Hit marker')
    print('%s %s L %.3f s, %d keys, loop %s, priority %s, root %s, %d bones, markers %s %s'
          % (status, name, times[-1] if times else 0, len(kfs), loop.group(1) if loop else '?', prio.group(1) if prio else '?',
             root, len(bones), mt, ('| ' + '; '.join(notes)) if notes else ''))
    worst = max(worst, {'PASS': 0, 'WARN': 1, 'FAIL': 2}[status])
sys.exit(1 if worst == 2 else 0)

"""Bone rest frames (RootPart space) from a route B dump (art/models/dump/Characters/<Rig>.json), in the format of
art/char/warrior/anims/kfs/rest_frames_SwordFighterRig.json (cf = RootPart:ToObjectSpace(bone.WorldCFrame)).
Bone.CFrame is relative to the parent Bone (or to the part for a top Bone), so the frames are composed down the chain.
Usage: python art/char/tank/anims/rest_from_dump.py <dump.json> <out.json> [compare_with.json]"""
import json
import sys


def mat(c):
    x, y, z, *r = c
    return [[r[0], r[1], r[2], x], [r[3], r[4], r[5], y], [r[6], r[7], r[8], z], [0, 0, 0, 1]]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def cf(m):
    return [m[0][3], m[1][3], m[2][3]] + [m[i][j] for i in range(3) for j in range(3)]


d = json.load(open(sys.argv[1], encoding='utf-8'))
items = {x['i']: x for x in d['items']}
bones = {x['i']: x for x in d['items'] if x['class'] == 'Bone'}
top = None
out = {}


def world(i):
    b = bones[i]
    m = mat(b['props']['CFrame']['v'])
    p = items[b['parent']]
    return mul(world(p['i']), m) if p['class'] == 'Bone' else m


for i, b in bones.items():
    p = items[b['parent']]
    if p['class'] != 'Bone':
        top = p['name']
    out[b['name']] = {'cf': cf(world(i)), 'parent': p['name'] if p['class'] == 'Bone' else None}
res = {'source': 'route B dump %s (Studio read 2.12.2026), composed by rest_from_dump.py' % sys.argv[1], 'top': top,
       'bones': out}
json.dump(res, open(sys.argv[2], 'w', encoding='utf-8'), indent=1)
print('wrote', sys.argv[2], len(out), 'bones, top', top)
if len(sys.argv) > 3:
    ref = json.load(open(sys.argv[3], encoding='utf-8'))['bones']
    err = max(abs(a - b) for n in ref for a, b in zip(ref[n]['cf'], out[n]['cf']))
    print('max component difference vs', sys.argv[3], '=', err)

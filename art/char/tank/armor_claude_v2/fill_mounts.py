"""Fill Set_ClaudeV2_mounts.json with the uploaded MeshIds and each piece's Size / Position (bbox in rig space,
Roblox frame) / Scale, for BOB's ArmorSet plumbing (REV D3 style, like StormguardV2).
blender -b --factory-startup -P fill_mounts.py -- <armor_claude_v2 dir> <ids.json>"""
import glob
import json
import os
import sys

import bpy
from mathutils import Vector

d, idsf = sys.argv[-2:]
ids = json.load(open(idsf))['ClaudeV2_meshes']
bpy.ops.wm.read_homefile(use_empty=True)
box = {}
for f in glob.glob(os.path.join(d, 'Set_ClaudeV2_*.fbx')):
    before = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f, axis_forward='Z', axis_up='Y')
    for o in bpy.data.objects:
        if o in before or o.type != 'MESH':
            continue
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
        c = (lo + hi) / 2; s = hi - lo
        # export_armor.py to_roblox = (-x, z, y) (BOB 12-05: X and Z were negated)
        box[o.name.split('.')[0]] = ([round(s.x, 4), round(s.z, 4), round(s.y, 4)], [round(-c.x, 4), round(c.z, 4), round(c.y, 4)])
mp = os.path.join(d, 'Set_ClaudeV2_mounts.json'); m = json.load(open(mp))
m['BoneHeads'] = m.get('rig_bone_heads_roblox')
for k, p in m['pieces'].items():
    if p['object'] in box:
        p['Size'], p['Position'] = box[p['object']]
    p['Scale'] = [1, 1, 1]
    if k in ids:
        p['MeshId'] = ids[k]
json.dump(m, open(mp, 'w'), indent=1)
print('filled', sorted(k for k, p in m['pieces'].items() if 'MeshId' in p), 'no id:', [k for k, p in m['pieces'].items() if 'MeshId' not in p])

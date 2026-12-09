"""Turn a compact pose dump (Tank_Walk_v2.poses.txt) into a KeyframeSequence .rbxmx for the TankRig
bone hierarchy. Arm poses are only in the first keyframe and are repeated in every keyframe (the
rods-held idle pose). Usage: python poses_to_rbxmx.py IN.poses.txt OUT.rbxmx NAME"""
import sys

TREE = {  # child -> parent, TankRig bone pose hierarchy
    'Root': 'RootPart', 'HumanoidRootNode': 'Root', 'LowerTorso': 'HumanoidRootNode',
    'UpperTorso': 'LowerTorso', 'Head': 'UpperTorso',
    'LeftUpperArm': 'UpperTorso', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
    'RightUpperArm': 'UpperTorso', 'RightLowerArm': 'RightUpperArm', 'RightHand': 'RightLowerArm',
    'LeftUpperLeg': 'LowerTorso', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg',
    'RightUpperLeg': 'LowerTorso', 'RightLowerLeg': 'RightUpperLeg', 'RightFoot': 'RightLowerLeg',
}
ARMS = {'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand'}
TAGS = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
IDENT = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]

src, out, name = sys.argv[1], sys.argv[2], sys.argv[3]
lines = open(src, encoding='utf-8').read().split('\n')
prio = int(lines[0].split('=')[1])
frames = []
for ln in lines[1:]:
    if '|' not in ln:
        continue
    t, body = ln.split('|', 1)
    poses = {}
    for p in body.split(';'):
        nm, ease, nums = p.split(':')
        poses[nm] = (int(ease[0]), int(ease[1]), [float(v) for v in nums.split(',')])
    frames.append((float(t), poses))
arms = {k: v for k, v in frames[0][1].items() if k in ARMS}
for _, poses in frames:
    poses.update({k: v for k, v in arms.items() if k not in poses})

ref = [0]
def rid():
    ref[0] += 1
    return f'RBX{ref[0]}'

def pose_xml(nm, poses, kids):
    style, direc, cf = poses.get(nm, (0, 0, IDENT))
    w = 1 if nm in poses else 0
    s = [f'<Item class="Pose" referent="{rid()}"><Properties><string name="Name">{nm}</string><CoordinateFrame name="CFrame">']
    s += [f'<{tg}>{v:g}</{tg}>' for tg, v in zip(TAGS, cf)]
    s.append(f'</CoordinateFrame><float name="Weight">{w}</float><token name="EasingStyle">{style}</token>'
             f'<token name="EasingDirection">{direc}</token></Properties>')
    for k in kids.get(nm, []):
        s.append(pose_xml(k, poses, kids))
    s.append('</Item>')
    return ''.join(s)

kids = {}
for c, p in TREE.items():
    kids.setdefault(p, []).append(c)
x = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">',
     f'<Item class="KeyframeSequence" referent="{rid()}"><Properties><string name="Name">{name}</string>'
     f'<bool name="Loop">true</bool><token name="Priority">{prio}</token></Properties>']
for t, poses in frames:
    x.append(f'<Item class="Keyframe" referent="{rid()}"><Properties><string name="Name">Keyframe</string>'
             f'<float name="Time">{t:g}</float></Properties>{pose_xml("RootPart", poses, kids)}</Item>')
x.append('</Item></roblox>')
open(out, 'w', encoding='utf-8').write(''.join(x))
print(out, len(frames), 'keyframes')

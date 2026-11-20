# Export the warrior clips as Roblox KeyframeSequences (.rbxmx), local only (no upload).
# Math: Blender gives each bone's posed and rest world matrices; their delta D_b = posed * rest^-1 (a world-space
# move, independent of how either program orients bone axes) is converted to the Roblox frame (x,y,z)->(-x,z,y).
# Roblox: TransformedWorld_b = TransformedWorld_parent * Bone.CFrame * Transform_b, so with RW_b = the bone's REST
# world frame measured in Studio (rig root space):  Transform_b = RW_b^-1 * D_parent^-1 * D_b * RW_b.
# Rest data (rest_frames.json, from Studio): {"top": <root part name>, "bones": {name: {"cf": [x,y,z,R00..R22],
# "parent": <bone or null>}}}. Pose tree = top part > bone chain, as the Animator expects for skinned rigs.
# Usage in Blender: exec(anim_tools.py); exec(warrior_clips.py); exec(export_kfs.py); export_all(rest_path, out_dir)
import json
import os
from mathutils import Matrix, Vector

CONV = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Blender world -> Roblox world
PRIORITY = {'Idle': 0, 'Movement': 1, 'Action': 2, 'Action2': 3, 'Action3': 4, 'Action4': 5, 'Core': 1000}


def cf_to_mat(c):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = c
    return Matrix(((r00, r01, r02, x), (r10, r11, r12, y), (r20, r21, r22, z), (0, 0, 0, 1)))


def mat_to_cf(m):
    return [m[0][3], m[1][3], m[2][3], m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2]]


def deltas_at(frame):
    sc = bpy.context.scene; sc.frame_set(frame); a = arm(); W = a.matrix_world; out = {}
    for pb in a.pose.bones:
        posed = W @ pb.matrix; rest = W @ pb.bone.matrix_local
        out[pb.name] = CONV @ (posed @ rest.inverted()) @ CONV.inverted()
    return out


def transforms(rest, frame, bones):
    D = deltas_at(frame); RW = {n: cf_to_mat(b['cf']) for n, b in rest['bones'].items()}; out = {}
    for n in bones:
        if n not in RW or n not in D:
            continue
        p = rest['bones'][n]['parent']; Dp = D[p] if (p and p in D) else Matrix.Identity(4)
        out[n] = RW[n].inverted() @ Dp.inverted() @ D[n] @ RW[n]
    return out


def _f(v):
    return f'{v:.6f}'.rstrip('0').rstrip('.') if abs(v) > 1e-9 else '0'


def _cf_xml(name, m):
    c = mat_to_cf(m); keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    return f'<CoordinateFrame name="{name}">' + ''.join(f'<{k}>{_f(v)}</{k}>' for k, v in zip(keys, c)) + '</CoordinateFrame>'


class _Ref:
    n = 0

    @classmethod
    def next(cls):
        cls.n += 1
        return f'RBX{cls.n:08X}'


def _pose_xml(name, tree, T, keyed):
    m = T.get(name, Matrix.Identity(4)); w = 1 if name in keyed else 0
    kids = ''.join(_pose_xml(c, tree, T, keyed) for c in tree.get(name, []))
    return (f'<Item class="Pose" referent="{_Ref.next()}"><Properties><string name="Name">{name}</string>'
            + _cf_xml('CFrame', m) + f'<float name="Weight">{w}</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>' + kids + '</Item>')


def _tree(rest, keyed):
    """parent -> children over the bones needed to reach every keyed bone, rooted at the top part"""
    need = set()
    for n in keyed:
        while n:
            need.add(n); n = rest['bones'][n]['parent'] if n in rest['bones'] else None
    tree = {}
    for n in need:
        p = rest['bones'][n]['parent'] or rest['top']
        tree.setdefault(p, []).append(n)
    for k in tree:
        tree[k].sort()
    return tree


def kfs_xml(name, rest, frames, t0, keyed, loop=False, priority='Action', markers=()):
    tree = _tree(rest, keyed); kf = []
    for f in frames:
        T = transforms(rest, f, keyed)
        mk = ''.join(f'<Item class="KeyframeMarker" referent="{_Ref.next()}"><Properties><string name="Name">{mn}</string>'
                     f'<string name="Value"></string></Properties></Item>' for (mf, mn) in markers if mf == f)
        kf.append(f'<Item class="Keyframe" referent="{_Ref.next()}"><Properties><string name="Name">Keyframe</string>'
                  f'<float name="Time">{_f(f / FPS - t0)}</float></Properties>' + _pose_xml(rest['top'], tree, T, keyed) + mk + '</Item>')
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">'
            f'<Item class="KeyframeSequence" referent="{_Ref.next()}"><Properties><string name="Name">{name}</string>'
            f'<bool name="Loop">{"true" if loop else "false"}</bool><token name="Priority">{PRIORITY[priority]}</token>'
            '<float name="AuthoredHipHeight">0</float></Properties>' + ''.join(kf) + '</Item></roblox>')


ANIM_BONES = ['LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm',
              'RightHand', 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot']


def export_clip(name, rest, out_dir):
    spec = CLIPS[name]; a = arm(); a.animation_data.action = bpy.data.actions[name]
    keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
    n = round(clip_length(name) * FPS); files = []
    if spec.get('phases'):
        we, se, end = [round(t * FPS) for t in spec['phases']]
        for part, (f0, f1) in (('Windup', (0, we)), ('Strike', (we, se)), ('Recover', (se, end))):
            nm = f'Warrior_{name}_{part}'
            xml = kfs_xml(nm, rest, range(f0, f1 + 1), f0 / FPS, keyed)
            p = os.path.join(out_dir, nm + '.rbxmx'); open(p, 'w', encoding='utf-8').write(xml); files.append(p)
        nm = f'Warrior_{name}_Full'      # the whole action in one clip, with markers at the phase boundaries
        xml = kfs_xml(nm, rest, range(0, n + 1), 0.0, keyed, markers=((we, 'StrikeStart'), (se, 'RecoverStart')))
        p = os.path.join(out_dir, nm + '.rbxmx'); open(p, 'w', encoding='utf-8').write(xml); files.append(p)
    else:
        nm = f'Warrior_{name}'
        xml = kfs_xml(nm, rest, range(0, n + 1), 0.0, keyed, loop=bool(spec.get('loop')))
        p = os.path.join(out_dir, nm + '.rbxmx'); open(p, 'w', encoding='utf-8').write(xml); files.append(p)
    return files


def export_all(rest_path, out_dir, names=None):
    rest = json.load(open(rest_path, encoding='utf-8')); os.makedirs(out_dir, exist_ok=True); out = {}
    for n in (names or list(CLIPS)):
        out[n] = [os.path.basename(p) for p in export_clip(n, rest, out_dir)]
    return out


def roundtrip_check(rest, name, frame):
    """re-apply the exported Transforms through the Roblox chain and compare each bone's world frame with Blender's
    posed frame (converted): max position and angle error. Proves the math before Studio sees it."""
    a = arm(); a.animation_data.action = bpy.data.actions[name]
    keyed = ANIM_BONES; T = transforms(rest, frame, keyed); D = deltas_at(frame)
    RW = {n: cf_to_mat(b['cf']) for n, b in rest['bones'].items()}; world = {}; worst = (0.0, 0.0)

    def solve(n):
        if n in world:
            return world[n]
        p = rest['bones'][n]['parent']
        if p is None:
            world[n] = RW[n] @ T.get(n, Matrix.Identity(4))
        else:
            pw = solve(p); local = RW[p].inverted() @ RW[n]
            world[n] = pw @ local @ T.get(n, Matrix.Identity(4))
        return world[n]
    for n in keyed:
        if n not in RW:
            continue
        got = solve(n); want = D[n] @ RW[n]
        dp = (got.translation - want.translation).length
        da = got.to_quaternion().rotation_difference(want.to_quaternion()).angle
        worst = (max(worst[0], dp), max(worst[1], da))
    return dict(pos=round(worst[0], 5), ang_deg=round(math.degrees(worst[1]), 4))

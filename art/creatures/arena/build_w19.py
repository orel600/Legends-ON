"""W19, the stage 2 boss: the Emberbrood king (ARI 12-05; DANA arena-monsters-brief.md: base 10 Boss, burning crown
horns, cracked molten chest, Emberbrood palette, boss budget < 8,000 tris). Skinned to the MossbackBrute skeleton so
the Mossback boss clips (BossHeavyWalk/Long, BossRoar, BossDeath, BossCataclysmTell, MonsterIdle) drive it.
blender -b --factory-startup -P build_w19.py -- <repo> <out_dir>"""
import os
import sys

import bpy
from mathutils import Vector

REPO, OUT = sys.argv[sys.argv.index('--') + 1:][:2]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
exec(open(os.path.join(REPO, 'art/creatures/arena/monster_kit.py'), encoding='utf-8').read())

PAL = {'hide': '#1E1A18', 'mid': '#4A3426', 'bone': '#D7CDB4', 'glow': '#FF8A2A', 'plate': '#2E2622'}
arm, J, off = load_skeleton(os.path.join(REPO, 'art/creatures/mossback/rig_dump.json'), 'Armature')
H = max(p.z for p in J.values())
print('skeleton height', round(H, 3))
EDGES = [('Hips', 'Spine02'), ('Spine02', 'Spine01'), ('Spine01', 'Spine'), ('Spine', 'neck'), ('neck', 'Head'),
         ('Head', 'headfront')]
for s in ('Left', 'Right'):
    EDGES += [('Spine', s + 'Shoulder'), (s + 'Shoulder', s + 'Arm'), (s + 'Arm', s + 'ForeArm'), (s + 'ForeArm', s + 'Hand'),
              ('Hips', s + 'UpLeg'), (s + 'UpLeg', s + 'Leg'), (s + 'Leg', s + 'Foot'), (s + 'Foot', s + 'ToeBase')]
R = {'Hips': (0.36, 0.30), 'Spine02': (0.42, 0.34), 'Spine01': (0.50, 0.40), 'Spine': (0.56, 0.44), 'neck': (0.30, 0.28),
     'Head': (0.27, 0.26), 'headfront': (0.18, 0.14)}
for s in ('Left', 'Right'):
    R.update({s + 'Shoulder': (0.30, 0.28), s + 'Arm': (0.24, 0.24), s + 'ForeArm': (0.27, 0.27), s + 'Hand': (0.25, 0.22),
              s + 'UpLeg': (0.26, 0.26), s + 'Leg': (0.21, 0.21), s + 'Foot': (0.17, 0.15), s + 'ToeBase': (0.13, 0.09)})


def body(levels):
    ob = skin_body('body', J, EDGES, R, 'Hips'); apply_mods(ob); subdivide(ob, levels); tag(ob, 0); return ob


def horns(segs, sides):
    hp = J['Head']; out = []
    up = Vector((0, 0, 1))
    for i, (dx, dy, lean) in enumerate(((-0.20, 0.02, -1), (-0.10, -0.08, -0.4), (0.0, -0.10, 0), (0.10, -0.08, 0.4),
                                        (0.20, 0.02, 1))):
        base = hp + Vector((dx, dy, 0.18))
        tip = base + Vector((dx * 1.4 + lean * 0.10, 0.12 + abs(lean) * 0.05, 0.42 - abs(lean) * 0.08))
        o = cone_piece('horn%d' % i, base, tip, 0.065 if i in (0, 4) else 0.05, 0.004, sides=sides, segs=segs,
                       bend=(0, 0.10, -0.04)); tag(o, 1); out.append(o)
    for k, (b, tz) in enumerate((('Spine01', 0.0), ('Spine', 0.05))):          # back spikes, a ridge of four
        for sx in (-0.12, 0.12):
            base = J[b] + Vector((sx, 0.36, tz)); o = cone_piece('spk%d%s' % (k, sx), base, base + Vector((sx * 0.5, 0.30, 0.22)),
                                                                  0.07, 0.004, sides=sides, segs=max(2, segs - 2))
            tag(o, 1); out.append(o)
    for s, sx in (('Left', 1), ('Right', -1)):                                  # shoulder spikes
        base = J[s + 'Arm'] + Vector((sx * 0.10, 0.04, 0.16))
        o = cone_piece('sh' + s, base, base + Vector((sx * 0.22, 0.06, 0.30)), 0.08, 0.004, sides=sides, segs=max(2, segs - 2))
        tag(o, 1); out.append(o)
    for s, sx in (('Left', 1), ('Right', -1)):                                  # forearm plates (charred, the fists hit)
        a, b = J[s + 'ForeArm'], J[s + 'Hand']
        o = cone_piece('fp' + s, a + Vector((0, -0.02, 0)), b + Vector((0, -0.02, 0)), 0.31, 0.27, sides=sides + 2, segs=2)
        tag(o, 2); out.append(o)
    return out


low = join([body(1)] + horns(4, 7), 'char1')
tris = decimate_to(low, 7400)
high = join([body(3)] + horns(8, 14), 'W19_high')
m = high.modifiers.new('disp', 'DISPLACE'); tx = bpy.data.textures.new('hide', 'VORONOI'); tx.noise_scale = 0.09
m.texture = tx; m.strength = 0.012; m.mid_level = 0.5; apply_mods(high)
print('TRIS low', tris, 'high', sum(len(p.vertices) - 2 for p in high.data.polygons))
atlas(low)
chest = (J['Spine'] + J['Spine01']) / 2 + Vector((0, -0.25, 0))
bake_maps(low, high, PAL, OUT, 'w19', (Vector((chest.x, chest.y, chest.z)), 0.55),
          metal={1: (0.0, 0.45), 2: (0.6, 0.45)})
bpy.data.objects.remove(high, do_unlink=True)
skin_to(low, arm)
export_rig(arm, low, os.path.join(OUT, 'w19_emberking.fbx'), os.path.join(OUT, 'w19_color.png'))
print('EXPORTED', os.path.join(OUT, 'w19_emberking.fbx'))

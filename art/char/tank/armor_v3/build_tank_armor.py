"""Tank armour, clean rebuild (ARI 12-05; Orel: "this looks really bad in game"). Replaces the retinted 4k Claude set
(shredded rings, sawtooth holes, huge domes) with new pieces made like StormguardV2 (the approved Warrior benchmark):
closed shells conformed to the Tank's own body, bevelled rims, every face on one palette cell.
blender -b --factory-startup -P build_tank_armor.py -- <repo> <out_dir>
Uses the Stormguard builder (art/char/warrior/armor_stormguard/build_armor.py: sample_body, tube, cap, shell, export_set)
and the v2 helpers (bevel_piece, snap_cells, symmetric_shoulders), with the Tank palette, pieces and names.

Names stay the ClaudeV2 ones (Set_ClaudeV2_<Piece>, files Set_ClaudeV2_<Region>.fbx) so BOB's ArmorSet / grade wiring
keeps working; the palette is the uploaded 8-cell ClaudeV2 layout (armor_claude_v2_gold: palette, palette_gold,
masks, metalness, roughness), so only the meshes need a new upload.
Design (DANA tank-visual-v2 + MAX G0): the forearms are the anchor (biggest, x1.15 flare), shoulders moderate and plain,
thin #C06BFF seam lines on the chest / forearms / legs only, one cyan chest rune, 3 solid red runes (chest + forearms),
gold cell = thin rims of the forearms and the chest plate (gunmetal below Legendary)."""
import math
import os
import sys

import bpy
from mathutils import Vector

REPO, OUT = sys.argv[sys.argv.index('--') + 1:][:2]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)
args = {'repo': REPO, 'out': OUT}
exec(open(os.path.join(REPO, 'art/char/warrior/armor_stormguard/build_armor.py'), encoding='utf-8').read())
exec(open(os.path.join(REPO, 'art/char/warrior/armor_stormguard_v2/build_armor_v2.py'), encoding='utf-8').read())


def lin(hx):
    c = [int(hx[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


SET = 'ClaudeV2'
PALETTE = [('glow', lin('#C06BFF')), ('shell', lin('#141018')), ('steel', lin('#5B5868')), ('mid', lin('#3A2266')),
           ('red', lin('#B0122A')), ('deep', lin('#221838')), ('cyan', lin('#4DE8FF')), ('gold', lin('#5B5868'))]
# steel = a lighter secondary gunmetal (Orel/MAX 12-05: clear material layers, dark armour + lighter metal + glow)
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
GAP = 0.05
ITEMS = {   # region -> (tier, pieces): the grade ladder picks pieces by these names (BOB)
    'Forearm': (1, ['Forearm_L', 'Forearm_R']), 'Boot': (1, ['Boot_L', 'Boot_R']),
    'Chest': (2, ['Chest']), 'Knee': (2, ['Knee_L', 'Knee_R']), 'Shin': (2, ['Shin_L', 'Shin_R']),
    'Back': (3, ['Back']), 'Hip': (3, ['Hip_L', 'Hip_R']), 'Thigh': (3, ['Thigh_L', 'Thigh_R']),
    'Shoulder': (3, ['Shoulder_L', 'Shoulder_R']), 'ShoulderCap': (3, ['ShoulderCap_L', 'ShoulderCap_R']),
}
JOINT = {'Forearm': 'LowerArm', 'Boot': 'LowerLeg', 'Knee': 'LowerLeg', 'Shin': 'LowerLeg', 'Hip': 'UpperLeg',
         'Thigh': 'UpperLeg', 'Shoulder': 'UpperArm', 'ShoulderCap': 'UpperArm'}


def build_set():
    symmetric_shoulders(True)
    for side in ('Left', 'Right'):
        s = side[0]
        # shoulders: moderate plain caps (BEFORE/AFTER: the old domes dominated, T1.2); no glow, no bands
        cap(f'ShoulderCap_{s}', side, 3, lats=[80, 45, 15, -10, -22], n=9, gap=0.07,
            lon_arc=(-80, 80) if side == 'Right' else (80, -80),
            scale=[0.95, 0.97, 1.0, 1.03, 1.06], band=banded(['shell', 'shell', 'steel', 'shell']))
    symmetric_shoulders(False)
    for side in ('Left', 'Right'):
        s = side[0]
        # forearms = THE anchor: big gauntlets elbow to wrist, flared, gold rims (Legendary), one thin glow seam
        tube(f'Forearm_{s}', side + 'LowerArm', [0.18, 0.24, 0.50, 0.53, 0.86, 0.95], 1,
             banded(['gold', 'shell', 'glow', 'shell', 'gold']), n=12,
             flare=[1.12, 1.12, 1.15, 1.15, 1.20, 1.24], gap=0.07)
        tube(f'Boot_{s}', side + 'LowerLeg', [0.66, 0.70, 1.04, 1.22], 1,
             banded(['steel', 'shell', 'steel']), n=10, flare=[1.12, 1.06, 1.04, 1.18],
             bones=(side + 'LowerLeg', side + 'Foot'))
        tube(f'Knee_{s}', side + 'LowerLeg', [-0.06, 0.04, 0.14], 2, banded(['steel', 'shell']), n=7,
             arc=(35, 145), gap=GAP + 0.04, flare=[1.0, 1.08, 1.0], bones=(side + 'LowerLeg', side + 'UpperLeg'))
        tube(f'Shin_{s}', side + 'LowerLeg', [0.18, 0.40, 0.42, 0.62], 2, banded(['shell', 'glow', 'shell']), n=7,
             arc=(25, 155), gap=GAP + 0.02)
        tube(f'Thigh_{s}', side + 'UpperLeg', [0.30, 0.50, 0.52, 0.76], 3, banded(['shell', 'glow', 'shell']), n=7,
             arc=(30, 150), gap=GAP + 0.02)
        arc = (-30, 120) if side == 'Left' else (60, 210)
        tube(f'Hip_{s}', side + 'UpperLeg', [-0.02, 0.14, 0.30], 3, banded(['steel', 'shell']), n=7, arc=arc,
             flare=[1.0, 1.04, 1.08], gap=0.07)
        tube(f'Shoulder_{s}', side + 'UpperArm', [0.42, 0.58, 0.76], 3, banded(['shell', 'steel']), n=9, gap=0.05)
    # chest plate: deep-purple panel between two thin glow lines, gold top / bottom rims (Legendary)
    tube('Chest', 'UpperTorso', [0.02, 0.08, 0.34, 0.365, 0.56, 0.585, 0.70], 2,
         banded(['gold', 'shell', 'glow', 'deep', 'glow', 'shell']), n=11, arc=(5, 175), gap=GAP + 0.02,
         flare=[1.0, 1.0, 0.98, 0.98, 0.94, 0.94, 0.88], bones=('UpperTorso',))
    tube('Back', 'UpperTorso', [0.10, 0.40, 0.78], 3, banded(['shell', 'steel']), n=9, arc=(200, 340),
         gap=GAP + 0.03, bones=('UpperTorso',))
    # (no bevel on the game mesh any more: the bevels live on the high-poly and come back as the baked normal map)


bpy.ops.import_scene.fbx(filepath=os.path.join(REPO, 'assets/char/tank/benchmark_a/char_tank_rig_benchA.fbx'))
sample_body(); build_set()
per, cum = budget(); pokes = poke_check()
print('PER', per); print('CUM', cum); print('POKES', pokes)
# studio pipeline (MAX 12-05): high-poly copies -> one UV atlas for the set -> bake normal / AO / curvature / IDs ->
# Color / Normal / Metalness / Roughness / Emissive maps; then the low-poly game meshes are exported on the atlas UVs
exec(open(os.path.join(REPO, 'art/char/tank/armor_v3/bake_maps.py'), encoding='utf-8').read())
files, _ = export_set(OUT)
print('FILES', files)

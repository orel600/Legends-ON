# Tank armour set "Voidwarden" (Tank overhaul, 2026-12-09). A full new build to the StormguardV2 standard (closed
# conformed shells on the Tank's own rig body, bevelled hard edges, palette cells snapped, thin glow seams on an
# emissive mask, clear material layers: black shell, gunmetal edges, a deep void-crystal accent, purple glow).
# Picks: armour set = void (purple-cyan, picks-final.md); weapon/kit unchanged. Replaces the "Claude" set (Plastic,
# one colour map, lavender) that Orel called flat and sloppy.
# Identity: a fortress. High gorget, stacked flared pauldrons, full chest + back plates with a crystal core, heavy belt
# with faulds, knee cops, full greaves, wide sabatons, flared gauntlets. Silhouette = wide shoulders, planted base.
# Uses the v1 builder's conform tools (art/char/warrior/armor_stormguard/build_armor.py, exec'd first).
# Run: blender -b --factory-startup -P build_armor_tank_v3.py -- <repo> <out_dir>
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO, OUT = sys.argv[sys.argv.index('--') + 1:][:2]
os.makedirs(OUT, exist_ok=True)
exec(open(REPO + '/art/char/warrior/armor_stormguard/build_armor.py', encoding='utf-8').read())

SET = 'Voidwarden'
PALETTE = [  # name, linear RGB  (cell order matters: glow far from the crystal so filtering never mixes them)
    ('glow', (0.27, 0.025, 1.00)),       # #8A2BFF void glow: the emissive mask cell
    ('shell', (0.016, 0.011, 0.026)),    # black lacquer with a violet cast
    ('steel', (0.085, 0.030, 0.200)),    # deep violet metal bands (the purple wrap)
    ('leather', (0.025, 0.016, 0.012)),  # straps, belt
    ('dark', (0.020, 0.018, 0.026)),     # under-plates
    ('edge', (0.30, 0.25, 0.42)),        # bright lavender-steel worn rim (bevels)
    ('crystal', (0.10, 0.030, 0.33)),    # #5A2EA8-ish void crystal, solid (a little emissive)
    ('shell2', (0.010, 0.009, 0.013)),   # spare (power-of-two width)
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
# per cell: metalness, roughness, emissive mask
SURF = {'glow': (0.0, 0.3, 1.0), 'shell': (0.7, 0.45, 0.0), 'steel': (0.9, 0.35, 0.0), 'leather': (0.0, 0.8, 0.0),
        'dark': (0.6, 0.5, 0.0), 'edge': (0.95, 0.28, 0.0), 'crystal': (0.25, 0.18, 0.30), 'shell2': (0.7, 0.45, 0.0)}
BEVEL = 0.02

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.fbx(filepath=REPO + '/assets/char/tank/char_tank_rig.fbx')
for o in list(bpy.data.objects):
    if o.name.endswith('_Att'):
        bpy.data.objects.remove(o)


def snap_cells_bm(bm):
    uvl = bm.loops.layers.uv.active; n = len(PALETTE)
    for fc in bm.faces:
        u = sum(l[uvl].uv.x for l in fc.loops) / len(fc.loops)
        c = min(n - 1, max(0, int(u * n)))
        for l in fc.loops:
            l[uvl].uv = ((c * 8 + 4) / (8 * n), 0.5)


def bevel_piece(name, angle=38.0, offset=BEVEL):
    ob = PIECES[name]['obj']; bm = bmesh.new(); bm.from_mesh(ob.data)
    cen = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)

    def outer_edge(e):
        if not e.is_manifold or e.calc_face_angle(0) < math.radians(angle):
            return False
        mid = (e.verts[0].co + e.verts[1].co) / 2
        return any(fc.normal.dot(mid - cen) > 0.35 * (mid - cen).length for fc in e.link_faces)
    edges = [e for e in bm.edges if outer_edge(e)]
    snap_cells_bm(bm)
    if edges:
        res = bmesh.ops.bevel(bm, geom=edges, offset=offset, segments=1, affect='EDGES', profile=0.5,
                              clamp_overlap=True)
        uvl = bm.loops.layers.uv.active; u = (CELL['edge'] * 8 + 4) / (8 * len(PALETTE))
        for fc in res['faces']:  # the bevel strips = the bright worn rim
            for l in fc.loops:
                l[uvl].uv = (u, 0.5)
    bm.to_mesh(ob.data); bm.free(); ob.data.update()


def rows_band(seq):
    return lambda i: CELL[seq[min(i, len(seq) - 1)]]


def gem(name, bone, t, ang, size, depth, tier=1):
    """a faceted void crystal set into a plate: an elongated octahedron on the body surface at (t, ang)"""
    h, u, x, f, L = frame(bone)
    d = (x * math.cos(math.radians(ang)) + f * math.sin(math.radians(ang))).normalized()
    r = max(body_r(bone, t, ang, dt=0.06, cone=12, bones=(bone,)), 0.3) + GAP + 0.12
    c = h + u * (L * t) + d * r
    side = u.cross(d).normalized()
    pts = [c + u * size * 1.35, c + side * size * 0.8, c - u * size * 1.35, c - side * size * 0.8]
    tip = c + d * depth; back = c - d * 0.06
    verts = pts + [tip, back]
    faces = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)]
    cells = [CELL['crystal']] * 4 + [CELL['dark']] * 4
    ob = new_obj(name, verts, faces, cells, bone, tier)
    return ob


def build_set():
    for side in ('Left', 'Right'):
        s = side[0]
        # pauldrons: big stacked cap, flaring out and down; a thin glow seam between the top dome and the lames
        cap(f'Pauldron_{s}', side, 1, lats=[86, 68, 50, 46, 26, 6, -12], lon_arc=(-80, 80), n=13,
            scale=[1.12, 1.14, 1.16, 1.17, 1.2, 1.24, 1.28], gap=0.12, reach=1.25,
            band=rows_band(['steel', 'shell', 'glow', 'shell', 'edge', 'shell', 'steel']))
        # gauntlets (bracers): flared cuff toward the hand, a thin glow ring near the elbow
        tube(f'Bracer_{s}', side + 'LowerArm', [0.36, 0.42, 0.45, 0.62, 0.84, 0.97], 1,
             rows_band(['steel', 'glow', 'shell', 'shell', 'steel']), n=12,
             flare=[1.04, 1.04, 1.04, 1.06, 1.14, 1.24], gap=GAP + 0.02)
        # tassets: front/outer thigh plates hanging from the belt
        arc = (-30, 130) if side == 'Left' else (50, 210)
        tube(f'Tasset_{s}', side + 'UpperLeg', [0.0, 0.16, 0.34, 0.50], 1,
             rows_band(['steel', 'shell', 'shell']), n=9, arc=arc, flare=[1.0, 1.04, 1.08, 1.12], gap=0.07)
        # cuisses: full thigh wrap under the tassets (covers the body's old baked plates)
        tube(f'Cuisse_{s}', side + 'UpperLeg', [0.30, 0.45, 0.70, 0.86], 1,
             rows_band(['steel', 'shell', 'steel']), n=11, gap=GAP + 0.01)
        # knee cop: a pointed plate over the knee with a glow line
        tube(f'Knee_{s}', side + 'LowerLeg', [-0.04, 0.04, 0.07, 0.18], 1,
             rows_band(['edge', 'glow', 'steel']), n=9, arc=(25, 155), flare=[1.10, 1.18, 1.18, 1.06], gap=0.09)
        # greaves: full wrap shin plates
        tube(f'Greave_{s}', side + 'LowerLeg', [0.20, 0.32, 0.50, 0.66], 1,
             rows_band(['steel', 'shell', 'shell']), n=12, flare=[1.02, 1.04, 1.04, 1.06], gap=GAP + 0.02)
        # sabatons: wide, heavy, flared at the ankle
        tube(f'Boot_{s}', side + 'LowerLeg', [0.66, 0.73, 0.86, 1.0], 1,
             rows_band(['steel', 'shell', 'dark']), n=14, flare=[1.22, 1.12, 1.04, 1.02],
             bones=(side + 'LowerLeg', side + 'Foot'))
    # torso
    tube('Belt', 'LowerTorso', [0.55, 0.68, 0.94, 1.08], 1, rows_band(['steel', 'leather', 'steel']), n=12,
         bones=('LowerTorso', 'UpperTorso'), gap=GAP + 0.03)
    tube('Faulds', 'LowerTorso', [0.08, 0.22, 0.38, 0.50], 1, rows_band(['edge', 'shell', 'steel']), n=11,
         arc=(30, 150), flare=[1.16, 1.10, 1.05, 1.02], gap=0.08,
         bones=('LowerTorso', 'LeftUpperLeg', 'RightUpperLeg'))
    tube('Chest', 'UpperTorso', [-0.10, 0.10, 0.36, 0.56, 0.59, 0.76, 0.88], 1,
         rows_band(['steel', 'shell', 'shell', 'glow', 'shell', 'steel']), n=13, arc=(-15, 195), gap=GAP + 0.03,
         flare=[1.0, 1.0, 1.02, 1.03, 1.03, 1.0, 0.97], bones=('UpperTorso', 'LowerTorso'))
    tube('Back', 'UpperTorso', [-0.08, 0.20, 0.48, 0.72, 0.86], 1,
         rows_band(['steel', 'shell', 'dark', 'steel']), n=11, arc=(200, 340), gap=GAP + 0.03,
         bones=('UpperTorso', 'LowerTorso'))
    tube('Gorget', 'UpperTorso', [0.84, 0.90, 0.95, 0.99], 1, rows_band(['shell', 'edge', 'steel']), n=12,
         flare=[1.0, 1.0, 0.94, 0.86], gap=0.06, bones=('UpperTorso', 'Head'))
    gem('Core', 'UpperTorso', 0.40, 90, 0.16, 0.16)


ITEMS = {
    'Pauldrons': (1, ['Pauldron_L', 'Pauldron_R']), 'Bracers': (1, ['Bracer_L', 'Bracer_R']),
    'Tassets': (1, ['Tasset_L', 'Tasset_R']), 'Cuisses': (1, ['Cuisse_L', 'Cuisse_R']), 'Knees': (1, ['Knee_L', 'Knee_R']),
    'Greaves': (1, ['Greave_L', 'Greave_R']), 'Boots': (1, ['Boot_L', 'Boot_R']), 'Belt': (1, ['Belt']),
    'Faulds': (1, ['Faulds']), 'Chest': (1, ['Chest', 'Core']), 'Back': (1, ['Back']), 'Gorget': (1, ['Gorget']),
}
JOINT.update({'Knee': 'LowerLeg', 'Cuisse': 'UpperLeg'})

sample_body(); build_set()
pokes = poke_check()  # before bevel (it reads the outer half of the shell verts)
for n in list(PIECES):
    if n != 'Core':
        bevel_piece(n)
per, cum = budget()
files, _ = export_set(OUT + '/export')

# extra maps in the palette's layout (8 cells x 8 px = 64 x 8)
def write_map(name, idx):
    img = bpy.data.images.new(name, 8 * len(PALETTE), 8, alpha=False); px = []
    for y in range(8):
        for cn, _ in PALETTE:
            v = SURF[cn][idx]
            for x in range(8):
                px += [v, v, v, 1.0]
    img.pixels = px; img.filepath_raw = os.path.join(OUT, 'export', name + '.png'); img.file_format = 'PNG'; img.save()
write_map(f'Set_{SET}_metalness', 0); write_map(f'Set_{SET}_roughness', 1); write_map(f'Set_{SET}_emissive_mask', 2)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f'tank_armor_{SET}.blend'))
import json
json.dump({'per_piece': per, 'cumulative': cum, 'pokes_pct': pokes, 'files': files},
          open(os.path.join(OUT, 'build_report.json'), 'w'), indent=1)
print('ARMOR', json.dumps({'cum': cum, 'pokes': pokes}))

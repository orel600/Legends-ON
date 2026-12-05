# Warrior armour set "Stormguard v2" (ARI, 5.12.2026; Benchmark A, docs/art/art-direction.md section 8, Orel's
# 12-04 reference). Uses the v1 builder's conform tools (art/char/warrior/armor_stormguard/build_armor.py, exec'd
# first by the runner) and replaces the palette, the item list and build_set():
#   * replace, don't stack: fewer, bigger pieces that COVER the body's own pauldrons and bracers (conformed outside
#     them), not a second pad on top;
#   * black shells, a gunmetal edge, CYAN seam lines (their own palette cell = the emissive mask), a RED accent;
#   * every piece bevelled (2 segments) on its hard edges; the cape has two panels, a lining and a shaped hem;
#   * 14 parts, <= 3,000 tris for the whole set (T1-T3 tiers kept: they add coverage, never colours).
import math

import bmesh
from mathutils import Vector

SET = 'StormguardV2'
PALETTE = [  # name, linear RGB. DANA round 4 (N1): the red stripe glowed white-pink because texture filtering and the
    # bevel's blended UVs mixed it with the cyan cell next to it (and the emissive mask's edge). Now the glow cell sits at
    # the far end with dark cells between it and the red, and every face is snapped to one cell centre after the bevel.
    ('glow', (0.075, 0.80, 1.00)),         # cyan seam (#4DE8FF): the emissive mask cell (cell 0)
    ('shell', (0.012, 0.012, 0.016)),      # black shell
    ('steel', (0.075, 0.08, 0.095)),       # gunmetal edge
    ('leather', (0.03, 0.02, 0.016)),      # straps / cape lining
    ('accent', (0.43, 0.006, 0.024)),      # red (#B0122A), solid, never in the mask
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
BEVEL = 0.018

ITEMS = {
    'Bracers': (1, ['Bracer_L', 'Bracer_R']), 'Boots': (1, ['Boot_L', 'Boot_R']), 'Belt': (1, ['Belt']),
    'Pauldrons': (2, ['Pauldron_L', 'Pauldron_R']), 'Chest': (2, ['Chest']), 'Greaves': (2, ['Greave_L', 'Greave_R']),
    'Cape': (3, ['Cape']),      # (no tassets: the body's skirt reads; the budget goes to the bevels)
}


def bevel_piece(name, angle=38.0, offset=BEVEL):
    """2-segment bevel on the piece's hard edges (rims, band corners)"""
    ob = PIECES[name]['obj']; bm = bmesh.new(); bm.from_mesh(ob.data)
    cen = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    def outer_edge(e):                               # only the OUTER skin's hard edges (the rims seen from outside)
        if not e.is_manifold or e.calc_face_angle(0) < math.radians(angle):
            return False
        mid = (e.verts[0].co + e.verts[1].co) / 2
        return any(fc.normal.dot(mid - cen) > 0.35 * (mid - cen).length for fc in e.link_faces)
    edges = [e for e in bm.edges if outer_edge(e)]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=offset, segments=2, affect='EDGES', profile=0.5, clamp_overlap=True)
    snap_cells(bm)
    bm.to_mesh(ob.data); bm.free(); ob.data.update()


def snap_cells(bm):
    """every face samples exactly one palette cell centre (no blended UVs on bevel faces)"""
    uvl = bm.loops.layers.uv.active; n = len(PALETTE)
    for fc in bm.faces:
        u = sum(l[uvl].uv.x for l in fc.loops) / len(fc.loops)
        c = min(n - 1, max(0, int(u * n)))
        for l in fc.loops:
            l[uvl].uv = ((c * 8 + 4) / (8 * n), 0.5)


def cape_v2(name, tier, length=2.5, cols=3, rows_n=4, gap=0.06):
    """two panels (split down the spine), each a thick plate: accent-free black outer, leather lining, gunmetal rims,
    a cyan seam along the inner edges; gathered at the shoulders, falling close down the back, the hem cut in a curve"""
    hU, u, x, f, L = frame('UpperTorso')
    top_t = 0.78; back = max(body_r('UpperTorso', top_t, -90.0, dt=0.2, cone=40), 0.4) + 0.10
    half = max(body_r('UpperTorso', 0.5, 0.0, dt=0.3, cone=20), 0.5) * 0.95
    verts, faces, cells = [], [], []
    for side in (-1, 1):
        base = len(verts); grid = []
        for r in range(rows_n + 1):
            s = r / rows_n; w = half * (0.80 + 0.40 * s)
            z = hU.z + L * top_t - length * s - 0.18 * s * s * 0.5
            yb = hU.y + back + 0.12 * s * s
            row = []
            for c in range(cols + 1):
                k = c / cols                                     # 0 at the spine, 1 at the outer edge
                xc = side * (gap / 2 + (w - gap / 2) * k)
                hem = 0.22 * s * s * (k * k)                     # the outer corners swept up: a curved hem
                fold = 0.05 * s * math.sin(math.pi * 2 * k)
                row.append(Vector((xc, yb + 0.05 * math.cos(math.pi * k / 2) + fold, z + hem)))
            grid.append(row)
        W = cols + 1; n0 = len(verts)
        for row in grid:
            verts += row
        verts += [p + Vector((0, -0.045, 0)) for row in grid for p in row]        # the lining, 0.045 in
        off = (rows_n + 1) * W
        for r in range(rows_n):
            for c in range(cols):
                a, b, cc, d = n0 + r * W + c, n0 + r * W + c + 1, n0 + (r + 1) * W + c + 1, n0 + (r + 1) * W + c
                outer = (a, d, cc, b) if side > 0 else (a, b, cc, d)
                inner = (a + off, b + off, cc + off, d + off) if side > 0 else (a + off, d + off, cc + off, b + off)
                faces.append(outer); cells.append(CELL['glow'] if c == 0 else CELL['shell'])
                faces.append(inner); cells.append(CELL['leather'])
        for r in range(rows_n):                                  # side rims (thickness)
            for c in (0, cols):
                a, d = n0 + r * W + c, n0 + (r + 1) * W + c
                faces.append((a, a + off, d + off, d) if (c == 0) == (side > 0) else (a, d, d + off, a + off)); cells.append(CELL['steel'])
        for r in (0, rows_n):                                    # top / hem rims
            for c in range(cols):
                a, b = n0 + r * W + c, n0 + r * W + c + 1
                fa = (a, b, b + off, a + off) if (r == 0) == (side > 0) else (a, a + off, b + off, b)
                faces.append(fa); cells.append(CELL['steel'] if r == 0 else CELL['accent'])
    return new_obj(name, verts, faces, cells, 'UpperTorso', tier)


def symmetric_shoulders(on):
    """MAX 5.12: the pauldrons came out asymmetric (the Tripo body's own shoulders differ). While they are built, each
    shoulder also sees the other side's body points mirrored, so both conform to the union and match"""
    global _PTS_SAVE
    keys = ('UpperTorso', 'LeftUpperArm', 'RightUpperArm')
    if on:
        _PTS_SAVE = {k: list(PTS[k]) for k in keys}
        mir = lambda pts: [(Vector((-p.x, p.y, p.z)), t) for p, t in pts]
        PTS['UpperTorso'] = _PTS_SAVE['UpperTorso'] + mir(_PTS_SAVE['UpperTorso'])
        PTS['LeftUpperArm'] = _PTS_SAVE['LeftUpperArm'] + mir(_PTS_SAVE['RightUpperArm'])
        PTS['RightUpperArm'] = _PTS_SAVE['RightUpperArm'] + mir(_PTS_SAVE['LeftUpperArm'])
    else:
        PTS.update(_PTS_SAVE)


def build_set():
    symmetric_shoulders(True)
    for side in ('Left', 'Right'):
        # DANA rule 2.3 (seams are lines, never panels): under the red a gunmetal gap, then a THIN cyan line (~3 deg,
        # the chest seams' width), then black to the rim; the 40-deg ring goes to pay for the two new rings
        cap(f'Pauldron_{side[0]}', side, 2, lats=[80, 30, -12, -22, -25, -28, -36], n=8, gap=0.08,
            # QUINN 5.12: Pauldron_L came out inside-out in game (backface-culled: only a red rim sliver showed). The cap's
            # longitude runs the other way on the mirrored side, so the left one walks it reversed to keep the winding
            lon_arc=(-90, 90) if side == 'Right' else (90, -90),
            scale=[1.0, 1.05, 1.06, 1.075, 1.08, 1.085, 1.10],
            # approved spec (MAX 5.12): the red stripe is on the RIGHT pauldron only (the anchor side); the left one is
            # plain gunmetal with just the thin cyan seam line
            band=banded(['shell', 'shell', 'accent', 'steel', 'glow', 'shell'] if side == 'Right'
                        else ['shell', 'shell', 'steel', 'steel', 'glow', 'shell']))
    symmetric_shoulders(False)
    for side in ('Left', 'Right'):
        s = side[0]
        # T1: bracers cover the body's own bracers (elbow to wrist), boots run to the sole
        tube(f'Bracer_{s}', side + 'LowerArm', [0.30, 0.34, 0.90, 0.97], 1,
             banded(['glow', 'shell', 'accent']), n=8, flare=[1.10, 1.06, 1.06, 1.12], gap=0.06)
        tube(f'Boot_{s}', side + 'LowerLeg', [0.64, 0.68, 1.06, 1.25], 1,
             banded(['glow', 'shell', 'steel']), n=8, flare=[1.14, 1.06, 1.04, 1.22],
             bones=(side + 'LowerLeg', side + 'Foot'))
        tube(f'Greave_{s}', side + 'LowerLeg', [0.10, 0.14, 0.62], 2,
             banded(['glow', 'shell']), n=5, arc=(20, 160), gap=GAP + 0.01)
    tube('Belt', 'LowerTorso', [0.52, 0.86, 0.92], 1, banded(['shell', 'accent']), n=8,
         bones=('LowerTorso', 'UpperTorso'))
    tube('Chest', 'UpperTorso', [0.02, 0.06, 0.66, 0.70, 0.84], 2,
         banded(['glow', 'shell', 'glow', 'shell']), n=9, gap=GAP + 0.02,
         flare=[1.0, 1.0, 1.0, 1.0, 0.96], bones=('UpperTorso',))
    cape_v2('Cape', 3)
    for n in list(PIECES):
        if n != 'Cape':
            # the pauldrons' thin seam rings are close together: bevel only their true rims there (budget)
            bevel_piece(n, angle=62.0 if n.startswith('Pauldron') else 38.0)

# Stage-3 crown (ARI, 2.12.2026, MAX): a low-poly circlet in the armour family style, worn by whoever finished
# stage 3 (look only). One crown FITTED PER RIG (heads and hair differ), riding the Head bone like an armour piece.
# Runs on top of the Warrior Stormguard builder (art/char/warrior/armor_stormguard/build_armor.py: body sampling,
# conformed shells, palette, export, poke check) - exec that first, then this file.
# Look: dark gunmetal band with steel rims and a gold middle band, five gold points (the front one tallest), five
# short steel points between them, one cyan glow gem on the brow. About 300 tris (prop cap 2k; hero add-on, kept low).
import math

from mathutils import Vector

SET = 'Crown'
PALETTE = [
    ('shell', (0.030, 0.032, 0.040)),
    ('steel', (0.20, 0.22, 0.26)),
    ('accent', (0.62, 0.40, 0.07)),       # gold
    ('glow', (0.30, 0.95, 1.00)),
    ('leather', (0.06, 0.035, 0.022)),
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}

BAND_T = (0.47, 0.52, 0.57)   # Head-bone fractions of the band rows (above the brow, on the hair); tuned per rig
N = 15                         # band sides (a multiple of 5: points sit on ring vertices)


def head_ring(t, gap):
    """the band ring at fraction t: per angle, the furthest head / hair point + gap"""
    h, u, x, f, L = frame('Head'); c = h + u * (L * t); pts = []
    angs = [90.0 + 360.0 * i / N for i in range(N)]               # vertex 0 = the front (+f)
    rs = [max(body_r('Head', t, a, dt=0.05, cone=14, bones=('Head',)), 0.3) for a in angs]
    rs = smooth_ring(rs, True)
    for a, r in zip(angs, rs):
        d = x * math.cos(math.radians(a)) + f * math.sin(math.radians(a))
        pts.append(c + d * (r + gap))
    return pts, c, u


def build_crown(name, band_t=BAND_T, gap=0.035, front_h=0.42, big_h=0.30, small_h=0.14):
    rows = []
    for t in band_t:
        ring, c, u = head_ring(t, gap); rows.append(ring)
    hi = max(t for t in band_t)
    # the band is a closed shell: steel rim, gold middle, steel rim
    v, fc, cells = shell(rows, True, banded(['steel', 'accent']), thick=0.05)
    top = rows[-1]; c_top = sum(top, Vector()) / N
    # points: wedges standing on the top ring, leaning out a little; gold on the five big ones
    def point(i, height, half, col):
        nonlocal v, fc, cells
        a = top[(i - half) % N]; b = top[(i + half) % N] if half else top[(i + 1) % N]
        mid = top[i]; out = (mid - c_top); out.z = 0; out = out.normalized()
        apex = mid + u * height + out * (height * 0.18)
        inn = lambda p: p + (c_top - p).normalized() * 0.04
        base = len(v); v += [a, b, inn(a), inn(b), apex, inn(apex)]
        fc += [(base + 0, base + 1, base + 4),                     # outer face (normal out)
               (base + 3, base + 2, base + 5),                     # inner face (normal in)
               (base + 2, base + 0, base + 4, base + 5),           # side
               (base + 1, base + 3, base + 5, base + 4)]           # side
        cells += [CELL[col], CELL['shell'], CELL[col], CELL[col]]
    for k in range(5):
        i = 3 * k                                              # 15 sides / 5 points: every 3rd ring vertex
        point(i, front_h if k == 0 else big_h, 1, 'accent')
        point((i + 1) % N, small_h, 0, 'steel')                 # short steel point between two big ones
    # the gem: an octahedron on the brow, in front of the middle band row
    mid_row = rows[len(rows) // 2]; g = mid_row[0]; out = (g - sum(mid_row, Vector()) / N); out.z = 0; out = out.normalized()
    side = u.cross(out).normalized(); gc = g + out * 0.035; r = 0.085      # set into the band face, not floating
    base = len(v)
    v += [gc + u * r * 1.3, gc - u * r * 1.3, gc + side * r, gc - side * r, gc + out * r * 0.9, gc - out * r * 0.4]
    T, B, S1, S2, F, K = range(base, base + 6)
    for p, q in ((S1, F), (F, S2), (S2, K), (K, S1)):
        fc += [(T, q, p), (B, p, q)]; cells += [CELL['glow'], CELL['glow']]
    return new_obj(name, v, fc, cells, 'Head', 1)


def build_set():
    build_crown('Crown_' + CLASS_NAME, band_t=CLASS_BAND.get(CLASS_NAME, BAND_T))


CLASS_NAME = 'Warrior'
CLASS_BAND = {}
ITEMS = {}


def crown_poke(name):
    """% of the band's OUTER-skin vertices inside the head / hair at rest (the shell's first rows; points, inner skin
    and gem excluded - the generic poke_check assumes outer = first half of the vertices, which the crown is not)"""
    ob = PIECES[name]['obj']; M = ob.matrix_world; n = len(BAND_T) * N
    h, u, x, f, L = frame('Head'); inside = 0
    for v in ob.data.vertices[:n]:
        q = M @ v.co - h; t = q.dot(u) / L
        ang = math.degrees(math.atan2(q.dot(f), q.dot(x))); r = math.hypot(q.dot(x), q.dot(f))
        if r < body_r('Head', t, ang, dt=0.03, cone=10, bones=('Head',)):
            inside += 1
    return round(100.0 * inside / n, 1)


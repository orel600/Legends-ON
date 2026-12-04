# Rebuild Orel's 3 picked circles (sheet row2 col3, row4 col2, row4 col3) as exact vector art, Mage only.
# python3 rebuild3.py <outdir>  -> svg/{seal,sigil,radiant}.svg  (white line art, 700-unit frame, render at 2048+)
# Geometry measured from 5x zooms of the reference tiles (centre 350,350, outer ring r~315 in that frame).
#   seal    = row 2 col 3: octagram {8/3}, sun centre, 8 planet/cell glyphs, dotted band with zodiac signs.
#   sigil   = row 4 col 2: the Sigillum Dei layout (public-domain 16th c. design): 40-cell lettered band,
#             heptagram {7/2} drawn as lettered strips, heptagram {7/3}, nested heptagons, pentagram centre.
#   radiant = row 4 col 3: square + diamond in a double ring, cross, spokes to the square/diamond crossings,
#             4 corner rings, 4 brush arcs on the diagonals, 16-spoke centre burst.
import sys, os, math, random, json
OUT = sys.argv[1]; os.makedirs(os.path.join(OUT, 'svg'), exist_ok=True)
C = 350.0
def P(r, a): return (C + r * math.cos(a), C + r * math.sin(a))
def deg(d): return math.radians(d)
def circ(r, w, cx=C, cy=C, fill='none'): return f'<circle cx="{cx:.2f}" cy="{cy:.2f}" r="{r:.2f}" fill="{fill}" stroke="#fff" stroke-width="{w}"/>'
def dot(x, y, r): return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r:.2f}" fill="#fff"/>'
def line(a, b, w): return f'<line x1="{a[0]:.2f}" y1="{a[1]:.2f}" x2="{b[0]:.2f}" y2="{b[1]:.2f}" stroke="#fff" stroke-width="{w}" stroke-linecap="round"/>'
def poly(pts, w, close=True): return f'<{"polygon" if close else "polyline"} points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in pts)}" fill="none" stroke="#fff" stroke-width="{w}" stroke-linejoin="round"/>'
def path(d, w, fill='none', cap='round'): return f'<path d="{d}" fill="{fill}" stroke="#fff" stroke-width="{w}" stroke-linecap="{cap}" stroke-linejoin="round"/>'
def text(s, x, y, size, rot=0, wt='bold', fam='DejaVu Sans'): return f'<text x="{x:.2f}" y="{y:.2f}" font-family="{fam}" font-weight="{wt}" font-size="{size}" fill="#fff" text-anchor="middle" dominant-baseline="central" transform="rotate({rot:.2f} {x:.2f} {y:.2f})">{s}</text>'
def arc(r, a0, a1, w, cx=C, cy=C):
    x0, y0 = cx + r * math.cos(a0), cy + r * math.sin(a0); x1, y1 = cx + r * math.cos(a1), cy + r * math.sin(a1)
    return path(f'M{x0:.2f},{y0:.2f} A{r},{r} 0 {1 if a1 - a0 > math.pi else 0} 1 {x1:.2f},{y1:.2f}', w)
import base64
FONT = base64.b64encode(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'fonts', 'FrankRuhlLibre-Black.ttf'), 'rb').read()).decode()
DEFS = '<defs><style>@font-face{font-family:MageHeb;src:url(data:font/ttf;base64,' + FONT + ') format("truetype");}</style></defs>'
def svg(name, body): open(os.path.join(OUT, 'svg', name + '.svg'), 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 700 700" width="2048" height="2048">{DEFS}{body}</svg>')
def hb(s_, x, y, size, rot=0): return text(s_, x, y, size, rot, '900', 'MageHeb')  # modern Hebrew, scribal face

HEB = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hebrew_glyphs.json')))  # same strokes as the Mage runes
def heb(ch, x, y, size, w, rot=0, script='PH'):
    # letter strokes live in a unit box (x right, y up); rotate by rot degrees about the letter centre
    ca, sa = math.cos(math.radians(rot)), math.sin(math.radians(rot)); out = ''
    for pl in HEB[script][ch]:
        pts = []
        for px, py in pl:
            X, Y = px * size, -py * size; pts.append((x + X * ca - Y * sa, y + X * sa + Y * ca))
        out += poly(pts, w, close=False)
    return out
# ---------------- seal (purple) ----------------
b = [circ(320, 8), circ(274, 5), circ(259, 3.5)]
for k in range(8): x, y = P(297, deg(-90 + k * 45)); b.append(dot(x, y, 8))
rnd = random.Random(7)
for k in range(40): a = deg(rnd.uniform(0, 360)); x, y = P(rnd.uniform(280, 305), a); b.append(dot(x, y, rnd.uniform(1.2, 2.4)))
band = 'הליםובשא'  # band letters between the dots (square script), upright along the ring
for k, ch in enumerate(band): a = -90 - 22.5 - 45 * k; x, y = P(297, deg(a)); b.append(hb(ch, x, y, 40, a + 90))
pts = [P(238, deg(-112.5 + 45 * k)) for k in range(8)]
b.append(poly([pts[(3 * k) % 8] for k in range(8)], 5.5))  # {8/3}
for x, y in pts: b.append(dot(x, y, 9))
b.append(dot(C, C, 33))
for k in range(18): a = deg(k * 20); x0, y0 = P(46, a); x1, y1 = P(60, a); b.append(line((x0, y0), (x1, y1), 6))
b.append(circ(64, 2.2))
# the eight cells hold modern Hebrew letters (our runes), placed where the reference had its signs
G = []
for k, ch in enumerate('אשתברקכח'):
    a = deg(-90 + 45 * k); x, y = P(178, a); G.append(hb(ch, x, y, 64))
svg('seal', ''.join(b + G))

# ---------------- radiant (copper) ----------------
b = [circ(318, 6), circ(303, 4)]
dv = [P(310, deg(a)) for a in (-90, 0, 90, 180)]; b.append(poly(dv, 5))
h = 217; sq = [(C - h, C - h), (C + h, C - h), (C + h, C + h), (C - h, C + h)]; b.append(poly(sq, 5))
b += [line((C, C - 310), (C, C + 310), 4), line((C - 310, C), (C + 310, C), 4)]
dx = 310 - h  # diamond edge meets the square side at |x| = 310 - 217
for sx in (-1, 1):
    for sy in (-1, 1):
        for p in ((C + sx * dx, C + sy * h), (C + sx * h, C + sy * dx)):
            a = math.atan2(p[1] - C, p[0] - C); b.append(line(P(138, a), p, 3.5))
        cx2, cy2 = C + sx * 176, C + sy * 176; b.append(poly([(cx2, cy2 - 30), (cx2 + 30, cy2), (cx2, cy2 + 30), (cx2 - 30, cy2)], 4)); b.append(hb('אשתח'[(sx + 1) + (sy + 1) // 2], cx2, cy2, 34))
for k in range(4):  # brush arcs on the diagonals: several jittered passes make the rough painted stroke
    a0 = deg(45 + 90 * k - 19); a1 = deg(45 + 90 * k + 19); r2 = random.Random(k)
    a0 = deg(45 + 90 * k - 24); a1 = deg(45 + 90 * k + 24)
    for j in range(22): b.append(arc(207 + r2.uniform(-9, 9), a0 + r2.uniform(-.07, .07), a1 + r2.uniform(-.07, .07), r2.uniform(3.5, 8)))
b += [circ(178, 2.5), circ(138, 4), circ(122, 2.5), circ(86, 2), circ(54, 1.8)]
for k, ch in enumerate('אורכחאשברקאורכחאשברק'): a = -90 + k * 18 + 9; x, y = P(158, deg(a)); b.append(hb(ch, x, y, 24, a + 90))
for k in range(12): a = deg(k * 30 + 15); b.append(line(P(30, a), P(122, a), 3))
b.append(dot(C, C, 26))
for a in (0, 90, 180, 270): b.append(line(P(0, deg(a)), P(70, deg(a)), 3))
svg('radiant', ''.join(b))

# ---------------- sigil (Sigillum Dei layout, dense) ----------------
b = [circ(330, 7), circ(306, 2), circ(283, 2.5)]
rnd = random.Random(14); ABC = 'אבגדהוזחטיכלמנסעפצקרשת'
for k in range(40):
    a = deg(-90 + k * 9); b.append(line(P(283, a), P(330, a), 2))
    am = deg(-90 + k * 9 + 4.5); x, y = P(318, am); b.append(hb(ABC[k % 22], x, y, 15, -90 + k * 9 + 4.5 + 90))
    x, y = P(294, am); b.append(hb(rnd.choice(ABC), x, y, 11, -90 + k * 9 + 4.5 + 90))
names = ['צפקיאל', 'צדקיאל', 'כמאל', 'רפאל', 'חניאל', 'מיכאל', 'גבריאל']
def strip(p, q, gap, label, size):
    ux, uy = q[0] - p[0], q[1] - p[1]; L = math.hypot(ux, uy); nx, ny = -uy / L * gap / 2, ux / L * gap / 2
    s = line((p[0] + nx, p[1] + ny), (q[0] + nx, q[1] + ny), 2.2) + line((p[0] - nx, p[1] - ny), (q[0] - nx, q[1] - ny), 2.2)
    ang = math.degrees(math.atan2(uy, ux)); ang = ang + 180 if ang > 90 or ang < -90 else ang
    s += hb(label, (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, size, ang); return s
H7 = [P(283, deg(-90 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(strip(H7[k], H7[(k + 2) % 7], 13, names[k], 11))       # {7/2} as lettered strips
I7 = [P(232, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(line(I7[k], I7[(k + 3) % 7], 2.4))                                 # {7/3}
for r, g, sz in ((176, 13, 8), (128, 11, 7)):                                                   # lettered heptagon bands
    Q = [P(r, deg(-90 + k * 360 / 7)) for k in range(7)]
    for k in range(7): b.append(strip(Q[k], Q[(k + 1) % 7], g, ['אור', 'אש', 'ברק', 'כח', 'אמת', 'שלום', 'חיים'][k], sz + 3))
Q = [P(262, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(strip(Q[k], Q[(k + 1) % 7], 9, ''.join(rnd.choice(ABC) for _ in range(12)), 8))
for k in range(90):
    a = deg(rnd.uniform(0, 360)); rr = rnd.uniform(110, 270); x, y = P(rr, a); b.append(hb(rnd.choice(ABC), x, y, rnd.choice((6, 7, 8)), rnd.uniform(0, 360)))
b.append(poly([P(150, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)], 2))
for k in range(7):  # small marks and numbers scattered in the star cells
    a = deg(-90 + 180 / 7 + k * 360 / 7); x, y = P(255, a); b.append(text('✚', x, y, 13)); x, y = P(205, a); b.append(hb(ABC[k * 3 % 22], x, y, 14))
    x, y = P(205, a + deg(25)); b.append(dot(x, y, 2.4))
b.append(circ(102, 3)); b.append(circ(92, 1.6))
for k in range(60): a = deg(k * 6); b.append(line(P(92, a), P(102, a), 1.2))
pp = [P(90, deg(-90 + k * 72)) for k in range(5)]; b.append(poly([pp[(2 * k) % 5] for k in range(5)], 3.2))
for k in range(5): x, y = P(70, deg(-90 + 36 + k * 72)); b.append(hb('אורכח'[k], x, y, 16))
b.append(text('✚', C, C - 8, 18)); b.append(hb('א', C, C + 16, 16))
svg('sigil', ''.join(b))
print('ok')

# Rebuild Orel's 3 picked circles (sheet row2 col3, row4 col2, row4 col3) as exact vector art, Mage only.
# python3 rebuild3.py <outdir>  -> svg/{seal,sigil,radiant}.svg  (white line art, 700-unit frame, render at 2048+)
# Geometry measured from 5x zooms of the reference tiles (centre 350,350, outer ring r~315 in that frame).
#   seal    = row 2 col 3: octagram {8/3}, sun centre, 8 planet/cell glyphs, dotted band with zodiac signs.
#   sigil   = row 4 col 2: the Sigillum Dei layout (public-domain 16th c. design): 40-cell lettered band,
#             heptagram {7/2} drawn as lettered strips, heptagram {7/3}, nested heptagons, pentagram centre.
#   radiant = row 4 col 3: square + diamond in a double ring, cross, spokes to the square/diamond crossings,
#             4 corner rings, 4 brush arcs on the diagonals, 16-spoke centre burst.
import sys, os, math, random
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
def svg(name, body): open(os.path.join(OUT, 'svg', name + '.svg'), 'w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 700 700" width="2048" height="2048">{body}</svg>')

# ---------------- seal (purple) ----------------
b = [circ(320, 8), circ(274, 5), circ(259, 3.5)]
for k in range(8): x, y = P(297, deg(-90 + k * 45)); b.append(dot(x, y, 8))
rnd = random.Random(7)
for k in range(40): a = deg(rnd.uniform(0, 360)); x, y = P(rnd.uniform(280, 305), a); b.append(dot(x, y, rnd.uniform(1.2, 2.4)))
zod = ['♐', '♓', '♑', '♏', '♌', '♊', '☽', '♈']  # band signs between the dots, read along the ring
for k, s in enumerate(zod): a = -90 - 22.5 - 45 * k + 0; x, y = P(297, deg(a)); b.append(text(s, x, y, 34, a + 90))
pts = [P(238, deg(-112.5 + 45 * k)) for k in range(8)]
b.append(poly([pts[(3 * k) % 8] for k in range(8)], 5.5))  # {8/3}
for x, y in pts: b.append(dot(x, y, 9))
b.append(dot(C, C, 33))
for k in range(18): a = deg(k * 20); x0, y0 = P(46, a); x1, y1 = P(60, a); b.append(line((x0, y0), (x1, y1), 6))
b.append(circ(64, 2.2))
# the eight cell glyphs (custom strokes, placed and sized as in the reference)
G = []
G.append(path('M370,128 A22,22 0 1 0 370,152 L352,152 L352,142', 6))                               # top: G-shaped sign
G.append(path('M498,190 A26,26 0 1 0 498,232 A18,18 0 1 1 498,190 Z', 5, '#fff'))                    # top-right: crescent
G.append(path('M462,214 q10,-16 22,-6 q-4,14 -22,6', 4))
G.append(path('M528,345 q12,-14 24,0 q12,14 24,0 M528,368 q12,-14 24,0 q12,14 24,0', 5))            # right: double wave
G.append(path('M445,465 L495,505 M445,505 L495,465', 6) + path('M478,485 q40,-40 72,-22 q-28,34 -72,22 Z', 4))  # bottom-right: X + leaf
G.append(circ(19, 5.5, 352, 545) + line((338, 559), (312, 585), 5.5) + line((316, 568), (330, 582), 5))   # bottom: Venus (turned)
G.append(circ(24, 5.5, 205, 500) + line((222, 483), (262, 443), 5.5) + line((240, 443), (262, 443), 5.5) + line((262, 443), (262, 465), 5.5) + line((230, 450), (255, 475), 5))  # bottom-left: Mars
G.append(circ(17, 5.5, 132, 350) + ''.join(line(P(0, 0), P(0, 0), 0) for _ in []) + ''.join(line((132 + 22 * math.cos(deg(k * 36)), 350 + 22 * math.sin(deg(k * 36))), (132 + 30 * math.cos(deg(k * 36)), 350 + 30 * math.sin(deg(k * 36))), 5) for k in range(10)) + line((150, 350), (188, 350), 5) + line((172, 338), (172, 362), 5))  # left: rayed sun with cross
G.append(''.join(line((210, 205), (210 + 26 * math.cos(deg(k * 45)), 205 + 26 * math.sin(deg(k * 45))), 6) for k in range(8)) + dot(210, 205, 9))  # top-left: 8-ray star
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
            a = math.atan2(p[1] - C, p[0] - C); b.append(line(P(125, a), p, 3.5))
        b.append(circ(30, 4, C + sx * 178, C + sy * 178)); b.append(dot(C + sx * 178, C + sy * 178, 6))
for k in range(4):  # brush arcs on the diagonals: several jittered passes make the rough painted stroke
    a0 = deg(45 + 90 * k - 19); a1 = deg(45 + 90 * k + 19); r2 = random.Random(k)
    a0 = deg(45 + 90 * k - 28); a1 = deg(45 + 90 * k + 28)
    for j in range(22): b.append(arc(207 + r2.uniform(-9, 9), a0 + r2.uniform(-.07, .07), a1 + r2.uniform(-.07, .07), r2.uniform(3.5, 8)))
b += [circ(128, 4), circ(116, 2.5), circ(72, 2)]
for k in range(16): a = deg(k * 22.5); b.append(line(P(30, a), P(116, a), 3))
b.append(dot(C, C, 26))
for a in (0, 90, 180, 270): b.append(line(P(0, deg(a)), P(70, deg(a)), 3))
svg('radiant', ''.join(b))

# ---------------- sigil (Sigillum Dei layout, dense) ----------------
b = [circ(330, 7), circ(306, 2), circ(283, 2.5)]
rnd = random.Random(14); ABC = 'ABCDEFGHIKLMNOPRSTVZ'
for k in range(40):
    a = deg(-90 + k * 9); b.append(line(P(283, a), P(330, a), 2))
    am = deg(-90 + k * 9 + 4.5); x, y = P(318, am); b.append(text(rnd.choice(ABC), x, y, 12, -90 + k * 9 + 4.5 + 90))
    x, y = P(294, am); b.append(text(str(rnd.randint(1, 30)), x, y, 9, -90 + k * 9 + 4.5 + 90))
names = ['ZAPHKIEL', 'ZADKIEL', 'CUMAEL', 'RAPHAEL', 'HANIEL', 'MICHAEL', 'GABRIEL']
def strip(p, q, gap, label, size):
    ux, uy = q[0] - p[0], q[1] - p[1]; L = math.hypot(ux, uy); nx, ny = -uy / L * gap / 2, ux / L * gap / 2
    s = line((p[0] + nx, p[1] + ny), (q[0] + nx, q[1] + ny), 2.2) + line((p[0] - nx, p[1] - ny), (q[0] - nx, q[1] - ny), 2.2)
    ang = math.degrees(math.atan2(uy, ux)); ang = ang + 180 if ang > 90 or ang < -90 else ang
    s += text(label, (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, size, ang, 'bold', 'DejaVu Sans Mono'); return s
H7 = [P(283, deg(-90 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(strip(H7[k], H7[(k + 2) % 7], 13, ' '.join(names[k]), 8))       # {7/2} as lettered strips
I7 = [P(232, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(line(I7[k], I7[(k + 3) % 7], 2.4))                                 # {7/3}
for r, g, sz in ((176, 13, 8), (128, 11, 7)):                                                   # lettered heptagon bands
    Q = [P(r, deg(-90 + k * 360 / 7)) for k in range(7)]
    for k in range(7): b.append(strip(Q[k], Q[(k + 1) % 7], g, ''.join(rnd.choice(ABC) for _ in range(6)), sz))
Q = [P(262, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)]
for k in range(7): b.append(strip(Q[k], Q[(k + 1) % 7], 9, ''.join(rnd.choice(ABC) for _ in range(14)), 6))
for k in range(90):
    a = deg(rnd.uniform(0, 360)); rr = rnd.uniform(110, 270); x, y = P(rr, a); b.append(text(rnd.choice(ABC + '0123456789'), x, y, rnd.choice((5, 6, 7)), rnd.uniform(0, 360), 'normal'))
b.append(poly([P(150, deg(-90 + 180 / 7 + k * 360 / 7)) for k in range(7)], 2))
for k in range(7):  # small marks and numbers scattered in the star cells
    a = deg(-90 + 180 / 7 + k * 360 / 7); x, y = P(255, a); b.append(text('✚', x, y, 13)); x, y = P(205, a); b.append(text(str(rnd.randint(2, 9)), x, y, 11))
    x, y = P(205, a + deg(25)); b.append(dot(x, y, 2.4))
b.append(circ(102, 3)); b.append(circ(92, 1.6))
for k in range(60): a = deg(k * 6); b.append(line(P(92, a), P(102, a), 1.2))
pp = [P(90, deg(-90 + k * 72)) for k in range(5)]; b.append(poly([pp[(2 * k) % 5] for k in range(5)], 3.2))
for k in range(5): x, y = P(70, deg(-90 + 36 + k * 72)); b.append(text(rnd.choice(ABC), x, y, 12))
b.append(text('✚', C, C - 8, 18)); b.append(text('Ω', C, C + 16, 12))
svg('sigil', ''.join(b))
print('ok')

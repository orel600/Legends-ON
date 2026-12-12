# V4 wave 1, candidate B (lead, model mode): the NEUTRAL Inferno Tsunami as one SOLID curling crest, not two sheets.
# Each lane across the width is a closed crescent: a spiral centre line from the base on the ground, up the wall, over
# the crest and round into the lip, with a thickness that tapers from the base (a heavy wall) to a thin lip tip. Its
# back side is the wave's back, its inner side is the concave face and the barrel. Front toward -X (travel), Z up.
# Shape keys s0..s11 are the wave's life on one topology: swell -> rise -> curl formed -> curl held and thrown while
# travelling -> plunge -> collapse. The ends are smaller crescents nested inside the centre one (scaled about the
# barrel's centre, the base kept on the ground), so the barrel is an open tube that narrows to the ends; the ends lag
# the centre (the break peels outward). Bands of relief roll up the back and over the crest stage by stage.
# Attributes: fx_a = 0 at the base -> 1 at the lip tip (the flow the fire rides), fx_b = 0..1 across the width,
# fx_c = 0 on the back, 1 on the inner face. Studs = metres. Visual 18 wide x ~11 tall (hitbox unchanged: 12 x 9).
import math

W, ZS = 18.0, 11.0 / 9.0
NU, NY = 44, 56

CL = {  # centre line (x, z) at life t, base -> lip tip; drawn at a 9-stud height, scaled by ZS
    0.00: [(3.0, 0), (2.0, .8), (1.0, 1.6), (0, 2.1), (-1.2, 2.3), (-2.4, 2.0), (-3.4, 1.5), (-4.2, .9), (-4.8, .4)],
    0.20: [(2.8, 0), (2.1, 1.8), (1.2, 3.6), (0, 5.0), (-1.4, 5.7), (-2.6, 5.5), (-3.4, 4.8), (-3.7, 3.9), (-3.4, 3.3)],
    0.45: [(2.4, 0), (1.8, 2.6), (0.8, 5.4), (-0.8, 7.8), (-2.8, 8.6), (-4.6, 7.8), (-5.4, 6.0), (-4.8, 4.4), (-3.6, 4.0)],
    0.70: [(2.4, 0), (1.8, 2.8), (0.6, 5.8), (-1.2, 8.2), (-3.4, 9.0), (-5.4, 8.0), (-6.4, 6.0), (-6.0, 4.2), (-4.8, 3.6)],
    0.85: [(2.2, 0), (1.6, 2.4), (0.4, 4.8), (-1.4, 6.6), (-3.6, 7.2), (-5.6, 6.2), (-6.8, 4.2), (-7.2, 2.2), (-7.0, .4)],
    1.00: [(2.0, 0), (1.0, .9), (0, 1.6), (-1.4, 2.0), (-3.0, 2.0), (-4.6, 1.6), (-6.0, 1.1), (-7.2, .6), (-8.0, .2)],
}
T0 = {0.00: .8, 0.20: 1.6, 0.45: 2.2, 0.70: 2.2, 0.85: 2.0, 1.00: 1.0}  # half thickness at the base
TS = sorted(CL)


def smooth(a):
    a = min(1, max(0, a))
    return a * a * (3 - 2 * a)


def at(t):
    t = min(1, max(0, t))
    for a, b in zip(TS, TS[1:]):
        if t <= b:
            f = smooth((t - a) / (b - a))
            pts = [(p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f) for p, q in zip(CL[a], CL[b])]
            return pts, T0[a] + (T0[b] - T0[a]) * f
    return CL[TS[-1]], T0[TS[-1]]


def catmull(pts, s):
    n = len(pts) - 1
    u = min(max(s, 0), 1) * n
    i = min(int(u), n - 1)
    f = u - i
    p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n)]
    return [.5 * (2 * p1[k] + (-p0[k] + p2[k]) * f + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * f * f
                  + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * f ** 3) for k in (0, 1)]


def lane(y):
    e = abs(y) / (W / 2)
    edge = smooth((e - .7) / .3)
    height = 1 - .5 * edge
    lobe = .03 * math.cos(5 * math.pi * y / W) + .025 * math.sin(9.3 * y / W + 1.3) + .015 * math.sin(17.0 * y / W)
    lag = .05 * e + .2 * edge + .015 * math.sin(.45 * y)
    return e, edge, height, lobe, lag


def ring(y, t):
    """The closed crescent of one lane at life t: back side base -> tip, then the inner side tip -> base."""
    e, edge, height, lobe, lag = lane(y)
    pts, t0 = at(t - lag)
    zc = .55 * max(p[1] for p in pts)
    xc = sum(p[0] for p in pts[4:]) / len(pts[4:])
    back, inner = [], []
    for i in range(NU):
        u = i / (NU - 1)
        c = catmull(pts, u)
        d0, d1 = catmull(pts, max(u - .01, 0)), catmull(pts, min(u + .01, 1))
        dx, dz = d1[0] - d0[0], d1[1] - d0[1]
        ln = math.hypot(dx, dz) or 1
        nx, nz = -dz / ln, dx / ln  # points to the inner side (the face / barrel)
        th = (t0 * (1 - u) ** 2.2 + .06) * (1 - .55 * edge)  # heavy at the base, a thin lip
        roll = .28 * math.sin(2 * math.pi * (3.0 * u - 2.5 * t) + .6 * y) * math.sin(math.pi * u)
        w = smooth(u / .45)
        px, pz = pts[0][0], 0.0  # the ends are smaller crescents scaled about the base: the barrel stays open along the whole width
        for side, sgn, extra in ((back, -1, roll), (inner, 1, 0)):
            x = c[0] + sgn * nx * (th + extra)
            z = c[1] + sgn * nz * (th + extra)
            if sgn > 0:  # the inner side spreads forward at the ground into a concave face (the surge in front)
                foot = (1 - smooth(u / .32)) * (t0 / 2.2)
                x -= 4.5 * foot ** 1.5
                z *= 1 - .6 * foot
            x = px + (x - px) * height
            z = (pz + (z - pz) * height) * (1 + lobe * w)
            x += .35 * math.sin(.9 * y + 2.0 * u) * u + .9 * e ** 3
            side.append((x, max(z * ZS, 0.0), u))
    return back + inner[::-1]


def build():
    me = D.meshes.new("FM4_Crest")
    verts, faces = [], []
    ys = [-W / 2 + W * j / (NY - 1) for j in range(NY)]
    R = 2 * NU
    for y in ys:
        for x, z, u in ring(y, .6):
            verts.append((x, y, z))
    for j in range(NY - 1):
        for i in range(R):
            a, b = j * R + i, j * R + (i + 1) % R
            faces.append((a, b, b + R, a + R))
    for cap in (0, NY - 1):  # close the ends (they are tiny: the last lane is a thin crescent)
        faces.append(tuple(cap * R + i for i in (range(R) if cap else range(R - 1, -1, -1))))
    me.from_pydata(verts, [], faces)
    for p in me.polygons:
        p.use_smooth = True
    ob = D.objects.new("FM4_Crest", me)
    put(ob, "03 - Body")
    fa = me.attributes.new("fx_a", "FLOAT", "POINT")
    fb = me.attributes.new("fx_b", "FLOAT", "POINT")
    fc = me.attributes.new("fx_c", "FLOAT", "POINT")
    for j in range(NY):
        for i in range(R):
            k = j * R + i
            u = (i if i < NU else R - 1 - i) / (NU - 1)
            fa.data[k].value, fb.data[k].value, fc.data[k].value = u, j / (NY - 1), 0.0 if i < NU else 1.0
    ob.shape_key_add(name="Basis")
    for k in range(12):
        t = k / 11
        sk = ob.shape_key_add(name=f"s{k}")
        for j, y in enumerate(ys):
            for i, (x, z, u) in enumerate(ring(y, t)):
                sk.data[j * R + i].co = (x, y, z)
    for kb in ob.data.shape_keys.key_blocks[1:]:
        kb.value = 1.0 if kb.name == "s7" else 0.0
    return ob


crest = build()
paint(crest, material("Neutral", (0.5, 0.5, 0.5), roughness=.7))
g = D.objects.get("Ground")
if g is None:
    gm = D.meshes.new("Ground")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=20)
    bm.to_mesh(gm)
    bm.free()
    g = D.objects.new("Ground", gm)
    put(g, "05 - Stage")
    paint(g, material("GroundGrey", (.18, .18, .18), roughness=.9))
result = {"verts": len(crest.data.vertices), "faces": len(crest.data.polygons)}

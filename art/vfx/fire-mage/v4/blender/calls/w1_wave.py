# V4 wave 1 (lead, model mode): the NEUTRAL Inferno Tsunami wave, a shape study before any fire.
# Two sheets on one profile rig, front toward -X (the direction it travels), Z up, width along Y:
#   FM4_WaveBody : back toe -> back slope -> crest -> lip thrown forward -> curl tip turning back in (the plunging lip)
#   FM4_WaveFace : front toe -> concave face -> up into the hollow pocket under the lip
# Each sheet carries shape keys s0..s11, the wave's life on one topology: swell -> steepen -> lip throws -> plunge
# -> collapse into a spreading surge. Across the width the crest is three lobes, lower at the ends, and the ends lag
# the centre in time (the break peels outward). Bands of relief roll over the crest stage by stage (internal motion),
# and attribute fx_a (0 at the back toe -> 1 at the curl tip) is the flow coordinate the fire will ride later.
# Sizes in metres = studs: height 9, width 12 (MageKitConfig.Tsunami Height / Width).
import math

H, W = 9.0, 18.0  # the visual is wider than the 12-stud hitbox (MageKitConfig.Tsunami Width 12, unchanged)
ZS, XS = 11.0 / 9.0, 1.1  # visual height 11 studs (hitbox Height 9 unchanged); profiles are drawn at 9
NS, NY = 72, 56  # samples along the profile, across the width

# Key profiles (x forward = -X, z up), back toe -> curl tip, at life t
BODY = {
    0.00: [(4.5, 0), (3.4, .5), (2.2, 1.3), (1.0, 2.2), (0, 2.8), (-1.5, 3.0), (-2.8, 2.4), (-3.6, 1.6), (-4.2, .9), (-4.8, .3)],
    0.20: [(4.5, 0), (3.4, 1.4), (2.4, 3.3), (1.2, 5.2), (-0.2, 6.5), (-1.8, 6.9), (-3.2, 6.4), (-4.0, 5.4), (-4.1, 4.4), (-3.6, 3.9)],
    0.45: [(4.5, 0), (3.6, 2.2), (2.6, 5.0), (1.2, 7.6), (-0.6, 9.2), (-2.6, 9.4), (-4.6, 8.4), (-5.8, 6.4), (-5.6, 4.6), (-4.4, 4.0)],
    0.70: [(4.5, 0), (3.6, 2.3), (2.6, 5.2), (1.2, 7.9), (-0.6, 9.6), (-2.8, 9.9), (-5.0, 9.0), (-6.5, 6.8), (-6.6, 4.6), (-5.6, 3.6)],
    0.85: [(4.5, 0), (3.4, 1.6), (2.2, 4.0), (0.8, 6.3), (-1.0, 7.8), (-3.2, 8.0), (-5.2, 7.0), (-6.6, 5.0), (-7.3, 2.6), (-7.2, .6)],
    1.00: [(4.5, 0), (3.2, .6), (2.0, 1.4), (0.6, 2.3), (-1.0, 2.8), (-3.0, 2.7), (-5.0, 2.1), (-6.6, 1.3), (-7.4, .6), (-7.8, .2)],
}
FACE = {
    0.00: [(-7, 0), (-6.2, .05), (-5.6, .12), (-5.2, .2), (-4.9, .26), (-4.8, .3)],
    0.20: [(-7, 0), (-5.4, .3), (-4.0, 1.0), (-3.0, 2.0), (-2.0, 3.4), (-1.0, 5.0)],
    0.45: [(-7, 0), (-5.4, .3), (-3.8, 1.0), (-2.4, 2.4), (-1.0, 4.6), (0.4, 8.2)],
    0.70: [(-7, 0), (-5.4, .3), (-3.8, 1.0), (-2.4, 2.4), (-1.0, 4.8), (0.2, 8.4)],
    0.85: [(-7.5, 0), (-5.8, .3), (-4.2, 1.0), (-2.8, 2.4), (-1.6, 4.4), (-0.8, 6.6)],
    1.00: [(-7, 0), (-5.2, .3), (-3.7, .9), (-2.7, 1.5), (-2.3, 2.0), (-2.4, 2.4)],
}
TS = sorted(BODY)


def smooth(a):
    a = min(1, max(0, a))
    return a * a * (3 - 2 * a)


def key_at(table, t):
    t = min(1, max(0, t))
    for a, b in zip(TS, TS[1:]):
        if t <= b:
            f = smooth((t - a) / (b - a))
            return [(p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f) for p, q in zip(table[a], table[b])]
    return table[TS[-1]]


def catmull(pts, s):
    n = len(pts) - 1
    u = s * n
    i = min(int(u), n - 1)
    f = u - i
    p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n)]
    return tuple(.5 * (2 * p1[k] + (-p0[k] + p2[k]) * f + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * f * f
                       + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * f ** 3) for k in (0, 1))


def lane(y):
    """Across the width: a wide wall with a near-level crest; only the outer fifth falls away and lags (the break
    peels outward from the centre); five uneven crest lobes; the lip throws a little less far at the ends."""
    e = abs(y) / (W / 2)
    edge = smooth((e - .78) / .22)
    height = 1 - .6 * edge  # only the last fifth shrinks; the ends are smaller copies of the hook (scaled about the back toe): an open, peeling barrel
    lobe = .07 * math.cos(5 * math.pi * y / W) + .05 * math.sin(9.3 * y / W + 1.3) + .03 * math.sin(17.0 * y / W)
    lag = .05 * e + .22 * edge + .015 * math.sin(.45 * y)
    reach = 1 - .3 * edge
    return height, lag, reach, lobe


def point(table, s, y, t, relief):
    height, lag, reach, lobe = lane(y)
    prof = key_at(table, t - lag)
    x, z = catmull(prof, s)
    crest = math.sin(math.pi * min(1, max(0, (s - .35) / .65)))  # lobes shape the crest and lip only, not the whole wall
    # the ends are smaller copies of the hook nested inside it, scaled about the barrel's centre (the back toe and the
    # front toe stay on the ground): the barrel becomes a tube that narrows to the ends and stays open at its mouth
    zc = .5 * max(q[1] for q in key_at(BODY, t - lag))
    px = 4.5 * (1 - crest) + -3.0 * crest
    x = px + (x - px) * height
    z = (z * height + zc * (1 - height) * crest) * (1 + lobe * crest)
    # rolling bands: relief that travels over the profile as the wave lives (internal motion, not a scale)
    band = relief * math.sin(2 * math.pi * (4.0 * s - 2.5 * t) + .6 * y) * math.sin(math.pi * s)
    # a curl's ridge runs slightly diagonal across the width (organic, not extruded)
    x += .35 * math.sin(.9 * y + 2.0 * s) * s
    x += .9 * (abs(y) / (W / 2)) ** 3  # a shallow crescent in plan: the centre leads, the ends trail
    return Vector((x * XS, y, max((z + band) * ZS, 0.0)))


def sheet(name, table, relief):
    me = D.meshes.new(name)
    verts, faces = [], []
    for j in range(NY):
        y = -W / 2 + W * j / (NY - 1)
        for i in range(NS):
            verts.append(point(table, i / (NS - 1), y, .6, relief))
    for j in range(NY - 1):
        for i in range(NS - 1):
            a = j * NS + i
            faces.append((a, a + 1, a + NS + 1, a + NS))
    me.from_pydata([tuple(v) for v in verts], [], faces)
    for p in me.polygons:
        p.use_smooth = True
    ob = D.objects.new(name, me)
    put(ob, "03 - Body")
    flow = me.attributes.new("fx_a", "FLOAT", "POINT")
    across = me.attributes.new("fx_b", "FLOAT", "POINT")
    for j in range(NY):
        for i in range(NS):
            flow.data[j * NS + i].value = i / (NS - 1)
            across.data[j * NS + i].value = j / (NY - 1)
    ob.shape_key_add(name="Basis")
    for k in range(12):
        t = k / 11
        sk = ob.shape_key_add(name=f"s{k}")
        for j in range(NY):
            y = -W / 2 + W * j / (NY - 1)
            for i in range(NS):
                sk.data[j * NS + i].co = point(table, i / (NS - 1), y, t, relief)
    sol = ob.modifiers.new("Depth", "SOLIDIFY")
    sol.thickness = .35
    sol.offset = 0
    return ob


grey = material("Neutral", (0.5, 0.5, 0.5), roughness=.7)
body = sheet("FM4_WaveBody", BODY, .32)
face = sheet("FM4_WaveFace", FACE, .10)
paint([body, face], grey)
for ob in (body, face):
    for k in ob.data.shape_keys.key_blocks[1:]:
        k.value = 1.0 if k.name == "s7" else 0.0  # show the peak (t = 0.64) while blocking (new keys start at 1 in 5.3)
ground = D.meshes.new("Ground")
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=20)
bm.to_mesh(ground)
bm.free()
g = D.objects.new("Ground", ground)
put(g, "05 - Stage")
paint(g, material("GroundGrey", (.18, .18, .18), roughness=.9))
result = {"body": len(body.data.vertices), "face": len(face.data.vertices), "keys": len(body.data.shape_keys.key_blocks)}

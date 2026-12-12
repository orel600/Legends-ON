# V5 wave structure (lead, model mode): FM5_Wave, one continuous C-shaped rolling wave, silhouette from Flow ref 188
# (mirrored so the crest breaks forward, away from the caster), measured off refs/v3/ref188_wave_mask.png
# (crest 13 studs over the ground; 1 px = 0.0422 studs). Replaces FM4_Crest's bending sheet.
# Cross-section per lane = the BACK surface (ground behind -> over the crest -> lip tip) and the INNER surface (front
# toe on the ground -> the foot -> under the hollow -> lip tip); the body is everything between them (thick behind,
# thin at the lip), so the game can fill it with nested flame shells. 5 key cross-sections across the life
# (mound -> rising wall -> the C of ref 188 -> wound further -> lip plunging -> collapse) are resampled by arc length
# and blended into 12 shape keys s0..s11. Across the 16-stud width: the centre leads, the ends lag, run lower and
# curl later (a real wave's crest line), with a smooth low-frequency waver so no two lanes match.
# Axes: x = -forward (front -X), y = width, z = up. 1 Blender unit = 1 stud.
import math

NL, NU = 33, 44  # lanes across the width; samples per surface (back, inner)
W = 22.0  # wide enough to read as a wall from behind the caster (Tsunami Width 12 -> 20)


def catmull(pts, n=200):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(n // (len(pts) - 1) + 1):
            t = k / (n // (len(pts) - 1) + 1)
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                   + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    out.append(pts[-1])
    return out


def resample(pts, n):
    c = catmull(pts)
    d = [0.0]
    for a, b in zip(c, c[1:]):
        d.append(d[-1] + math.dist(a, b))
    L, out, j = d[-1], [], 0
    for i in range(n):
        s = L * i / (n - 1)
        while j < len(d) - 2 and d[j + 1] < s:
            j += 1
        t = (s - d[j]) / max(d[j + 1] - d[j], 1e-9)
        out.append((c[j][0] + (c[j + 1][0] - c[j][0]) * t, c[j][1] + (c[j + 1][1] - c[j][1]) * t))
    return out


# (forward f, up z) key cross-sections; back = ground behind -> lip, inner = front toe -> lip
K = [
    (0.00, [(-6, 0), (-4.5, 1.1), (-2.5, 2.1), (0, 2.5), (2, 2.2), (3.2, 1.6)],
           [(4.6, 0), (4.2, 0.6), (3.6, 1.2), (3.2, 1.6)]),
    (0.22, [(-10, 0), (-8.6, 2.6), (-6.4, 5.6), (-3.4, 8.2), (0, 9.1), (2.8, 8.4), (4.3, 6.9)],
           [(8.2, 0), (6.8, 1.0), (5.4, 2.2), (4.5, 3.8), (4.3, 5.5), (4.3, 6.9)]),
    # the C of ref 188, mirrored, read off qa --ref's overlay: crest 13 at f 0, the outer arc furthest forward
    # (f 7.6) at z 7-8, a small high hollow (f 2.2-5.6, z 4-7.2) closed below by the lip that drops forward-down
    # onto the foot (tip f 6.3 z 3.6, a gap of ~0.6 over the foot: the opening faces forward-down)
    (0.50, [(-13, 0), (-12.4, 1.6), (-11, 4.5), (-9.2, 7.5), (-8.0, 9.2), (-5.5, 11.3), (-2.1, 13.0), (0, 12.9),
            (3.0, 12.5), (5.4, 11.2), (7.0, 9.6), (7.6, 7.8), (7.6, 6.0), (7.2, 4.6), (6.3, 3.6)],
           [(12.2, 0), (10.4, 1.0), (8.6, 2.0), (6.8, 2.8), (5.0, 3.4), (3.2, 3.9), (2.2, 4.8), (2.1, 6.0), (2.8, 7.0),
            (4.0, 7.2), (5.0, 6.7), (5.6, 5.6), (5.9, 4.4), (6.3, 3.6)]),
    (0.72, [(-13, 0), (-12.2, 1.8), (-10.6, 4.8), (-8.6, 7.8), (-6.8, 9.8), (-3.8, 11.8), (-0.2, 12.6), (2.6, 12.4),
            (5.6, 11.4), (7.9, 9.6), (8.8, 7.4), (8.8, 5.2), (8.2, 3.4), (7.4, 2.4)],
           [(14.0, 0), (12.0, 0.8), (9.8, 1.6), (7.8, 2.2), (5.6, 2.8), (3.4, 3.4), (2.0, 4.6), (1.9, 6.2), (2.8, 7.5),
            (4.4, 7.8), (5.9, 7.2), (6.8, 5.8), (7.2, 4.2), (7.4, 2.4)]),
    (0.88, [(-12.5, 0), (-11, 2.6), (-8.5, 6.4), (-5.2, 9.4), (-1.2, 10.9), (2.8, 11.0), (6.6, 9.8), (9.6, 7.4),
            (11.2, 4.6), (11.8, 2.2), (11.9, 0.7)],
           [(15.5, 0), (13.8, 0.5), (11.4, 0.7), (8.6, 0.9), (5.8, 1.5), (4.0, 3.2), (4.2, 5.6), (6.0, 7.1), (8.3, 6.6),
            (9.9, 4.8), (11.0, 2.5), (11.9, 0.7)]),
    (1.00, [(-12, 0), (-8.5, 1.4), (-4, 2.9), (0.5, 3.6), (5, 3.3), (9.5, 2.5), (13.2, 1.4), (15.6, 0.5)],
           [(18.0, 0), (17.2, 0.2), (16.4, 0.35), (15.6, 0.5)]),
]
KEYS = [(t, resample(b, NU), resample(i, NU)) for t, b, i in K]


def at(t):
    t = min(max(t, 0.0), 1.0)
    for (t0, b0, i0), (t1, b1, i1) in zip(KEYS, KEYS[1:]):
        if t <= t1:
            w = (t - t0) / (t1 - t0)
            w = w * w * (3 - 2 * w)
            mix = lambda A, B: [(a[0] + (b[0] - a[0]) * w, a[1] + (b[1] - a[1]) * w) for a, b in zip(A, B)]
            return mix(b0, b1), mix(i0, i1)
    return KEYS[-1][1], KEYS[-1][2]


STAGE_T = [0.0, 0.08, 0.16, 0.24, 0.34, 0.45, 0.55, 0.65, 0.74, 0.83, 0.92, 1.0]


def lane_shape(stage_t, li):
    y = -W / 2 + W * li / (NL - 1)
    e = abs(y) / (W / 2)
    wav = 0.035 * math.sin(y * 0.55 + 1.3) + 0.02 * math.sin(y * 1.3 + 0.4)
    back, inner = at(stage_t - 0.02 * e * e)  # the ends curl later
    hs = (1 - 0.08 * e ** 3) * (1 + wav)  # edges keep the profile (the hollow stays open side-on); flames fade them in game
    lag = 1.2 * e * e
    conv = lambda P: [(-((f if f > 0 else f * 0.7) - lag), y, z * hs) for f, z in P]  # steeper back
    return conv(back) + conv(inner)[::-1]  # 0..NU-1 back base->lip, NU..2NU-1 lip->front toe


import bpy

old = D.objects.get("FM5_Wave")
if old:
    D.objects.remove(old)
PER = 2 * NU
verts = [v for li in range(NL) for v in lane_shape(STAGE_T[6], li)]
faces = []
for li in range(NL - 1):
    for u in range(PER - 1):
        if u == NU - 1:
            continue  # the lip seam: back and inner are separate surfaces
        a, b = li * PER + u, (li + 1) * PER + u
        faces.append((a, a + 1, b + 1, b))
# end caps as strips: back[u] joined to inner[u] (both run base -> lip), so the side-on cross-section is a true
# solid with its hollow left open (a single n-gon filled the hollow)
for li, flip in ((0, False), (NL - 1, True)):
    o0 = li * PER
    for u in range(NU - 1):
        q = (o0 + u, o0 + u + 1, o0 + PER - 2 - u, o0 + PER - 1 - u)
        faces.append(q[::-1] if flip else q)
me = D.meshes.new("FM5_Wave")
me.from_pydata(verts, [], faces)
ob = D.objects.new("FM5_Wave", me)
C.scene.collection.objects.link(ob)
ob.shape_key_add(name="Basis")
for k, st in enumerate(STAGE_T):
    sk = ob.shape_key_add(name=f"s{k}")
    sk.value = 0.0
    co = [v for li in range(NL) for v in lane_shape(st, li)]
    for i, c in enumerate(co):
        sk.data[i].co = c
me.shape_keys.key_blocks["s6"].value = 1.0
for p in me.polygons:
    p.use_smooth = True
ob["fx_layout"] = "33 lanes x (44 back base->lip, 44 inner lip->toe); width 22; s0..s11"
fm4 = D.objects.get("FM4_Crest")
if fm4:
    fm4.hide_set(True)
    fm4.hide_render = True
for nm in ('REF side', 'REF188_side'):
    r = D.objects.get(nm)
    if r:
        r.hide_set(True)
        r.hide_viewport = True
result = {"verts": len(verts), "faces": len(faces), "keys": len(STAGE_T)}

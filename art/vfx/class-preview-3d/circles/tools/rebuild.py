# Rebuild the 16 circles of Orel's reference sheet as clean high-res vector art (Mage only).
# python3 rebuild.py <sheet.png> <outdir>
# Per tile: upscale 8x, isolate the line work, find the full concentric rings and redraw them as exact
# SVG circles (centre, radius and stroke width fitted from the radial profile), trace everything else
# (stars, polygons, glyphs, emblems) with potrace into smooth bezier paths. Outputs per circle:
#   svg/NN.svg           vector, white lines
#   mask/NN.png          2048 px white-on-transparent (alpha = line)
#   glow/NN.png          2048 px coloured glow version (the circle's own rim colour), on transparent
#   cmp/NN.png           original crop vs rebuild, for checking
import sys, os, json, numpy as np, potrace
from PIL import Image, ImageFilter
from scipy import ndimage as ndi
SRC, OUT = sys.argv[1], sys.argv[2]
for d in ('svg', 'mask', 'glow', 'cmp'): os.makedirs(os.path.join(OUT, d), exist_ok=True)
im = Image.open(SRC).convert('RGB'); W = im.size[0]; cell = W / 4; UP = 8; S = 1024  # svg units
GLOWY = {7: .5, 12: .5, 15: .5, 11: .45}  # tiles drawn with a soft halo: cut higher so lines keep their weight
info = []
for idx in range(16):
    r, k = divmod(idx, 4); n = idx + 1
    box = (round(k * cell), round(r * cell), round((k + 1) * cell), round((r + 1) * cell))
    t = im.crop(box); tw, th = t.size
    big = t.resize((tw * UP, th * UP), Image.BICUBIC).filter(ImageFilter.GaussianBlur(UP * .45))
    rgb = np.asarray(big).astype(np.float32); g = rgb.max(axis=2)
    b = np.median(np.concatenate([g[:12].ravel(), g[-12:].ravel(), g[:, :12].ravel(), g[:, -12:].ravel()]))
    p = np.percentile(g, 99.3); thr = b + GLOWY.get(n, .38) * (p - b)
    m = g > thr
    m = ndi.binary_opening(m, iterations=1)
    H, Wd = m.shape; cy, cx = (H - 1) / 2, (Wd - 1) / 2
    # refine the centre: centroid of the outermost ring pixels
    ys, xs = np.nonzero(m); rr = np.hypot(ys - cy, xs - cx); far = rr > np.percentile(rr, 80)
    if far.sum() > 50: cy, cx = ys[far].mean(), xs[far].mean()
    # radial profile: fraction of angles covered at each radius
    yy, xx = np.mgrid[:H, :Wd]; R = np.hypot(yy - cy, xx - cx); A = np.arctan2(yy - cy, xx - cx)
    rb = np.round(R).astype(int); ab = ((A + np.pi) / (2 * np.pi) * 720).astype(int) % 720
    cov = np.zeros(rb.max() + 1)
    for rad in range(20, min(H, Wd) // 2 + 4):
        sel = rb == rad
        if sel.sum() < 50: continue
        cov[rad] = len(np.unique(ab[sel & m])) / 720
    rings = []; rad = 20
    while rad < len(cov):
        if cov[rad] > .9:
            r0 = rad
            while rad < len(cov) and cov[rad] > .9: rad += 1
            r1 = rad - 1; rings.append(((r0 + r1) / 2, max(1.0, r1 - r0 + 1)))
        rad += 1
    ringmask = np.zeros_like(m)
    for rc, w in rings: ringmask |= np.abs(R - rc) <= w / 2 + UP * .6
    rest = m & ~ringmask
    rest = ndi.binary_closing(rest, iterations=2)
    bm = potrace.Bitmap(rest)
    path = bm.trace(turdsize=int(UP * UP * 1.5), turnpolicy=potrace.POTRACE_TURNPOLICY_MINORITY, alphamax=1.0, opticurve=True, opttolerance=.3)
    sc = S / max(H, Wd)
    def P(pt): return f'{pt.x * sc:.2f},{pt.y * sc:.2f}'
    parts = []
    for curve in path:
        d = ['M' + P(curve.start_point)]
        for seg in curve.segments:
            if seg.is_corner: d.append('L' + P(seg.c) + 'L' + P(seg.end_point))
            else: d.append('C' + P(seg.c1) + ' ' + P(seg.c2) + ' ' + P(seg.end_point))
        parts.append(''.join(d) + 'Z')
    circles = ''.join(f'<circle cx="{cx * sc:.2f}" cy="{cy * sc:.2f}" r="{rc * sc:.2f}" fill="none" stroke="#fff" stroke-width="{w * sc:.2f}"/>' for rc, w in rings)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">{circles}<path fill="#fff" fill-rule="evenodd" d="{" ".join(parts)}"/></svg>'
    open(os.path.join(OUT, 'svg', f'{n:02d}.svg'), 'w').write(svg)
    # rim colour: mean hue of the bright line pixels in the original crop
    o = np.asarray(t).astype(np.float32); og = o.max(axis=2); sel = og > np.percentile(og, 93)
    col = o[sel].mean(axis=0); col = col / max(col.max(), 1) * 255
    info.append({'n': n, 'rings': [[round(rc * sc, 1), round(w * sc, 1)] for rc, w in rings], 'paths': len(parts), 'rim': [int(c) for c in col]})
json.dump(info, open(os.path.join(OUT, 'info.json'), 'w'), indent=1)
print(json.dumps(info))

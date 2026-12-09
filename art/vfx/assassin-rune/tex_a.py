# Assassin textures: the approved pick's own art (class-preview-3d assassin.js style C, crimson set; engine.js
# layers and tex/ hexsigil, starsigil, slash) with the Neon Toon look-2 band shader baked in, as tex_m.py:
# black core where l>.8, the set colour where l>.4, a pale white-hot edge where l>.24, cut below.
# Crimson (assassin.js PAL.C): main #ff1a2e, hot = core = #ffffff.
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1]
SRC = sys.argv[2]  # the sample's tex/
os.makedirs(OUT, exist_ok=True)
MAIN = np.array([0xFF, 0x1A, 0x2E]) / 255
HOT = np.array([1.0, 1.0, 1.0])


def hue(col):
    return col / col.max()


def band(m, a, col):
    h = hue(col)
    l = m * a * col.max()
    out = np.zeros(m.shape + (4,))
    core = l > 0.8
    mid = (l > 0.4) & ~core
    edge = (l > 0.24) & ~core & ~mid
    out[core, :3] = 0.012
    out[mid, :3] = np.clip(h * 1.25, 0, 1)
    out[edge, :3] = np.clip((h + 1) * 0.5 * 1.35, 0, 1)
    out[..., 3] = (l > 0.24) * 0.92
    return out


def save_rgba(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'), optimize=True)


def save_mask(m, name):
    m8 = (np.clip(m, 0, 1) * 255).astype(np.uint8)
    w = np.full(m8.shape, 255, np.uint8)
    Image.fromarray(np.dstack([w, w, w, m8]), 'RGBA').save(os.path.join(OUT, name + '.png'), optimize=True)


def sheet2x2(cells):
    cells = [np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8), 'RGBA').resize((512, 512), Image.LANCZOS)) / 255 for c in cells]
    n = 512
    s = np.zeros((n * 2, n * 2, 4))
    for i, c in enumerate(cells):
        y, x = divmod(i, 2)
        s[y * n:(y + 1) * n, x * n:(x + 1) * n] = c
    return s


def lum(path, size=1024):
    return np.asarray(Image.open(path).convert('L').resize((size, size), Image.LANCZOS)) / 255


def blur(m, r):
    im = Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))) / 255


# ---- decals (engine.js decalMat: the image's luminance x colour, glow added): hexsigil + starsigil, banded ----
for nm in ('hexsigil', 'starsigil'):
    m = lum(os.path.join(SRC, nm + '.png'))
    l = np.clip(m * 1.25 + blur(m, 6) * 0.35, 0, 2)
    save_rgba(band(l, 1.05, MAIN), f'a_{nm}')
    save_rgba(band(l, 1.05, HOT), f'a_{nm}_hot')

# ---- shock ring (engine.js ringMat), 2x2 fade levels ----
yy, xx = np.mgrid[0:1024, 0:1024] / 1023 * 2 - 1
u = np.hypot(xx, yy)
w = 0.12 * 1.35
ringm = np.exp(-((u - 0.92) / w) ** 2) + 0.25 * np.clip((u - 0.2) / 0.72, 0, 1) ** 2 * (u < 0.92)
ringm = np.clip(ringm, 0, 1) * (u < 1)
save_rgba(sheet2x2([band(ringm, a, HOT) for a in (1.75, 1.2, 0.8, 0.45)]), 'a_ring_hot')
save_rgba(sheet2x2([band(ringm, a, MAIN) for a in (1.75, 1.2, 0.8, 0.45)]), 'a_ring_main')

# ---- strips for Beams / Trails ----
L, W = 512, 128
ys = np.linspace(-1, 1, W)[:, None]
xs = np.linspace(0, 1, L)[None, :]
beam_m = (np.exp(-(ys * 0.5) ** 2 * 28) + 0.8 * np.exp(-(ys * 0.5) ** 2 * 400)) * np.ones_like(xs)
edge = np.clip(1 - np.abs(ys), 0, 1)
trail_m = (edge ** 1.5) * (1 - xs) ** 1.6 * 1.6
save_rgba(band(np.clip(beam_m, 0, 1.5), 1.2, MAIN), 'a_beam_main')
save_rgba(band(np.clip(beam_m, 0, 1.5), 1.2, HOT), 'a_beam_hot')
save_rgba(band(np.clip(trail_m, 0, 1.5), 1.2, MAIN), 'a_trail_main')
save_rgba(band(np.clip(trail_m, 0, 1.5), 1.2, HOT), 'a_trail_hot')

# ---- the crescent air slash (assassin.js airSlash: a tapered arc, core thread), banded crimson and white ----
n = 1024
yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
r = np.hypot(xx, yy)
ang = np.arctan2(yy, xx)  # -pi..pi
k = np.clip((-ang + 1.3) / 2.6, 0, 1)  # along the arc (+x side, a = -1.3 .. 1.3, image up = +a), 0 tail .. 1 head
thick = 0.014 + 0.032 * np.sin(np.pi * k) ** 0.8
cres = np.exp(-((r - 0.8) / thick) ** 2) * (np.abs(ang) < 1.3) * (0.35 + 0.65 * k)
save_rgba(band(np.clip(cres * 1.5, 0, 1.6), 1.0, MAIN), 'a_crescent_main')
save_rgba(band(np.clip(cres * 1.5, 0, 1.6), 1.0, HOT), 'a_crescent_hot')

# ---- soft glow and the dark core's rim, white masks ----
n2 = 256
yy2, xx2 = np.mgrid[0:n2, 0:n2] / (n2 - 1) * 2 - 1
r2 = np.hypot(xx2, yy2)
save_mask(lum(os.path.join(SRC, 'glow.png'), 256), 'a_glow')
rim = np.clip(np.exp(-((r2 - 0.8) / 0.09) ** 2) * 1.1, 0, 1) * (r2 < 1)
save_mask(rim, 'a_core_rim')
print('done')

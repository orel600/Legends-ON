# Mage textures: the approved pick's own art (class-preview-3d mage.js style A, frost way; engine.js layers;
# circles/orel3 line art; Frank Ruhl Libre Black letters, OFL) with the Neon Toon look-2 band shader baked in
# for the opaque layers, as the Tank's tex4.py and the Warrior's tex_w.py:
# black core where l>.8, the set colour where l>.4, a pale white-hot edge where l>.24, cut below.
# Frost (mage.js ways.frost): main #a6e2ff x gain .5, hot #f2fbff, core #ffffff.
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1]
SRC = sys.argv[2]  # circles + font + the sample's tex/
os.makedirs(OUT, exist_ok=True)
MAIN = np.array([0xA6, 0xE2, 0xFF]) / 255 * 0.5
HOT = np.array([0xF2, 0xFB, 0xFF]) / 255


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


# ---- letters: mage.js loadLetters (8 columns, 170px Frank Ruhl Libre Black in 256px cells, body centred) ----
CHARS = 'אבגדהוזחטיכךלמםנןסעפףצץקרשת✚0123456789\'!'
CELL, COLS = 256, 8
rows = (len(CHARS) + COLS - 1) // COLS
font = ImageFont.truetype(os.path.join(SRC, 'FrankRuhlLibre-Black.ttf'), 170)
try:
    cross_font = ImageFont.truetype('C:/Windows/Fonts/seguisym.ttf', 150)
except OSError:
    cross_font = font
atl = Image.new('L', (COLS * CELL, COLS * CELL), 0)
d = ImageDraw.Draw(atl)
xh = font.getbbox('ה')
body = (xh[3] - xh[1])
for k, c in enumerate(CHARS):
    x, y = (k % COLS) * CELL, (k // COLS) * CELL
    f = cross_font if c == '✚' else font
    bb = d.textbbox((0, 0), c, font=f, anchor='ls')
    # the sample: baseline at cell centre + x-height/2, horizontally centred
    d.text((x + CELL / 2 - (bb[0] + bb[2]) / 2, y + CELL / 2 + body / 2), c, font=f, fill=255, anchor='ls')
g = np.asarray(atl) / 255
g = np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)) / 255
save_mask(g, 'm_glyphs')
# the flare version (a letter driven over 1: the band shader turns its heart black, the rim icy, the halo white)
save_rgba(band(np.clip(g * 1.25 + blur(g, 4) * 0.6, 0, 1.6), 1.6, MAIN), 'm_glyphs_band')
print('glyph rows', rows, 'cells', COLS)

# ---- circles: the 3 orel3 image layers (circMesh: l*1.25 + mipped glow *.35), banded at full strength ----
for nm in ('seal', 'sigil', 'radiant'):
    m = lum(os.path.join(SRC, nm + '.png'))
    l = np.clip(m * 1.25 + blur(m, 6) * 0.35, 0, 2)
    save_rgba(band(l, 1.05, MAIN), f'm_circle_{nm}')

# ---- shock ring (engine.js ringMat: a gaussian band at r=.92 + a soft inner fill), 2x2 fade levels ----
yy, xx = np.mgrid[0:1024, 0:1024] / 1023 * 2 - 1
u = np.hypot(xx, yy)
w = 0.12 * 1.35
ringm = np.exp(-((u - 0.92) / w) ** 2) + 0.25 * np.clip((u - 0.2) / 0.72, 0, 1) ** 2 * (u < 0.92)
ringm = np.clip(ringm, 0, 1) * (u < 1)
save_rgba(sheet2x2([band(ringm, a, HOT) for a in (1.75, 1.2, 0.8, 0.45)]), 'm_ring_hot')
save_rgba(sheet2x2([band(ringm, a, MAIN * 2) for a in (1.75, 1.2, 0.8, 0.45)]), 'm_ring_main')

# ---- strips for Beams / Trails (beamMat: a gaussian across, a hot thread in the middle) ----
L, W = 512, 128
ys = np.linspace(-1, 1, W)[:, None]
xs = np.linspace(0, 1, L)[None, :]
beam_m = (np.exp(-(ys * 0.5) ** 2 * 28) + 0.8 * np.exp(-(ys * 0.5) ** 2 * 400)) * np.ones_like(xs)
edge = np.clip(1 - np.abs(ys), 0, 1)
trail_m = (edge ** 1.5) * (1 - xs) ** 1.6 * 1.6
save_rgba(band(np.clip(beam_m, 0, 1.5), 1.2, MAIN * 2), 'm_beam_main')
save_rgba(band(np.clip(beam_m, 0, 1.5), 1.2, HOT), 'm_beam_hot')
save_rgba(band(np.clip(trail_m, 0, 1.5), 1.2, MAIN * 2), 'm_trail_main')

# ---- pillar (pillarMat: fresnel edge brighter, fading up): a strip seen from the side, bottom = v 1 ----
P = np.linspace(-1, 1, 256)[None, :]
v = np.linspace(1, 0, 512)[:, None]  # top of the image = the pillar's top
fres = (np.abs(P) ** 1.5 + 0.25) * (1 - (1 - v)) * np.clip((v + 0.02) / 0.08, 0, 1)
fres = fres * (np.abs(P) < 1)
save_rgba(band(np.clip(fres * 1.4, 0, 1.5), 1.0, MAIN * 2), 'm_pillar_main')

# ---- soft glow (P.glow) and the dark core's rim, white masks ----
n2 = 256
yy2, xx2 = np.mgrid[0:n2, 0:n2] / (n2 - 1) * 2 - 1
r2 = np.hypot(xx2, yy2)
save_mask(lum(os.path.join(SRC, 'glow.png'), 256), 'm_glow')
rim = np.clip(np.exp(-((r2 - 0.8) / 0.09) ** 2) * 1.1, 0, 1) * (r2 < 1)
save_mask(rim, 'm_core_rim')
print('done')

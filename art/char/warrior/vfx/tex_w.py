# Warrior textures: the approved pick's own art (class-preview-3d tex2.py + tex/*.png, warrior.js WN moves, storm
# way) at 4x, with the Neon Toon look-2 band shader baked in for the opaque layers, exactly as the Tank's tex4.py:
# black core where l>.8, the set colour where l>.4, a pale white-hot edge where l>.24, cut below.
# Warrior palette (warrior.js ways.storm): main #ff1a2e red, hot #4de8ff cyan, core #ffffff, acc #8a2bff purple.
# The cyan (hot) variants of ring / beam / trail and the white-alpha particle masks (smoke, flash, ember) are the
# Tank's uploads (same generator, same cyan #4de8ff): they are reused, not redrawn.
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
SRC = sys.argv[2]  # the sample's tex/ folder (crack.png)
os.makedirs(OUT, exist_ok=True)
RED = np.array([0xFF, 0x1A, 0x2E]) / 255
CYAN = np.array([0x4D, 0xE8, 0xFF]) / 255
WHITE = np.array([1.0, 1.0, 1.0])
GOLD = np.array([0xFF, 0xE9, 0xA0]) / 255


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


# ---- shock ring (the Tank's tex4 ring profile: the sample's ringgrad around a circle) ----
yy, xx = np.mgrid[0:1024, 0:1024] / 1023 * 2 - 1
u = np.hypot(xx, yy)
ringm = np.exp(-((u - 0.75) / 0.08) ** 2) + 0.4 * np.clip((u - 0.3) / 0.45, 0, 1) ** 2 * (u < 0.75)
ringm = np.clip(ringm, 0, 1) * (u < 1)
RING_LEVELS = [1.75, 1.2, 0.8, 0.45]
for nm, col in (('red', RED), ('white', WHITE)):
    save_rgba(sheet2x2([band(ringm, a, col) for a in RING_LEVELS]), f'w_ring_{nm}')

# ---- strips for Beams / Trails ----
L, W = 512, 128
ys = np.linspace(-1, 1, W)[:, None]
xs = np.linspace(0, 1, L)[None, :]
edge = np.clip(1 - np.abs(ys), 0, 1)
beam_m = (edge ** 1.5) * np.ones_like(xs)
trail_m = (edge ** 1.5) * (1 - xs) ** 1.6 * 1.6
for nm, col in (('red', RED), ('white', WHITE), ('gold', GOLD)):
    save_rgba(band(beam_m, 1.2, col), f'w_beam_{nm}')
save_rgba(band(np.clip(trail_m, 0, 1), 1.2, RED), 'w_trail_red')

# ---- dark core rim in red ----
n2 = 512
yy2, xx2 = np.mgrid[0:n2, 0:n2] / (n2 - 1) * 2 - 1
r2 = np.hypot(xx2, yy2)
rim = np.clip(np.exp(-((r2 - 0.8) / 0.09) ** 2) * 1.1, 0, 1) * (r2 < 1)
rim_rgba = np.zeros((n2, n2, 4))
h = hue(RED)
hot = np.exp(-((r2 - 0.8) / 0.035) ** 2)
rim_rgba[..., :3] = h * (1 - hot[..., None] * 0.6) + hot[..., None] * 0.6
rim_rgba[..., 3] = rim
save_rgba(rim_rgba, 'w_core_rim_red')


# ---- decals: the sample's crack (main) and hexsigil (hot), banded, 2x2 fade levels ----
def glowify(img, b=5, k=0.85):
    g = img.filter(ImageFilter.GaussianBlur(b))
    return np.maximum(np.asarray(img) / 255, np.asarray(g) / 255 * k)


def hexsigil(S=2048):
    k = S / 512
    s = Image.new('L', (S, S))
    d = ImageDraw.Draw(s)
    c = S / 2
    for r, w in [(244, 7), (200, 3)]:
        d.ellipse([c - r * k, c - r * k, c + r * k, c + r * k], outline=255, width=int(w * k))
    for kk in (0, 1):
        P = [(c + 200 * k * np.cos(a + kk * np.pi / 6), c + 200 * k * np.sin(a + kk * np.pi / 6)) for a in np.arange(6) * np.pi / 3]
        d.polygon(P, outline=255, width=int(4 * k))
    P = [(c + 115 * k * np.cos(a), c + 115 * k * np.sin(a)) for a in np.arange(6) * np.pi / 3 + np.pi / 6]
    d.polygon(P, outline=255, width=int(5 * k))
    for a in np.arange(6) * np.pi / 3:
        d.line([c, c, c + 200 * k * np.cos(a), c + 200 * k * np.sin(a)], fill=180, width=int(3 * k))
    for a in np.arange(12) * np.pi / 6:
        cx, cy = c + 222 * k * np.cos(a), c + 222 * k * np.sin(a)
        d.ellipse([cx - 7 * k, cy - 7 * k, cx + 7 * k, cy + 7 * k], fill=255)
    d.ellipse([c - 30 * k, c - 30 * k, c + 30 * k, c + 30 * k], outline=255, width=int(5 * k))
    a = glowify(s, 5 * k, 0.9)
    return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)) / 255


DEC_LEVELS = [1.6, 1.1, 0.75, 0.5]
hx = hexsigil()
save_rgba(sheet2x2([band(hx, a, CYAN) for a in DEC_LEVELS]), 'w_hexsigil_cyan')
crack = np.asarray(Image.open(os.path.join(SRC, 'crack.png')).convert('L').resize((1024, 1024), Image.LANCZOS)) / 255
save_rgba(sheet2x2([band(crack, a, RED) for a in DEC_LEVELS]), 'w_crack_red')

# ---- particle masks (white + alpha) at 2x the sample's cells: slash, star (flipbooks), shard (random) ----
n = 256
yy, xx = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
rr = np.hypot(xx, yy)
th = np.arctan2(yy, xx)


def grid(f):
    s = np.zeros((n * 4, n * 4))
    for i in range(16):
        y, x = divmod(i, 4)
        s[y * n:(y + 1) * n, x * n:(x + 1) * n] = f(i / 15)
    return s


def star(p):
    s = np.sin(np.pi * min(1, p * 1.3)) ** 0.6
    rays = np.exp(-np.abs(xx) / (0.03 + 0.02 * s)) * np.exp(-np.abs(yy) / (0.55 * s + 0.05)) + np.exp(-np.abs(yy) / (0.03 + 0.02 * s)) * np.exp(-np.abs(xx) / (0.55 * s + 0.05))
    d = np.exp(-np.abs(xx + yy) / 0.03) * np.exp(-np.abs(xx - yy) / (0.25 * s + 0.02)) + np.exp(-np.abs(xx - yy) / 0.03) * np.exp(-np.abs(xx + yy) / (0.25 * s + 0.02))
    return (rays + 0.45 * d + np.exp(-(rr / (0.12 * s + 0.02)) ** 2)) * s


save_mask(grid(star), 'w_star')


def slash(p):
    r0 = 0.72
    w = 0.16 * (1 - p) ** 0.8 + 0.01
    arc = np.exp(-((rr - r0) / w) ** 2)
    a1 = -2.4 + 3.6 * min(1, p * 1.2 + 0.2)
    m = np.clip((th - (-2.4)) / (a1 + 2.4 + 1e-3), 0, 1)
    mask = (th > -2.4) & (th < a1)
    tip = np.clip(1 - np.abs(th - a1) * 1.5, 0, 1)
    return arc * mask * (0.35 + 0.65 * m) * (1 - p) ** 0.5 + arc * tip * 0.6 * (1 - p)


save_mask(grid(slash), 'w_slash')


def shards():
    S = 1024
    k = S / 512
    s = Image.new('L', (S, S))
    d = ImageDraw.Draw(s)
    for i in range(16):
        y, x = divmod(i, 4)
        cx, cy = x * 128 * k + 64 * k, y * 128 * k + 64 * k
        rg = np.random.default_rng(300 + i)
        L_ = rg.uniform(30, 54) * k
        w_ = rg.uniform(9, 17) * k
        a = rg.uniform(0, np.pi)
        pts = [(0, -L_), (w_, -L_ * 0.2), (w_ * 0.6, L_ * 0.6), (0, L_ * 0.8), (-w_ * 0.7, L_ * 0.4), (-w_, -L_ * 0.3)]
        P = [(cx + px * np.cos(a) - py * np.sin(a), cy + px * np.sin(a) + py * np.cos(a)) for px, py in pts]
        d.polygon(P, fill=140, outline=255, width=int(3 * k))
        d.line([P[0], P[3]], fill=255, width=int(2 * k))
    return glowify(s, 5 * k, 0.8)


save_mask(shards(), 'w_shard')
print('ok', sorted(os.listdir(OUT)))

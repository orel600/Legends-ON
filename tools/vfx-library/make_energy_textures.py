"""Makes the VFX library's own benchmark textures (vfx-library/SharedTextures), procedurally, so they are ours
(no third-party licence). Greyscale + alpha: the game tints them per palette. Roblox flipbooks: 1024x1024, 4x4.

    python tools/vfx-library/make_energy_textures.py [outdir]
"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "vfx-library", "SharedTextures")
rng = np.random.default_rng(7)


def polar(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x = (x + 0.5) / n * 2 - 1
    y = (y + 0.5) / n * 2 - 1
    return np.hypot(x, y), np.arctan2(y, x), x, y


def angular_noise(theta, octaves, seed):
    r = np.random.default_rng(seed)
    v = np.zeros_like(theta)
    for k, amp in octaves:
        ph = r.uniform(0, 2 * np.pi)
        v += amp * np.cos(k * theta + ph)
    return v


def value_noise(n, cells, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells + 1, cells + 1)).astype(np.float32)
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
    return np.asarray(img, np.float32) / 255


def to_img(lum, alpha, n):
    a = np.clip(alpha, 0, 1)
    l = np.clip(lum, 0, 1)
    rgba = np.dstack([l, l, l, a]) * 255
    return Image.fromarray(rgba.astype(np.uint8), "RGBA")


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def sheet(frames, cell=256):
    out = Image.new("RGBA", (cell * 4, cell * 4), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, ((i % 4) * cell, (i // 4) * cell))
    return out


def energy_burst():
    """Toon spike burst: a white-hot core, a grey body band and a hard rim, spikes that shoot out and break up."""
    n = 256
    r, th, _, _ = polar(n)
    spikes = angular_noise(th, [(7, 0.22), (11, 0.16), (17, 0.10), (29, 0.06)], 3)
    spikes = np.maximum(spikes, 0) ** 1.3 * 2.2
    holes = value_noise(n, 10, 5)
    frames = []
    for i in range(16):
        t = i / 15
        grow = 1 - (1 - min(1, t / 0.45)) ** 3
        R = 0.18 + 0.62 * grow
        edge = np.minimum(R * (0.62 + spikes * (1 - 0.5 * t)), 0.9)  # keep alpha off the cell edge (no seams)
        body = r < edge
        core = r < edge * (0.55 - 0.45 * t)
        band = r < edge * 0.82
        lum = np.where(core, 1.0, np.where(band, 0.78, 0.55))
        alpha = body.astype(np.float32)
        # break-up: holes open from the centre outwards late in the life
        if t > 0.45:
            k = (t - 0.45) / 0.55
            cut = holes + (1 - r / max(edge.max(), 1e-3)) * 0.6
            alpha *= (cut > k * 1.35).astype(np.float32)
        alpha *= 1 - smoothstep(0.75, 1.0, t) * 0.6
        a = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
        frames.append(to_img(lum, np.asarray(a, np.float32) / 255, n))
    return sheet(frames)


def toon_smoke():
    """Two-tone cel smoke puff: lit top, shadow bottom, erodes with noise."""
    n = 256
    _, _, x, y = polar(n)
    blobs = [(rng.uniform(-0.35, 0.35), rng.uniform(-0.25, 0.3), rng.uniform(0.22, 0.38)) for _ in range(7)]
    erode = value_noise(n, 8, 11)
    frames = []
    for i in range(16):
        t = i / 15
        s = 0.55 + 0.6 * (1 - (1 - t) ** 2)
        field = np.zeros_like(x)
        for bx, by, br in blobs:
            d = np.hypot(x - bx * s, y - by * s + 0.15 * t) / (br * s)
            field = np.maximum(field, 1 - d)
        inside = field > 0
        lit = (y < -0.05 + 0.2 * field) & (field > 0.25)
        lum = np.where(lit, 0.9, 0.45)
        alpha = inside.astype(np.float32)
        alpha *= (erode * 0.9 + field * 0.6 > t * 1.1).astype(np.float32)
        a = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))
        frames.append(to_img(lum, np.asarray(a, np.float32) / 255, n))
    return sheet(frames)


def impact_lines():
    """Anime radial speed lines: thin tapered wedges with an empty centre."""
    n = 512
    r, th, _, _ = polar(n)
    alpha = np.zeros_like(r)
    rr = np.random.default_rng(13)
    for _ in range(46):
        a0 = rr.uniform(-np.pi, np.pi)
        w = rr.uniform(0.006, 0.022)
        inner = rr.uniform(0.32, 0.6)
        d = np.abs(np.angle(np.exp(1j * (th - a0))))
        taper = w * smoothstep(inner, 1.0, r)
        alpha = np.maximum(alpha, ((d < taper) & (r > inner) & (r < 0.98)).astype(np.float32))
    a = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))
    return to_img(np.ones_like(r), np.asarray(a, np.float32) / 255, n)


def toon_ring():
    """Cel shockwave ring: hard bright outer band, jagged inner edge."""
    n = 512
    r, th, _, _ = polar(n)
    jag = angular_noise(th, [(13, 0.03), (23, 0.02), (41, 0.015)], 17)
    outer = r < 0.96
    inner = r > 0.72 + jag
    alpha = (outer & inner).astype(np.float32)
    lum = np.where(r > 0.86, 1.0, 0.7)
    a = Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    return to_img(lum, np.asarray(a, np.float32) / 255, n)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in [("T_EnergyBurst_4x4", energy_burst), ("T_ToonSmoke_4x4", toon_smoke), ("T_ImpactLines", impact_lines), ("T_ToonRing", toon_ring)]:
        fn().save(os.path.join(OUT, name + ".png"))
        print("wrote", name)

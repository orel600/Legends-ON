# Pack rendered sim frames into one Roblox flipbook atlas (8x8 grid of 128 px = 1024^2, row-major, like Roblox reads).
# pack.py FRAMES_DIR OUT.png --mode fire|smoke [--gain G] [--every N]
#   fire:  emission on black -> alpha = clamp(max(rgb)*gain), colour = rgb/alpha (additive particle draws the original)
#   smoke: straight RGBA from a transparent render; colour bled under zero alpha (no dark fringes)
# Every cell gets a 4 px soft border so no rectangle edge ever shows.
import argparse, os
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("dir")
ap.add_argument("out")
ap.add_argument("--mode", default="fire")
ap.add_argument("--gain", type=float, default=1.0)
ap.add_argument("--every", type=int, default=1)
ap.add_argument("--cell", type=int, default=128)
ap.add_argument("--grid", type=int, default=8)
ap.add_argument("--lift", type=float, default=0.0)  # smoke: colour = lift + (1-lift)*colour (never black)
ap.add_argument("--fadebottom", type=float, default=0.0)  # share of the cell height faded out at the bottom (cut sims)
ap.add_argument("--denoise", type=float, default=0.0)  # smoke: median 3 + gaussian sigma on the frame (low-spp grain)
a = ap.parse_args()
files = sorted(f for f in os.listdir(a.dir) if f.endswith(".png"))[:: a.every][: a.grid * a.grid]
C, G = a.cell, a.grid
idx = np.arange(C)
edge = np.minimum.outer(np.minimum(idx, idx[::-1]), np.minimum(idx, idx[::-1]))
ramp = np.clip(edge / 4.0, 0, 1).astype(np.float32)
A = np.zeros((C * G, C * G, 4), np.float32)
for j, fn in enumerate(files):
    im = Image.open(os.path.join(a.dir, fn))
    if a.denoise > 0:
        from PIL import ImageFilter
        im = im.convert("RGBA").filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.GaussianBlur(a.denoise))
    if a.mode == "fire":
        x = np.asarray(im.convert("RGB").resize((C, C), Image.LANCZOS)).astype(np.float32) / 255
        al = np.clip(x.max(2) * a.gain, 0, 1) * ramp
        col = np.clip(np.where(al[..., None] > 1e-3, x / np.maximum(al[..., None], 1e-3), 0), 0, 1)
    else:
        x = np.asarray(im.convert("RGBA").resize((C, C), Image.LANCZOS)).astype(np.float32) / 255
        al = np.clip(x[..., 3] * a.gain, 0, 1) * ramp
        col = a.lift + (1 - a.lift) * x[..., :3]
    if a.fadebottom > 0:
        yy = np.arange(C, dtype=np.float32) / C
        al = al * np.clip((1 - yy) / a.fadebottom, 0, 1)[:, None]
    r, c = divmod(j, G)
    A[r * C:(r + 1) * C, c * C:(c + 1) * C] = np.dstack([col, al])
zero = A[..., 3] < 0.004
fill = A[~zero, :3].mean(0) if (~zero).any() else np.array([0.5, 0.5, 0.5])
A[zero, :3] = fill
Image.fromarray((A * 255 + 0.5).astype(np.uint8), "RGBA").save(a.out, optimize=True)
print("ATLAS", len(files), "frames ->", a.out, "alpha>0.05 share", float((A[..., 3] > 0.05).mean()))

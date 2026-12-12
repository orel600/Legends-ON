# Pack rendered fire frames (emission on black) into Roblox flipbook atlases.
# pack.py FRAMES_DIR OUT_PREFIX [--cell 256] [--grid 4] [--frames a,b,c...]
# Alpha for additive particles (LightEmission 1): alpha = clamp(max(rgb) * GAIN), colour = rgb / alpha, so the particle
# draws colour * alpha = the original emission. Cells get a soft 3 px border so no rectangle ever shows.
import sys, os, argparse
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("dir")
ap.add_argument("out")
ap.add_argument("--cell", type=int, default=256)
ap.add_argument("--grid", type=int, default=4)
ap.add_argument("--frames", default="")
ap.add_argument("--gain", type=float, default=1.0)
a = ap.parse_args()

files = sorted(f for f in os.listdir(a.dir) if f.endswith(".png"))
if a.frames:
    want = {f"f{int(x):03d}.png" for x in a.frames.split(",")}
    files = [f for f in files if f in want]
C, G = a.cell, a.grid
per = G * G
ramp = np.ones((C, C), np.float32)
b = 4
edge = np.minimum.outer(np.minimum(np.arange(C), np.arange(C)[::-1]), np.minimum(np.arange(C), np.arange(C)[::-1]))
ramp = np.clip(edge / b, 0, 1).astype(np.float32)


def cell(path):
    im = Image.open(path).convert("RGB").resize((C, C), Image.LANCZOS)
    x = np.asarray(im).astype(np.float32) / 255.0
    al = np.clip(x.max(axis=2) * a.gain, 0, 1) * ramp
    col = np.where(al[..., None] > 1e-3, x / np.maximum(al[..., None], 1e-3), 0)
    col = np.clip(col, 0, 1)
    # bleed colour into transparent pixels (no dark fringes under filtering)
    rgba = np.dstack([col, al])
    return rgba


n_atlas = (len(files) + per - 1) // per
outs = []
for k in range(n_atlas):
    A = np.zeros((C * G, C * G, 4), np.float32)
    for j in range(per):
        i = k * per + j
        if i >= len(files):
            break
        r, c = divmod(j, G)
        A[r * C : (r + 1) * C, c * C : (c + 1) * C] = cell(os.path.join(a.dir, files[i]))
    # dilate colour under zero alpha from the cell's mean warm colour
    zero = A[..., 3] < 0.004
    A[zero, :3] = (1.0, 0.55, 0.2)
    p = f"{a.out}_{k + 1}.png"
    Image.fromarray((A * 255 + 0.5).astype(np.uint8), "RGBA").save(p, optimize=True)
    outs.append(p)
print("ATLAS", len(files), "frames ->", outs)

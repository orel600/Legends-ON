# Sim frames (emission on black) -> looping, coloured, alpha-clean flame textures for Beams.
# make_tex.py FRAMES_DIR OUT_DIR --loop 8 --size 512
# Beam U (texture x) runs along the beam: the flame base is at x=0, the tips at x=1. V (texture y) is across the lane.
import os, argparse, json
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("dir"); ap.add_argument("out")
ap.add_argument("--loop", type=int, default=8)
ap.add_argument("--size", type=int, default=512)
ap.add_argument("--crop_bottom", type=int, default=48)
ap.add_argument("--crop_top", type=int, default=0)
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)
fs = sorted(f for f in os.listdir(a.dir) if f.endswith(".png"))
F = [np.asarray(Image.open(os.path.join(a.dir, f)).convert("RGB")).astype(np.float32) / 255 for f in fs]
F = [f[a.crop_top : f.shape[0] - a.crop_bottom] for f in F]  # drop the fuel slab and the empty sky
I = [f.max(axis=2) for f in F]
hi = np.percentile(np.stack(I), 99.9)
I = [np.clip(i / hi, 0, 1) ** 1.35 for i in I]
N, K = len(I), a.loop
L = N - K
loop = []
for i in range(L):
    if i < K:
        w = i / K
        loop.append(I[i] * w + I[i + L] * (1 - w))
    else:
        loop.append(I[i])

# thermal path (ref 188): ember red at the thin edges -> orange body -> gold -> white-hot core
P = np.array([0.0, 0.12, 0.3, 0.5, 0.7, 0.88, 1.0])
C = np.array([[0.30, 0.02, 0.01], [0.55, 0.05, 0.01], [0.85, 0.16, 0.02], [1.0, 0.38, 0.05],
              [1.0, 0.62, 0.16], [1.0, 0.84, 0.45], [1.0, 0.96, 0.82]])


def ramp(x):
    return np.stack([np.interp(x, P, C[:, k]) for k in range(3)], -1)


def window(n, edge):
    t = np.ones(n, np.float32)
    e = int(n * edge)
    r = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, e))
    t[:e] = r; t[-e:] = r[::-1]
    return t


S = a.size
meta = {"frames": L, "variants": []}
for vi, (x0, x1) in enumerate(((0.0, 0.5), (0.5, 1.0))):
    name = f"flame{'AB'[vi]}"
    for k, i in enumerate(loop):
        h, w = i.shape
        c = i[:, int(x0 * w): int(x1 * w)]
        img = Image.fromarray((c * 255).astype(np.uint8)).rotate(-90, expand=True)  # base left, tips right
        x = np.asarray(img.resize((S, S), Image.LANCZOS)).astype(np.float32) / 255
        # ragged side edges: the fade depth wanders along U, so a lane never shows a straight boundary
        u = np.linspace(0, 1, S)
        depth = 0.30 + 0.12 * np.sin(u * 9.0 + vi * 2.1) + 0.06 * np.sin(u * 23.0 + 1.3)
        yy = np.linspace(0, 1, S)[:, None]
        edge = np.minimum(yy, 1 - yy) / depth[None, :]
        win = (np.clip(edge, 0, 1) ** 1.6) * np.minimum(1, np.linspace(0, 1, S) / 0.14)[None, :]
        al = np.clip(x * 1.25, 0, 1) ** 0.9 * win
        col = ramp(x)
        rgba = np.dstack([col, al])
        Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(a.out, f"v8_{name}_{k:02d}.png"))
    meta["variants"].append(name)
json.dump(meta, open(os.path.join(a.out, "meta.json"), "w"))
print("TEX", L, "frames x", meta["variants"])

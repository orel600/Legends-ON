# Sim frames -> horizontally seamless, looping RIM flame textures (base along the bottom edge, tongues pointing up).
# On a Beam the texture's x runs along the curve (Wrap + TextureSpeed: flames stream along the profile) and the
# tongues point across the beam's width, so they break the silhouette.
import os, sys, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
src, out = sys.argv[1], sys.argv[2]
CB, CT, K, OV = 85, 150, 8, 0.18
os.makedirs(out, exist_ok=True)
fs = sorted(f for f in os.listdir(src) if f.endswith(".png"))
I = [np.asarray(Image.open(os.path.join(src, f)).convert("RGB")).astype(np.float32).max(axis=2) / 255 for f in fs]
I = [i[CT : i.shape[0] - CB] for i in I]
hi = np.percentile(np.stack(I), 99.9)
I = [np.clip(i / hi, 0, 1) ** 1.35 for i in I]
N = len(I); L = N - K
loop = [I[i] * (i / K) + I[i + L] * (1 - i / K) if i < K else I[i] for i in range(L)]
P = np.array([0.0, 0.12, 0.3, 0.5, 0.7, 0.88, 1.0])
C = np.array([[0.30, 0.02, 0.01], [0.55, 0.05, 0.01], [0.85, 0.16, 0.02], [1.0, 0.38, 0.05],
              [1.0, 0.62, 0.16], [1.0, 0.84, 0.45], [1.0, 0.96, 0.82]])
ramp = lambda x: np.stack([np.interp(x, P, C[:, k]) for k in range(3)], -1)
for k, i in enumerate(loop):
    h, w = i.shape
    o = int(w * OV)
    seam = i[:, : w - o].copy()
    r = np.linspace(0, 1, o)[None, :]
    seam[:, :o] = i[:, :o] * r + i[:, w - o :] * (1 - r)  # the right end flows into the left start
    x = np.asarray(Image.fromarray((seam * 255).astype(np.uint8)).resize((1024, 512), Image.LANCZOS)).astype(np.float32) / 255
    base = np.minimum(1, np.linspace(1, 0, 512) / 0.1)[:, None]  # soft along the bottom (the surface) edge
    al = np.clip(x * 1.25, 0, 1) ** 0.9 * base
    Image.fromarray((np.dstack([ramp(x), al]) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(out, f"v8_rim_{k:02d}.png"))
print("RIM", L)

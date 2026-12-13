"""Atlas sharpness and smoothness in game: the same view and cast filmed with the 4x4 (256 px cells) and the 8x8
(128 px cells) comet-flame atlas. Over the fall window it finds the flame (warm, bright pixels), measures
  sharpness  = mean |Laplacian| inside the flame mask (higher = more fine detail survives on screen)
  flicker    = mean frame-to-frame change inside the flame mask (higher = more popping between frames)
and writes a side-by-side crop strip.
    python sharp.py A_full.mp4 A_start B_full.mp4 B_start OUT_PREFIX [--from 1.25 --to 1.8]"""
import argparse, json, subprocess
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("a"); ap.add_argument("a0", type=float)
ap.add_argument("b"); ap.add_argument("b0", type=float)
ap.add_argument("out")
ap.add_argument("--from_", "--from", type=float, default=1.25)
ap.add_argument("--to", type=float, default=1.8)
a = ap.parse_args()


def clip(path, t0):
    w, h = 1280, 720
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t0 + a.from_:.3f}", "-t", f"{a.to - a.from_:.3f}", "-i", path,
                          "-vf", f"fps=60,scale={w}:{h}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, h, w, 3).astype(np.float32)


def measure(f):
    lum = f.mean(3)
    mask = (f[..., 0] > 190) & (f[..., 0] - f[..., 2] > 60)
    lap = np.abs(4 * lum[:, 1:-1, 1:-1] - lum[:, :-2, 1:-1] - lum[:, 2:, 1:-1] - lum[:, 1:-1, :-2] - lum[:, 1:-1, 2:])
    m = mask[:, 1:-1, 1:-1]
    sharp = float(lap[m].mean()) if m.any() else 0.0
    d = np.abs(np.diff(lum, axis=0))
    mm = mask[1:] & mask[:-1]
    flick = float(d[mm].mean()) if mm.any() else 0.0
    return sharp, flick, float(mask.mean())


fa, fb = clip(a.a, a.a0), clip(a.b, a.b0)
ra, rb = measure(fa), measure(fb)
res = {"4x4_256px": {"sharpness": round(ra[0], 2), "flicker": round(ra[1], 2), "flame_share": round(ra[2], 4)},
       "8x8_128px": {"sharpness": round(rb[0], 2), "flicker": round(rb[1], 2), "flame_share": round(rb[2], 4)},
       "window_s": [a.from_, a.to]}
json.dump(res, open(a.out + ".json", "w"), indent=1)
print(res)
# strip: 4 moments, A over B, cropped round the flame
n = min(len(fa), len(fb))
idx = np.linspace(0, n - 1, 4).astype(int)
tiles = []
for row in (fa, fb):
    t = []
    for i in idx:
        m = (row[i][..., 0] > 190) & (row[i][..., 0] - row[i][..., 2] > 60)
        ys, xs = np.nonzero(m)
        cy, cx = (int(ys.mean()), int(xs.mean())) if len(ys) else (360, 640)
        y0, x0 = np.clip(cy - 180, 0, 720 - 360), np.clip(cx - 320, 0, 1280 - 640)
        t.append(row[i][y0:y0 + 360, x0:x0 + 640])
    tiles.append(np.concatenate(t, 1))
Image.fromarray(np.concatenate(tiles, 0).astype(np.uint8)).save(a.out + ".jpg", quality=90)

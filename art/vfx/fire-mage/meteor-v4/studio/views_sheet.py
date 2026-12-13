"""Align each view's take on the cast (first frame where warm effect pixels appear) and tile the same cast times
from every view into one labelled sheet.
    python views_sheet.py TAKE_DIR OUT.jpg [--times 0.3,0.6,...] [--views gameplay,front,...]
TAKE_DIR/<view>/M_full.mp4 come from take.sh. Writes OUT.jpg and OUT.json (cast start per view)."""
import argparse, json, os, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ap = argparse.ArgumentParser()
ap.add_argument("take")
ap.add_argument("out")
ap.add_argument("--times", default="0.3,0.6,1.0,1.3,1.6,1.8,1.92,2.0,2.1,2.3,2.7,3.4,4.5,6.5")
ap.add_argument("--views", default="gameplay,front,rear,side,elevated,trajectory")
ap.add_argument("--w", type=int, default=320)
a = ap.parse_args()
times = [float(t) for t in a.times.split(",")]
views = a.views.split(",")
FF = "ffmpeg"


def frames(path, fps=30, w=160):
    h = int(w * 9 / 16)
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", f"fps={fps},scale={w}:{h}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, h, w, 3).astype(np.int16)


def cast_start(path):
    f = frames(path)
    # the driver's sync square (magenta, top-right, 0.1 s) marks the cue; fall back to the first warm pixels
    tr = f[:, : f.shape[1] // 8, -f.shape[2] // 10 :]
    mag = ((tr[..., 0] > 200) & (tr[..., 1] < 70) & (tr[..., 2] > 200)).mean(axis=(1, 2))
    hit = np.where(mag > 0.3)[0]
    if len(hit):
        return hit[0] / 30.0 + 0.05
    warm = ((f[..., 0] > 200) & (f[..., 0] - f[..., 2] > 90)).mean(axis=(1, 2))
    base = np.median(warm[:20])
    hit = np.where(warm > base + 0.0015)[0]
    return (hit[0] / 30.0) if len(hit) else 0.0


def grab(path, t, w):
    h = int(w * 9 / 16)
    raw = subprocess.run([FF, "-v", "error", "-ss", f"{max(t, 0):.3f}", "-i", path, "-frames:v", "1", "-vf", f"scale={w}:{h}",
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    if len(raw) < w * h * 3:
        return Image.new("RGB", (w, h))
    return Image.frombytes("RGB", (w, h), raw[: w * h * 3])


W = a.w
H = int(W * 9 / 16)
LW = 90
sheet = Image.new("RGB", (LW + W * len(times), 22 + H * len(views)), (16, 16, 16))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arial.ttf", 15)
except OSError:
    font = ImageFont.load_default()
starts = {}
for j, t in enumerate(times):
    d.text((LW + j * W + 4, 3), f"+{t:.2f}s", fill=(255, 200, 120), font=font)
for i, v in enumerate(views):
    p = next((os.path.join(a.take, v, f"{m}_full.mp4") for m in "NMn" if os.path.exists(os.path.join(a.take, v, f"{m}_full.mp4"))), "")
    if not os.path.exists(p):
        continue
    t0 = cast_start(p) - 0.05  # the gather glow shows ~0.05 s after the cue
    starts[v] = round(t0, 3)
    d.text((4, 22 + i * H + H // 2 - 8), v, fill=(255, 255, 255), font=font)
    for j, t in enumerate(times):
        sheet.paste(grab(p, t0 + t, W), (LW + j * W, 22 + i * H))
sheet.save(a.out, quality=88)
json.dump({"cast_start_in_M_full": starts, "times": times}, open(os.path.splitext(a.out)[0] + ".json", "w"), indent=1)
print(a.out, starts)

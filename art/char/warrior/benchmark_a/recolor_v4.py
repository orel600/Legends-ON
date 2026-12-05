"""Benchmark A colour map v4 (ARI 5.12; DANA's review via MAX: ~85-90 % of the body read near-black, no mid band).
python recolor_v4.py <color_v3.png> <color_v4.png> [report.png]
Dark pixels split by tint: the navy-black cloth / undersuit (blue-leaning) -> storm navy #22324F, the neutral black
plates -> gunmetal #1A1D24; each keeps its own shading (luma relative to its class mean). Skin, hair, the cyan
seams and the red accent are left exactly as they are."""
import sys

import cv2
import numpy as np

src, dst = sys.argv[1:3]
rep = sys.argv[3] if len(sys.argv) > 3 else None
img = cv2.imread(src, cv2.IMREAD_UNCHANGED); bgr = img[:, :, :3].astype(np.float32)
b, g, r = bgr[:, :, 0], bgr[:, :, 1], bgr[:, :, 2]
v = bgr.max(2); luma = 0.114 * b + 0.587 * g + 0.299 * r
cyan = (b > 120) & (g > 110) & (r < 120)
red = (r > 70) & (r > 1.6 * g) & (r > 1.6 * b)
skin = (r > g) & (g > b) & (r - b > 25) & (v > 60)
dark = (v < 75) & ~cyan & ~red & ~skin
cloth = dark & (b - r > 5)
plate = dark & ~cloth


def tint(mask, hexcol):
    t = np.array([int(hexcol[i:i + 2], 16) for i in (5, 3, 1)], np.float32)          # BGR
    m = luma[mask].mean() if mask.any() else 1.0
    k = np.clip(luma[mask] / max(m, 1.0), 0.55, 1.6)[:, None]
    return np.clip(t[None, :] * k, 0, 255)


out = img.copy(); o = out[:, :, :3].astype(np.float32)
o[cloth] = tint(cloth, '#22324F'); o[plate] = tint(plate, '#1A1D24')
out[:, :, :3] = o.astype(np.uint8)
cv2.imwrite(dst, out)
used = (img[:, :, 3] > 0) if img.shape[2] == 4 else np.ones(v.shape, bool)
tot = max(1, int((dark | cyan | red | skin | (v >= 75)).sum()))
print('cloth -> navy %.1f %% | plates -> gunmetal %.1f %% | cyan %.1f %% | red %.1f %% | skin %.1f %%'
      % tuple(100 * m.sum() / tot for m in (cloth, plate, cyan, red, skin)))
if rep:
    cv2.imwrite(rep, cv2.resize(np.hstack([img[:, :, :3], out[:, :, :3]]), None, fx=0.5, fy=0.5))

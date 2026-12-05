"""Benchmark A colour map v5 (ARI 5.12; DANA round 4 via MAX): a storm-navy (#22324F) undersuit sleeve over the bare
upper arms, shoulder to bracer. Everything else stays as v4.
python recolor_v5.py <color_v4.png> <color_v5.png> <arm_L.json> <arm_R.json> [report.png]
The arm regions come from uv_region.py (upper-arm boxes); inside them only the skin pixels turn navy, keeping their
shading, so the pauldrons, bracers, seams and the hands stay untouched."""
import json
import sys

import cv2
import numpy as np

src, dst, aL, aR = sys.argv[1:5]
rep = sys.argv[5] if len(sys.argv) > 5 else None
img = cv2.imread(src, cv2.IMREAD_UNCHANGED); h, w = img.shape[:2]
mask = np.zeros((h, w), np.uint8)
for path in (aL, aR):
    for p in json.load(open(path)):
        cv2.fillPoly(mask, [np.array([[u * w, (1 - v) * h] for u, v in p], np.int32)], 255)
bgr = img[:, :, :3].astype(np.float32); b, g, r = bgr[:, :, 0], bgr[:, :, 1], bgr[:, :, 2]
v = bgr.max(2); luma = 0.114 * b + 0.587 * g + 0.299 * r
skin = (r > g) & (g > b) & (r - b > 25) & (v > 60) & (mask > 0)
t = np.array([0x4F, 0x32, 0x22], np.float32)                   # #22324F in BGR
k = np.clip(luma[skin] / max(luma[skin].mean(), 1.0), 0.6, 1.5)[:, None]
o = bgr.copy(); o[skin] = np.clip(t[None, :] * k, 0, 255)
out = img.copy(); out[:, :, :3] = o.astype(np.uint8)
cv2.imwrite(dst, out)
print('upper-arm skin -> navy: %d px (region %d px)' % (int(skin.sum()), int((mask > 0).sum())))
if rep:
    cv2.imwrite(rep, cv2.resize(np.hstack([img[:, :, :3], out[:, :, :3]]), None, fx=0.5, fy=0.5))

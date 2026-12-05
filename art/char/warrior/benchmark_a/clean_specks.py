"""Clean the speckled glow lines in one UV region (ARI 5.12; README 'Known limits': the left pauldron's lines).
python clean_specks.py <region.json> <color_in> <emissive_in> <color_out> <emissive_out> [min_px=18]
region.json from uv_region.py. Inside the region, glow-mask blobs smaller than min_px (the specks next to the real
lines) are removed from the emissive mask, and their pixels in the colour map are inpainted from the plate around
them; the real (long) lines stay, closed with a 1 px morphological close so they read as one stroke."""
import json
import sys

import cv2
import numpy as np

reg, cin, ein, cout, eout = sys.argv[1:6]
min_px = int(sys.argv[6]) if len(sys.argv) > 6 else 18
col = cv2.imread(cin, cv2.IMREAD_UNCHANGED); em = cv2.imread(ein, cv2.IMREAD_UNCHANGED)
h, w = col.shape[:2]
mask = np.zeros((h, w), np.uint8)
for p in json.load(open(reg)):
    cv2.fillPoly(mask, [np.array([[u * w, (1 - v) * h] for u, v in p], np.int32)], 255)
mask = cv2.dilate(mask, np.ones((3, 3), np.uint8))
g = em if em.ndim == 2 else em[:, :, 0]
on = ((g > 40) & (mask > 0)).astype(np.uint8)
n, lab, stats, _ = cv2.connectedComponentsWithStats(on, connectivity=8)
speck = np.zeros_like(on)
for i in range(1, n):
    if stats[i, cv2.CC_STAT_AREA] < min_px:
        speck[lab == i] = 1
keep = on & (1 - speck)
keep = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((2, 2), np.uint8)) & (mask > 0)
em2 = em.copy()
region = mask > 0
if em2.ndim == 2:
    em2[region] = np.where(keep[region] > 0, np.maximum(em2[region], 255), 0)
else:
    for c in range(3):
        ch = em2[:, :, c]; ch[region] = np.where(keep[region] > 0, 255, 0); em2[:, :, c] = ch
# colour: inpaint the speck pixels (and a 1 px rim) from the surrounding plate
b, gg, r = col[:, :, 0].astype(int), col[:, :, 1].astype(int), col[:, :, 2].astype(int)
cyan = ((b > 140) & (gg > 130) & (r < 120) & region).astype(np.uint8)          # cyan painted outside a kept line
stray = cyan & (1 - cv2.dilate(keep, np.ones((3, 3), np.uint8)))
print('stray cyan px in the colour map', int(stray.sum()))
rim = cv2.dilate(((speck | stray) > 0).astype(np.uint8) * 255, np.ones((3, 3), np.uint8))
bgr = col[:, :, :3].copy(); fixed = cv2.inpaint(bgr, rim, 3, cv2.INPAINT_TELEA)
col2 = col.copy(); col2[:, :, :3] = fixed
cv2.imwrite(cout, col2); cv2.imwrite(eout, em2)
print('region px', int(region.sum()), '| glow blobs', n - 1, '| specks removed', int(speck.sum()), 'px in',
      int(sum(1 for i in range(1, n) if stats[i, cv2.CC_STAT_AREA] < min_px)), 'blobs')

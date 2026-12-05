"""Tank Benchmark A body maps (ARI 12-05; DANA docs/concept/tank-visual-v2.md, "a black wall with purple cracks").
python tank_paint.py <tank_color_clean.png> <tank_uvregions.json> <out_dir>
Material classes from colour + body region on the re-unwrapped map (reuv2.py), then:
  armour plates (grey-black)   -> void black #141018, metal 0.7 rough 0.4, keeping their shading
  purple bands                 -> mid purple #3A2266 (the mid value band), a thin #C06BFF glowing core line (emissive)
  dark cloth                   -> undersuit #1E1530, metal 0 rough 0.85
  skin outside head and hands  -> undersuit (no bare skin except the face and the hands: the benchmark sleeve rule)
  head: face sharpened; hair, face paint and eyes kept
Writes tank_color.png, tank_roughness.png, tank_metalness.png, tank_emissive_mask.png and a class debug map."""
import json
import sys

import cv2
import numpy as np
from scipy import ndimage

src, regions, out = sys.argv[1:4]
bgr = cv2.imread(src, cv2.IMREAD_COLOR); N = bgr.shape[0]
a = bgr[:, :, ::-1].astype(np.float32) / 255
REG = {n: i + 1 for i, n in enumerate(['Head', 'UpperTorso', 'LowerTorso', 'LeftUpperArm', 'RightUpperArm', 'LeftLowerArm',
                                       'RightLowerArm', 'LeftHand', 'RightHand', 'LeftUpperLeg', 'RightUpperLeg',
                                       'LeftLowerLeg', 'RightLowerLeg', 'LeftFoot', 'RightFoot'])}
R = np.zeros((N, N), np.uint8)
for reg, hgt, uvs in json.load(open(regions)):
    pts = np.array([[u * N, (1 - v) * N] for u, v in uvs], np.int32)
    cv2.fillPoly(R, [pts], REG.get(reg, 2))
used = R > 0
idx = ndimage.distance_transform_edt(~used, return_distances=False, return_indices=True)
R2 = R[idx[0], idx[1]]                                   # the region map grown into the bake margin
HEAD = R2 == REG['Head']; HANDS = np.isin(R2, [REG['LeftHand'], REG['RightHand']])

mx = a.max(2); mn = a.min(2); v = mx; dl = np.maximum(mx - mn, 1e-6); s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
h = np.where(mx == r, ((g - b) / dl) % 6, np.where(mx == g, (b - r) / dl + 2, (r - g) / dl + 4)) * 60
warm = (h >= 8) & (h < 45) & (s > 0.25) & (v > 0.30)
purple = (h >= 235) & (h < 300) & (s > 0.18) & (v > 0.18)
skin = warm & (HEAD | HANDS)
# arms, chest, belly: covered by the undersuit (incl. pale skin at the island edges: the neck showed yellow spikes)
bare = ((h >= 8) & (h < 65) & (s > 0.10) & (v > 0.28)) & ~(HEAD | HANDS)
hair = HEAD & (v < 0.30) & ~purple
plate = ~warm & ~purple & (v >= 0.20) & ~HEAD
cloth = ~warm & ~purple & (v < 0.20) & ~HEAD


def tint(mask, hexcol, k_lo=0.6, k_hi=1.5, base=None):
    t = np.array([int(hexcol[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
    lum = (0.299 * r + 0.587 * g + 0.114 * b)[mask]
    k = np.clip(lum / max(float(lum.mean()), 1e-3), k_lo, k_hi)[:, None] if lum.size else 1
    return np.clip(t[None, :] * k, 0, 1)


o = a.copy()
# yellow-green slivers at the neck (thin triangles sampling the old bake margin): the head's median skin tone
odd = HEAD & (h >= 40) & (h < 110) & (v > 0.35)
if odd.any() and skin.any():
    o[odd] = np.median(a[skin & HEAD], axis=0)
if plate.any():
    o[plate] = tint(plate, '#141018', 0.55, 1.9)
if cloth.any():
    o[cloth] = tint(cloth, '#1E1530', 0.7, 1.4)
if bare.any():
    o[bare] = tint(bare, '#1E1530', 0.75, 1.3)
body_purple = purple & ~HEAD
if body_purple.any():
    o[body_purple] = tint(body_purple, '#3A2266', 0.7, 1.4)
# a thin glowing core line along each purple band (the "purple cracks"), as the Warrior's cyan trim cores
# DANA 6.2: seams on the chest, forearms and legs only; the shoulders / upper arms stay plain (no glow)
NOSEAM = np.isin(R2, [REG['LeftUpperArm'], REG['RightUpperArm'], REG['Head']])
band = body_purple & ~NOSEAM & ndimage.binary_erosion(used, iterations=1)
tdt = ndimage.distance_transform_edt(band)
core = band & (tdt >= 1.5) & (tdt >= ndimage.maximum_filter(tdt, 5) - 0.8)
core = ndimage.binary_dilation(core, iterations=1) & band
lab, nl = ndimage.label(core)
area = np.bincount(lab.ravel(), minlength=nl + 1); area[0] = 0
core &= area[lab] >= 25                                   # no specks (the Warrior's left-pauldron lesson)
GLOW = np.array([0xC0, 0x6B, 0xFF], np.float32) / 255
o[core] = GLOW
emis = core.astype(np.float32)
# face: unsharp + a little contrast on the head's skin (eyes and brows at phone size)
# (inside the island only: at the island edge the blur reads the black padding and the unsharp made yellow spikes)
face = skin & HEAD & ndimage.binary_erosion(used, iterations=4)
blur = cv2.GaussianBlur(o, (0, 0), 2.5)
sharp = np.clip(o + 1.6 * (o - blur), 0, 1)
o[face] = sharp[face]
cv2.imwrite(out + '/tank_color.png', (np.clip(o, 0, 1)[:, :, ::-1] * 255).astype(np.uint8))
rough = np.full(h.shape, 0.75, np.float32); metal = np.zeros(h.shape, np.float32)
rough[plate] = 0.4; metal[plate] = 0.7
rough[cloth | bare] = 0.85
rough[body_purple] = 0.8
rough[skin] = 0.62; rough[hair] = 0.55
rough[core] = 0.5; metal[core] = 0
cv2.imwrite(out + '/tank_roughness.png', (rough * 255).astype(np.uint8))
cv2.imwrite(out + '/tank_metalness.png', (metal * 255).astype(np.uint8))
cv2.imwrite(out + '/tank_emissive_mask.png', (np.clip(emis, 0, 1) * 255).astype(np.uint8))
dbg = np.zeros((N, N, 3), np.uint8)
for m, c in ((plate, (60, 60, 70)), (cloth, (30, 20, 50)), (bare, (255, 0, 255)), (body_purple, (120, 60, 200)),
             (core, (255, 255, 0)), (skin, (120, 170, 240)), (hair, (20, 60, 120))):
    dbg[m] = c
cv2.imwrite(out + '/tank_classes_debug.png', dbg)
tot = max(1, int(used.sum()))
dark = (plate | cloth | bare | hair) & used; mid = (body_purple & ~core | skin) & used
print('dark %.1f %% | mid %.1f %% | glow %.2f %% | bare->undersuit %d px | used %d px'
      % (100 * dark.sum() / tot, 100 * mid.sum() / tot, 100 * (core & used).sum() / tot, int(bare.sum()), tot))

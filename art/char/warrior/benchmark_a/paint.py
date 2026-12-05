# Benchmark A texture pass on the re-unwrapped Warrior map: teal cloth -> storm navy, light plates -> gunmetal,
# bronze trims muted, face sharpened; roughness + metalness maps from the same material classes.
import sys, numpy as np
from PIL import Image, ImageFilter
src, regionmap, outdir = sys.argv[1:4]
img = Image.open(src).convert('RGB'); a = np.asarray(img).astype(np.float32) / 255
R = np.load(regionmap); N = a.shape[0]
mx = a.max(2); mn = a.min(2); v = mx; dl = np.maximum(mx - mn, 1e-6); s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
h = np.where(mx == r, ((g - b) / dl) % 6, np.where(mx == g, (b - r) / dl + 2, (r - g) / dl + 4)) * 60
HEAD, ARMS = (R == 1), np.isin(R, [4, 5, 6, 7, 8, 9])
used = R > 0
# dilate region map into the bake margin so classes cover the padding too
from scipy import ndimage
idx = ndimage.distance_transform_edt(~used, return_distances=False, return_indices=True)
R2 = R[idx[0], idx[1]]; HEAD, ARMS = (R2 == 1), np.isin(R2, [4, 5, 6, 7, 8, 9])
teal = (h >= 165) & (h < 225) & (s > 0.18)
warm = (h >= 15) & (h < 40) & (s > 0.25) & (v > 0.35)
# skin and bronze trims share a hue; split by shape: trims are thin bands (max inner distance <= 6 px),
# skin areas are broad. The head is always skin.
wu = warm & ndimage.binary_erosion(used, iterations=1)
lab_, n_ = ndimage.label(wu)
dt = ndimage.distance_transform_edt(wu)
mxd = np.asarray(ndimage.maximum(dt, lab_, index=np.arange(n_ + 1)))
mxd[0] = 0
thin = wu & (mxd[lab_] <= 12.0)
_, ti = ndimage.distance_transform_edt(~wu, return_indices=True)
thin = warm & thin[ti[0], ti[1]]
skin = warm & (HEAD | ~thin | np.isin(R2, [8, 9]))
trim = warm & ~skin
brown = (h < 20) & (s > 0.25) & (v <= 0.45) | ((h >= 15) & (h < 40) & (v <= 0.35) & (s > 0.25))
hair = brown & HEAD
plate = (s <= 0.22) & (v > 0.45)
dark = (v <= 0.25) & ~teal
def hsv2rgb(H, S, V):
    H = (H % 360) / 60; i = np.floor(H).astype(int) % 6; f = H - np.floor(H)
    p, q, t = V * (1 - S), V * (1 - S * f), V * (1 - S * (1 - f))
    out = np.stack([np.choose(i, [V, q, p, p, t, V]), np.choose(i, [t, V, V, q, p, p]), np.choose(i, [p, p, t, V, V, q])], -1)
    return out
o = a.copy()
# Orel's target (12-04 ref): dark armour, glowing seams in the class colour, max 3 colours (black, cyan, red).
navy = hsv2rgb(np.full_like(h, 226), np.clip(s * 1.1, 0, 0.8), v * 0.55)
o[teal] = navy[teal]
gm = hsv2rgb(np.full_like(h, 222), np.full_like(h, 0.10), 0.12 + (v - 0.45) * 0.45)
o[plate] = gm[plate]
# trims: dark steel band with a cyan glowing core line; tiny trim islands (gems, diamonds) become the red accent
tl, tn = ndimage.label(trim)
area = np.bincount(tl.ravel(), minlength=tn + 1); area[0] = 0
gem = trim & (area[tl] < 220)
band = trim & ~gem
steel = hsv2rgb(np.full_like(h, 222), np.full_like(h, 0.08), 0.16 + v * 0.18)
o[band] = steel[band]
tdt = ndimage.distance_transform_edt(band)
core = band & ndimage.binary_dilation(band & (tdt >= 1.5) & (tdt >= ndimage.maximum_filter(tdt, 5) - 0.8), iterations=1)
CYAN = np.array([77, 232, 255], np.float32) / 255; RED = np.array([176, 18, 42], np.float32) / 255
o[core] = CYAN
o[gem] = RED * (0.75 + 0.5 * v[gem, None])
emis = np.zeros(h.shape, np.float32); emis[core] = 1.0
emis = np.maximum(emis, ndimage.gaussian_filter(emis, 0.7) * 0.6)
# face: unsharp + a little local contrast on the head's skin, so eyes and brows read at phone size
oi = Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8))
sharp = np.asarray(oi.filter(ImageFilter.UnsharpMask(radius=2.5, percent=160, threshold=2))).astype(np.float32) / 255
facem = HEAD & ~hair
o[facem] = sharp[facem]
Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8)).save(outdir + '/warrior_color_v2.png')
rough = np.full(h.shape, 0.75, np.float32); metal = np.zeros(h.shape, np.float32)
rough[dark] = 0.8; rough[teal] = 0.85; rough[skin] = 0.62; rough[hair] = 0.55; rough[brown & ~hair] = 0.75
rough[plate] = 0.35; metal[plate] = 0.8; rough[band] = 0.3; metal[band] = 0.9; rough[core] = 0.5; metal[core] = 0; rough[gem] = 0.25; metal[gem] = 0.2
Image.fromarray((rough * 255).astype(np.uint8)).save(outdir + '/warrior_roughness.png')
Image.fromarray((metal * 255).astype(np.uint8)).save(outdir + '/warrior_metalness.png')
Image.fromarray((np.clip(emis, 0, 1) * 255).astype(np.uint8)).save(outdir + '/warrior_emissive_mask.png')
print('glow area %', round(100 * core.sum() / used.sum(), 2), 'gems', int(gem.sum()))
cls = np.zeros(h.shape + (3,), np.uint8)
for m, c in ((dark, (40, 40, 40)), (teal, (30, 60, 200)), (skin, (240, 170, 120)), (trim, (255, 210, 0)), (plate, (180, 180, 200)), (hair, (120, 60, 20)), (brown & ~hair, (90, 50, 30))):
    cls[m] = c
Image.fromarray(cls).save(outdir + '/warrior_classes_debug.png')
print({k: int(m.sum()) for k, m in dict(teal=teal, skin=skin, trim=trim, plate=plate, hair=hair, dark=dark).items()})

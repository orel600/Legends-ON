# Convert the vfx-designer library pieces the meteor uses into upload-ready RGBA PNGs, plus one code-drawn glow card.
# grey/smoke (L on black) -> white RGB, alpha = L (tinted in Roblox);  fire (colour on black) -> alpha = max(rgb), rgb/alpha;
# soot (dark on white) -> colour kept, alpha from darkness.   python prep_sprites.py OUTDIR
import os, sys
import numpy as np
from PIL import Image

LIB = "C:/Users/orel6/.claude/skills/vfx-designer/assets/library"
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
PIECES = {  # out name: (library file, kind)
    "lib_crater": ("hits/crater.png", "soot"),
    "lib_fire_scorch": ("fire/fire_scorch.png", "fire"),
    "lib_shockwave_sheet": ("explosions/shockwave_sheet.png", "grey"),
    "lib_dust_burst_sheet": ("earth/dust_burst_sheet.png", "grey"),
    "lib_embers": ("particles/embers.png", "grey"),
    "lib_fire_flash": ("fire/fire_flash.png", "fire"),
    "lib_fire_sparks": ("fire/fire_sparks.png", "fire"),
    "lib_smoke_soft_sheet": ("smoke/smoke_soft_sheet.png", "grey"),
}


def save(arr, name):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png", optimize=True)
    print(name, arr.shape)


for name, (f, kind) in PIECES.items():
    im = Image.open(f"{LIB}/{f}")
    if kind == "grey":
        l = np.asarray(im.convert("L")).astype(np.float32) / 255
        arr = np.dstack([np.ones_like(l)] * 3 + [l])
    elif kind == "fire":
        x = np.asarray(im.convert("RGB")).astype(np.float32) / 255
        a = x.max(2)
        col = np.where(a[..., None] > 1e-3, x / np.maximum(a[..., None], 1e-3), 0)
        arr = np.dstack([col, a])
    else:  # soot
        l = np.asarray(im.convert("L")).astype(np.float32) / 255
        a = np.clip((1 - l) / 0.25, 0, 1)
        arr = np.dstack([l * 0.55] * 3 + [a])
    save(arr, name)

# head-on glow card: soft radial falloff, slightly lumpy edge so it is never a clean disc
N = 256
y, x = np.mgrid[0:N, 0:N].astype(np.float32)
r = np.hypot(x - N / 2 + 0.5, y - N / 2 + 0.5) / (N / 2)
ang = np.arctan2(y - N / 2, x - N / 2)
lump = 1 + 0.08 * np.sin(5 * ang + 0.7) + 0.05 * np.sin(9 * ang + 2.1)
rr = r / lump
a = np.clip(np.exp(-((rr / 0.42) ** 2)) * 1.1 - 0.02, 0, 1) * np.clip((1 - r) / 0.08, 0, 1)
save(np.dstack([np.ones_like(a)] * 3 + [a]), "glow_card")

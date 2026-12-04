# python3 glow.py <maskdir> <outdir> : coloured glow versions of the white line masks (rim colour per circle, white-hot core)
import sys, os, numpy as np
from PIL import Image, ImageFilter
RIM = {'seal': (165, 140, 255), 'sigil': (205, 215, 235), 'radiant': (255, 170, 115)}
src, out = sys.argv[1], sys.argv[2]; os.makedirs(out, exist_ok=True)
for nm, rim in RIM.items():
    m = Image.open(os.path.join(src, nm + '.png')).split()[3]; N = m.size[0]
    a = np.asarray(m).astype(np.float32) / 255
    b1 = np.asarray(m.filter(ImageFilter.GaussianBlur(N / 300))).astype(np.float32) / 255
    b2 = np.asarray(m.filter(ImageFilter.GaussianBlur(N / 90))).astype(np.float32) / 255
    rimc = np.array(rim, np.float32) / 255
    col = rimc[None, None] * (b1 * 1.7 + b2 * 1.1)[..., None] + a[..., None] * .95
    alpha = np.clip(np.maximum(a, (b1 * 1.4 + b2 * 1.2)), 0, 1)
    rgb = np.clip(col / np.maximum(alpha[..., None], 1e-3), 0, 1)
    Image.fromarray(np.dstack([rgb * 255, alpha * 255]).astype(np.uint8), 'RGBA').save(os.path.join(out, nm + '.png'))

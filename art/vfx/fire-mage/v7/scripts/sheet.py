# sheet.py DIR OUT COLS [bg]: tile the PNGs of DIR (sorted) over a dark background, with frame labels
import sys, os
from PIL import Image, ImageDraw
d, out, cols = sys.argv[1], sys.argv[2], int(sys.argv[3])
fs = sorted(f for f in os.listdir(d) if f.endswith(".png"))
ims = [Image.open(os.path.join(d, f)).convert("RGBA") for f in fs]
w, h = ims[0].size
rows = (len(ims) + cols - 1) // cols
S = Image.new("RGB", (w * cols, h * rows), (5, 6, 12))
for k, (f, im) in enumerate(zip(fs, ims)):
    bg = Image.new("RGBA", (w, h), (5, 6, 12, 255))
    bg.alpha_composite(im)
    ImageDraw.Draw(bg).text((6, 4), f, fill=(255, 255, 0, 255))
    S.paste(bg.convert("RGB"), ((k % cols) * w, (k // cols) * h))
S.save(out)

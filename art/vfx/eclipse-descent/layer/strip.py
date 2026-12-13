"""Contact-relative frame grid (ours, a viewing helper): frames at contact + N frames (60 fps), labelled, in a grid.
    python strip.py TAKE.mp4 CONTACT_SEC OUT.jpg --offsets=-36,-24,-12,-6,0,2,6,12,24 [--cols 3] [--w 640] [--crop x,y,w,h]"""
import argparse, shutil, subprocess
import numpy as np
from PIL import Image, ImageDraw

FF = shutil.which("ffmpeg") or "ffmpeg"
ap = argparse.ArgumentParser()
ap.add_argument("take"); ap.add_argument("contact", type=float); ap.add_argument("out")
ap.add_argument("--offsets", default="-36,-24,-12,-6,0,2,6,12,24")
ap.add_argument("--cols", type=int, default=3); ap.add_argument("--w", type=int, default=640)
ap.add_argument("--crop", default=None); ap.add_argument("--label", default="")
a = ap.parse_args()
cells = []
for o in [int(x) for x in a.offsets.split(",")]:
    t = a.contact + o / 60
    vf = (f"crop={a.crop.replace(',', ':')}," if a.crop else "") + f"scale={a.w}:-2"
    raw = subprocess.run([FF, "-v", "error", "-ss", f"{max(t, 0):.4f}", "-i", a.take, "-frames:v", "1", "-vf", vf,
                          "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True, check=True).stdout
    import io
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 170, 22], fill=(0, 0, 0))
    d.text((5, 5), f"{a.label} contact{o:+d}f", fill=(255, 255, 255))
    cells.append(im)
w, h = cells[0].size
rows = (len(cells) + a.cols - 1) // a.cols
sheet = Image.new("RGB", (w * a.cols, h * rows))
for i, c in enumerate(cells):
    sheet.paste(c, ((i % a.cols) * w, (i // a.cols) * h))
sheet.save(a.out, quality=90)
print(a.out, sheet.size)

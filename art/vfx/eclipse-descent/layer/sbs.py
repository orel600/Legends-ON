"""Synchronized A | B media (ours; ffmpeg + PIL). Both takes are cut around their own contact frame (found in the
trimmed shoot.py clip by discrepancy.py's rule), so the impact lands on the same frame of the output.
    python sbs.py A_DIR B_DIR OUT_DIR TAG [--labels "A: Eclipse V (kit)" "B: + Descent layer"] [--from 2.2]
Writes OUT_DIR/sbs_TAG_fullspeed.mp4 (contact - 2.6 s .. + 4.0 s, 60 fps, 1920x540, H.264 yuv420p),
OUT_DIR/sbs_TAG_slow40.mp4 (0.4x, contact - 0.7 s .. + 0.6 s) and OUT_DIR/pairs_TAG.jpg (A | B at contact + N frames)."""
import argparse, io, os, shutil, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FF = shutil.which("ffmpeg") or "ffmpeg"
ap = argparse.ArgumentParser()
ap.add_argument("a"); ap.add_argument("b"); ap.add_argument("out"); ap.add_argument("tag")
ap.add_argument("--labels", nargs=2, default=["A: Eclipse V (unmodified kit)", "B: Eclipse V + Descent layer"])
ap.add_argument("--from", dest="frm", type=float, default=2.2)
ap.add_argument("--clip", default="V.mp4")
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)
FONT = "C\\:/Windows/Fonts/arial.ttf"


def contact(path):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", "fps=60,scale=320:180,crop=320:150:0:30", "-f", "rawvideo",
                          "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    F = np.frombuffer(raw, np.uint8).reshape(-1, 150, 320, 3).astype(np.float32) / 255
    lum = F.mean((1, 2, 3))
    jump = np.diff(lum, prepend=lum[0])
    return next(i for i in range(int(a.frm * 60), len(F)) if jump[i] > 0.02) / 60


ca, cb = contact(os.path.join(a.a, a.clip)), contact(os.path.join(a.b, a.clip))
print("contact A", ca, "B", cb)


def lab(t):
    t = t.replace(":", "\\:")
    return f"drawtext=fontfile='{FONT}':text='{t}':x=14:y=12:fontsize=26:fontcolor=white:borderw=2:bordercolor=black@0.8"


def sbs(pre, dur, speed, out):
    sa, sb = max(0, ca - pre), max(0, cb - pre)
    slow = f",setpts={1 / speed:.3f}*PTS" if speed != 1 else ""
    fc = (f"[0:v]fps=60,scale=960:540,{lab(a.labels[0])}{slow}[l];[1:v]fps=60,scale=960:540,{lab(a.labels[1])}{slow}[r];"
          f"[l][r]hstack=inputs=2,fps=60[o]")
    subprocess.run([FF, "-v", "error", "-y", "-ss", f"{sa:.4f}", "-t", f"{dur}", "-i", os.path.join(a.a, a.clip),
                    "-ss", f"{sb:.4f}", "-t", f"{dur}", "-i", os.path.join(a.b, a.clip), "-filter_complex", fc, "-map", "[o]",
                    "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", "-r", "60", out], check=True)
    print(out)


sbs(2.6, 6.6, 1, os.path.join(a.out, f"sbs_{a.tag}_fullspeed.mp4"))
sbs(0.7, 1.3, 0.4, os.path.join(a.out, f"sbs_{a.tag}_slow40.mp4"))


def grab(path, t):
    raw = subprocess.run([FF, "-v", "error", "-ss", f"{max(t, 0):.4f}", "-i", path, "-frames:v", "1", "-vf", "scale=800:-2",
                          "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(raw)).convert("RGB")


try:
    font = ImageFont.truetype("arial.ttf", 22)
except OSError:
    font = ImageFont.load_default()
OFFS = [-36, -24, -15, -9, -5, -2, 0, 3, 8, 16, 34, 90]
tiles = []
for o in OFFS:
    A, B = grab(os.path.join(a.a, a.clip), ca + o / 60), grab(os.path.join(a.b, a.clip), cb + o / 60)
    w, h = A.size
    t = Image.new("RGB", (w * 2 + 8, h + 34), (18, 18, 22))
    t.paste(A, (0, 34)); t.paste(B, (w + 8, 34))
    ImageDraw.Draw(t).text((8, 6), f"contact {o:+d} f    left {a.labels[0]}    right {a.labels[1]}", fill=(240, 240, 240), font=font)
    tiles.append(t)
W, H = tiles[0].size
sheet = Image.new("RGB", (W * 2, H * ((len(tiles) + 1) // 2)), (0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % 2) * W, (i // 2) * H))
sheet.save(os.path.join(a.out, f"pairs_{a.tag}.jpg"), quality=88)
print(os.path.join(a.out, f"pairs_{a.tag}.jpg"))

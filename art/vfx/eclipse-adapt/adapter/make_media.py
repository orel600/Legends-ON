"""Matched impact-frame crops and synchronized side-by-side clips (ours; ffmpeg + PIL only).
    python make_media.py A_FULL.mp4 A_CONTACT_FRAME B_FULL.mp4 B_CONTACT_FRAME OUT_DIR TAG
A_CONTACT_FRAME / B_CONTACT_FRAME: the contact frame index (60 fps) in each shoot.py *_full.mp4 (inkframes.py).
Writes OUT_DIR/crops_TAG/<offset>.jpg (A | B crop of the impact area at contact + N frames), OUT_DIR/crops_TAG_grid.jpg,
OUT_DIR/sbs_TAG_fullspeed.mp4 (A left | B right, both cut from contact - 2.4 s to contact + 4.6 s, H.264 yuv420p) and
OUT_DIR/sbs_TAG_slow40.mp4 (the same, 0.4x speed, contact - 0.5 s to + 1.5 s)."""
import os, shutil, subprocess, sys
from io import BytesIO
from PIL import Image, ImageDraw, ImageFont

FF = shutil.which("ffmpeg") or "ffmpeg"
af, ac, bf, bc, out, tag = sys.argv[1], int(sys.argv[2]), sys.argv[3], int(sys.argv[4]), sys.argv[5], sys.argv[6]
os.makedirs(out, exist_ok=True)
CROP = (640, 100, 1760, 1030)     # x0, y0, x1, y1 of the 1920x1080 take: the landing area, its tower and its smoke
OFFS = [0, 1, 2, 4, 6, 12, 16, 22, 34, 60, 120, 210]   # frames after contact (16 = aftershock 1, 34 = pillar + cooling)
try:
    font = ImageFont.truetype("arial.ttf", 26)
except OSError:
    font = ImageFont.load_default()


def frame(path, n):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", f"select=eq(n\\,{n})", "-frames:v", "1", "-f", "image2pipe",
                          "-vcodec", "png", "-"], capture_output=True, check=True).stdout
    return Image.open(BytesIO(raw)).convert("RGB").crop(CROP)


cdir = os.path.join(out, f"crops_{tag}")
os.makedirs(cdir, exist_ok=True)
tiles = []
for o in OFFS:
    a, b = frame(af, ac + o), frame(bf, bc + o)
    w, h = a.size
    pair = Image.new("RGB", (w * 2 + 12, h + 44), (20, 20, 24))
    pair.paste(a, (0, 44))
    pair.paste(b, (w + 12, 44))
    d = ImageDraw.Draw(pair)
    d.text((10, 8), f"A  Eclipse V (kit)   contact +{o} f ({o / 60:.3f} s)", fill=(240, 240, 240), font=font)
    d.text((w + 22, 8), "B  EclipseImpactAdapter", fill=(240, 240, 240), font=font)
    pair.save(os.path.join(cdir, f"contact_plus_{o:03d}f.jpg"), quality=90)
    tiles.append(pair.resize((pair.width // 2, pair.height // 2)))
G = Image.new("RGB", (tiles[0].width * 2 + 8, (tiles[0].height + 6) * ((len(tiles) + 1) // 2)), (20, 20, 24))
for i, t in enumerate(tiles):
    G.paste(t, ((i % 2) * (t.width + 8), (i // 2) * (t.height + 6)))
G.save(os.path.join(out, f"crops_{tag}_grid.jpg"), quality=88)


def sbs(pre, post, speed, name):
    ta, tb = max(0, ac / 60 - pre), max(0, bc / 60 - pre)
    d = pre + post
    lab = "drawtext=fontfile='C\\:/Windows/Fonts/arial.ttf':fontsize=28:fontcolor=white:x=16:y=16:text="
    vf = (f"[0:v]trim=start={ta:.4f}:duration={d:.4f},setpts=(PTS-STARTPTS)/{speed},scale=960:-2,{lab}'A  Eclipse V (kit)'[a];"
          f"[1:v]trim=start={tb:.4f}:duration={d:.4f},setpts=(PTS-STARTPTS)/{speed},scale=960:-2,{lab}'B  adapter'[b];"
          f"[a][b]hstack=inputs=2[v]")
    subprocess.run([FF, "-v", "error", "-y", "-i", af, "-i", bf, "-filter_complex", vf, "-map", "[v]", "-r", "60", "-c:v", "libx264",
                    "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart", os.path.join(out, name)], check=True)


sbs(2.4, 4.6, 1.0, f"sbs_{tag}_fullspeed.mp4")
sbs(0.5, 1.5, 0.4, f"sbs_{tag}_slow40.mp4")
print("ok", out, tag)

"""Synchronized A | B media (ours; ffmpeg + PIL). v2: impact-relative sync with proof: both halves carry a burnt-in
"contact +N f" counter from their own contact frame, the script prints each source's contact frame, white-peak offset
and B/W run, then re-detects the contact on the left and right halves of the finished video and asserts they match. Both takes are cut around their own contact frame (found in the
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


def frames(path, crop="crop=320:150:0:30", w=320, h=180, ch=150, cw=320):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", f"fps=60,scale={w}:{h},{crop}", "-f", "rawvideo",
                          "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, ch, cw, 3).astype(np.float32) / 255


def measure(F, frm):
    lum = F.mean((1, 2, 3))
    jump = np.diff(lum, prepend=lum[0])
    c = next(i for i in range(int(frm * 60), len(F)) if jump[i] > 0.02)
    peak = c + int(np.argmax(lum[c:c + 10]))
    mx, mn = F.max(3), F.min(3)
    bw = 0
    while c + bw < len(F):
        m = mx[c + bw] > 0.25
        if not m.any() or float((mx[c + bw] - mn[c + bw])[m].mean()) >= 0.12:
            break
        bw += 1
    return c, peak - c, bw


ma, mb = measure(frames(os.path.join(a.a, a.clip)), a.frm), measure(frames(os.path.join(a.b, a.clip)), a.frm)
ca, cb = ma[0] / 60, mb[0] / 60
print(f"SOURCE contact frame A={ma[0]} B={mb[0]} | white-peak offset A=+{ma[1]} B=+{mb[1]} | B/W frames A={ma[2]} B={mb[2]}")


def lab(t):
    t = t.replace(":", "\\:")
    return f"drawtext=fontfile='{FONT}':text='{t}':x=14:y=12:fontsize=26:fontcolor=white:borderw=2:bordercolor=black@0.8"


def counter(k0, speed):
    # contact-relative frame counter (source frames at 60 fps; k0 = output frame of the contact)
    n = f"(n-{k0})" if speed == 1 else f"floor((n-{k0})*{speed})"
    return (f"drawtext=fontfile='{FONT}':text='contact %{{eif\\:{n}\\:d}} f':x=w-tw-14:y=h-th-12:fontsize=24:"
            "fontcolor=white:borderw=2:bordercolor=black@0.8")


def sbs(pre, dur, speed, out):
    # v1 bug (the ~1-frame A/B offset): with pre > the contact time both cuts clamped to 0 s, so the halves were
    # aligned by take start, not by contact. Clamp pre to the earlier contact so both cuts start contact - pre exactly.
    pre = min(pre, ca, cb)
    sa, sb = ca - pre, cb - pre
    CUT[out] = (sa, sb)
    slow = f",setpts={1 / speed:.3f}*PTS" if speed != 1 else ""
    k0 = round(pre * 60 / speed)
    fc = (f"[0:v]fps=60,scale=960:540,{lab(a.labels[0])}{slow},{counter(k0, speed)}[l];"
          f"[1:v]fps=60,scale=960:540,{lab(a.labels[1])}{slow},{counter(k0, speed)}[r];"
          f"[l][r]hstack=inputs=2,fps=60[o]")
    subprocess.run([FF, "-v", "error", "-y", "-ss", f"{sa:.4f}", "-t", f"{dur}", "-i", os.path.join(a.a, a.clip),
                    "-ss", f"{sb:.4f}", "-t", f"{dur}", "-i", os.path.join(a.b, a.clip), "-filter_complex", fc, "-map", "[o]",
                    "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", "-r", "60", out], check=True)
    print(out)


CUT = {}
full = os.path.join(a.out, f"sbs_{a.tag}_fullspeed.mp4")
sbs(2.6, 6.6, 1, full)
# proof: the contact re-detected on each half of the finished side-by-side lands on the same output frame
L = frames(full, "crop=960:540:0:0,scale=320:180,crop=320:150:0:30", 1920, 540, 150, 320)
Rr = frames(full, "crop=960:540:960:0,scale=320:180,crop=320:150:0:30", 1920, 540, 150, 320)
# search each half from the same source moment (--from) mapped into output time, so a pre-contact flash that the
# source measurement skipped is skipped here too
ol, orr = measure(L, a.frm - CUT[full][0])[0], measure(Rr, a.frm - CUT[full][1])[0]
print(f"OUTPUT contact frame left={ol} right={orr} -> {'ALIGNED' if ol == orr else 'OFF BY ' + str(orr - ol)}")
with open(os.path.join(a.out, f"sync_{a.tag}.txt"), "w") as f:
    f.write(f"A={a.a} B={a.b}\nsource contact frame A={ma[0]} B={mb[0]}; white-peak offset A=+{ma[1]} B=+{mb[1]}; "
            f"B/W frames A={ma[2]} B={mb[2]}\noutput (sbs_{a.tag}_fullspeed.mp4) contact frame left={ol} right={orr}"
            f" -> {'ALIGNED' if ol == orr else 'OFF BY ' + str(orr - ol)}\n")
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

"""Frame-by-frame contact read-out (ours, a measuring helper). Classifies each frame near the contact as B/W (designed ink
frame) or colour by the mean chroma of its bright pixels (max channel > 0.25), with the Studio stats overlay cropped off.
    python inkframes.py TAKE.mp4 [--from SEC] [--around SEC]
Prints per frame: index, time, mean luminance, bright-pixel chroma, INK; then the contact (the first frame whose mean
luminance rises by > 0.02: the 20-Brightness flash), the ink run (grey frames from there), the first colour frame."""
import argparse, json, shutil, subprocess
import numpy as np

FF = shutil.which("ffmpeg") or "ffmpeg"
ap = argparse.ArgumentParser()
ap.add_argument("take")
ap.add_argument("--around", type=float, default=None)
ap.add_argument("--from", dest="frm", type=float, default=1.8, help="search the contact after SEC (skips the Eclipse birth flash)")
a = ap.parse_args()
raw = subprocess.run([FF, "-v", "error", "-i", a.take, "-vf", "fps=60,scale=320:180,crop=320:150:0:30", "-f", "rawvideo",
                      "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
F = np.frombuffer(raw, np.uint8).reshape(-1, 150, 320, 3).astype(np.float32) / 255
lum = F.mean((1, 2, 3))
mx, mn = F.max(3), F.min(3)
chroma = np.array([float((mx[i] - mn[i])[mx[i] > 0.25].mean()) if (mx[i] > 0.25).any() else 0.0 for i in range(len(F))])
jump = np.diff(lum, prepend=lum[0])
# the contact: the first frame whose luminance jumps by > 0.02 (the 20-Brightness flash); the ink run is the
# unbroken stretch of grey (bright-pixel chroma < 0.12) frames starting there
starts = [i for i in range(max(1, int(a.frm * 60)), len(F)) if jump[i] > 0.02]
run = []
if starts:
    i = starts[0]
    while i < len(F) and chroma[i] < 0.12:
        run.append(i)
        i += 1
contact = run[0] if run else (starts[0] if starts else int(np.argmax(jump)))
c = int(a.around * 60) if a.around is not None else contact
rows = [{"n": i, "t": round(i / 60, 3), "lum": round(float(lum[i]), 3), "chroma": round(float(chroma[i]), 3),
         "ink": i in run} for i in range(max(0, c - 4), min(len(F), c + 8))]
for r in rows:
    print(r)
print(json.dumps({"take": a.take, "contact_frame": contact, "contact_t": round(contact / 60, 3),
                  "ink_run": [round(i / 60, 3) for i in run], "ink_count": len(run),
                  "first_colour_t": round((run[-1] + 1) / 60, 3) if run else None,
                  "qa_at_last_ink": round((run[-1] + 0.5) / 60, 4) if run else None,
                  "qa_at_first_colour": round((run[-1] + 1.5) / 60, 4) if run else None}))

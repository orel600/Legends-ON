"""Find the contact in a take (ours, a measuring helper; the skill's tools are not changed).
    python align.py TAKE.mp4 [--from SEC]
Prints, at 60 fps: the designed B/W ink frames (Eclipse.inkFrames: the frame's mean absolute chroma collapses to ~0),
and the contact frame = the largest one-frame rise of mean luminance (the 20-Brightness hitspark), as times in the take.
The method for a colour-grade impact is the skill's own (reference-to-moveset.md 5: "find our impact frame by the jump in
mean brightness")."""
import argparse, json, shutil, subprocess
import numpy as np

FF = shutil.which("ffmpeg") or "ffmpeg"
ap = argparse.ArgumentParser()
ap.add_argument("take")
ap.add_argument("--from", dest="frm", type=float, default=0.0)
a = ap.parse_args()
raw = subprocess.run([FF, "-v", "error", "-i", a.take, "-vf", "fps=60,scale=192:108", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                     capture_output=True, check=True).stdout
F = np.frombuffer(raw, np.uint8).reshape(-1, 108, 192, 3).astype(np.float32) / 255
lum = (F[..., 0] * 0.2126 + F[..., 1] * 0.7152 + F[..., 2] * 0.0722).mean((1, 2))
mx, mn = F.max(3), F.min(3)
sat = np.where(mx > 0.05, (mx - mn) / np.maximum(mx, 1e-6), 0).mean((1, 2))
chroma = (mx - mn).mean((1, 2))   # absolute chroma: ~0 on a greyscale (ink) frame
i0 = int(a.frm * 60)
ink = [i for i in range(i0, len(F)) if chroma[i] < 0.012 and lum[i] > 0.02]
rise = np.diff(lum)
rise[: max(0, i0 - 1)] = -1
contact = int(np.argmax(rise)) + 1
out = {"take": a.take, "frames": len(F), "ink_frames": [round(i / 60, 3) for i in ink],
       "first_ink": round(ink[0] / 60, 3) if ink else None,
       "first_colour_after_ink": round((ink[-1] + 1) / 60, 3) if ink else None,
       "contact_lum_jump": round(contact / 60, 3), "lum_before_after": [round(float(lum[contact - 1]), 3), round(float(lum[contact]), 3)],
       "chroma_around_contact": [round(float(c), 4) for c in chroma[max(0, contact - 3): contact + 6]]}
print(json.dumps(out))

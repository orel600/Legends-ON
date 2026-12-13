"""A/B discrepancy read-out (ours, a measuring helper; the skill has no frame-exact cross-take tool).
For each take: the contact (first frame whose mean luminance jumps > 0.02 after --from; the 20-Brightness flash), the
B/W run (frames whose bright pixels have chroma < 0.12) INCLUDING grey frames just before the flash, and the tower at
contact +12..+16 f: mean value and coverage of warm effect pixels (hue 0-75 deg, value > 0.25, saturation > 0.2), the
Studio stats overlay cropped off. Prints one JSON line per take and a summary.
    python discrepancy.py TAKE.mp4 [TAKE.mp4 ...] [--from 2.0] [--label NAME]"""
import argparse, json, shutil, subprocess
import numpy as np

FF = shutil.which("ffmpeg") or "ffmpeg"
ap = argparse.ArgumentParser()
ap.add_argument("takes", nargs="+")
ap.add_argument("--from", dest="frm", type=float, default=2.0)
a = ap.parse_args()


def frames(path):
    raw = subprocess.run([FF, "-v", "error", "-i", path, "-vf", "fps=60,scale=320:180,crop=320:150:0:30", "-f", "rawvideo",
                          "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, 150, 320, 3).astype(np.float32) / 255


rows = []
for path in a.takes:
    F = frames(path)
    lum = F.mean((1, 2, 3))
    mx, mn = F.max(3), F.min(3)
    chroma = np.array([float((mx[i] - mn[i])[mx[i] > 0.25].mean()) if (mx[i] > 0.25).any() else 0.0 for i in range(len(F))])
    jump = np.diff(lum, prepend=lum[0])
    starts = [i for i in range(max(1, int(a.frm * 60)), len(F)) if jump[i] > 0.02]
    if not starts:
        rows.append({"take": path, "error": "no contact"})
        continue
    c = starts[0]
    pre = 0
    while c - pre - 1 >= 0 and chroma[c - pre - 1] < 0.12 and lum[c - pre - 1] > 0.02:
        pre += 1
    post = 0
    while c + post < len(F) and chroma[c + post] < 0.12:
        post += 1
    tower = []
    for k in range(12, 17):
        i = c + k
        if i >= len(F):
            break
        f = F[i]
        v = f.max(2)
        s = np.where(v > 0, (v - f.min(2)) / np.maximum(v, 1e-6), 0)
        r, g, b = f[..., 0], f[..., 1], f[..., 2]
        hue = (np.degrees(np.arctan2(np.sqrt(3) * (g - b), 2 * r - g - b)) + 360) % 360
        m = (v > 0.25) & (s > 0.2) & (hue <= 75)
        tower.append((float(v[m].mean()) if m.any() else 0.0, float(m.mean())))
    tv = float(np.mean([t[0] for t in tower])) if tower else None
    tc = float(np.mean([t[1] for t in tower])) if tower else None
    rows.append({"take": path, "contact_frame": c, "contact_t": round(c / 60, 3), "bw_before_flash": pre,
                 "bw_from_flash": post, "bw_total": pre + post, "flash_lum": round(float(lum[c]), 3),
                 "tower_value_12_16": round(tv, 4) if tv is not None else None,
                 "tower_coverage_12_16": round(tc, 4) if tc is not None else None})
for r in rows:
    print(json.dumps(r))
ok = [r for r in rows if "error" not in r]
if ok:
    print(json.dumps({"n": len(ok), "bw_total": [r["bw_total"] for r in ok], "bw_before_flash": [r["bw_before_flash"] for r in ok],
                      "tower_value_mean": round(float(np.mean([r["tower_value_12_16"] for r in ok])), 4),
                      "tower_value_range": [min(r["tower_value_12_16"] for r in ok), max(r["tower_value_12_16"] for r in ok)],
                      "tower_cov_mean": round(float(np.mean([r["tower_coverage_12_16"] for r in ok])), 4),
                      "tower_cov_range": [min(r["tower_coverage_12_16"] for r in ok), max(r["tower_coverage_12_16"] for r in ok)]}))

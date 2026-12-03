"""ARI, progression art gap: score decimated creatures against their originals (out/creatures/<tag>_*).
Usage: .venv\\Scripts\\python creature_score.py tag1 [tag2 ...]
Per tag: silhouette IoU at 8 yaw angles (min + mean), mean absolute pixel difference of the textured front / 3/4
renders (0-255), and a side-by-side sheet out/creatures/<tag>_compare.png (top: original, bottom: decimated)."""
import csv
import datetime
import os
import sys

import cv2
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", "creatures")
ANGLES = (0, 45, 90, 135, 180, 225, 270, 315)


def mask(p):
    return (cv2.imread(p, cv2.IMREAD_GRAYSCALE) > 127).astype(np.uint8)


rows = []
for tag in sys.argv[1:]:
    ious = []
    for d in ANGLES:
        r = mask(os.path.join(OUT, "%s_ref_sil_%03d.png" % (tag, d)))
        c = mask(os.path.join(OUT, "%s_cand_sil_%03d.png" % (tag, d)))
        ious.append((r & c).sum() / max(1, (r | c).sum()))
    diffs, top, bot = [], [], []
    for v in ("front", "34"):
        a = cv2.imread(os.path.join(OUT, "%s_ref_tex_%s.png" % (tag, v)))
        b = cv2.imread(os.path.join(OUT, "%s_cand_tex_%s.png" % (tag, v)))
        diffs.append(float(np.abs(a.astype(int) - b.astype(int)).mean()))
        top.append(a)
        bot.append(b)
    cv2.imwrite(os.path.join(OUT, "%s_compare.png" % tag), np.vstack([np.hstack(top), np.hstack(bot)]))
    row = [tag, round(min(ious), 4), round(float(np.mean(ious)), 4), round(diffs[0], 2), round(diffs[1], 2)]
    rows.append(row)
    print("%s IoU min=%.4f mean=%.4f texdiff front=%.2f 3/4=%.2f" % tuple(row))
log = os.path.join(OUT, "creature_scores.csv")
new = not os.path.exists(log)
with open(log, "a", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    if new:
        w.writerow(["time", "tag", "iou_min", "iou_mean", "texdiff_front", "texdiff_34"])
    for r in rows:
        w.writerow([datetime.datetime.now().isoformat(timespec="seconds")] + r)

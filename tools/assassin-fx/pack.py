"""python3 pack.py <render dir> <sheets dir> [AS1,AS2,...]

Turns render_fx.cjs output into Roblox sprite sheets for src/client/VFX/AssassinFX.luau.

Per frame: black pass B and grey pass G of the same effect. Alpha = 1 - (G - B) / (grey - black), colour =
B / alpha (straight alpha, what an ImageLabel blends with). So the black cores of the Neon Toon look stay
black over any backdrop, and glows keep their colour.

PHONE LIFT (Nir 12-04: "the Assassin reads too dark on a phone"): the colour band of every glowing pixel is
lifted by LIFT and faint alpha by ALPHA_GAMMA; black cores (value < CORE_MAX) are left as they are.

Frames are packed EVEN frames first, then odd ones, so the phone tier (15 fps) only needs the first sheets.
Writes <sheets>/<id>_<view>_<n>.png and <sheets>/layout.json.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

LIFT = 1.15
ALPHA_GAMMA = 0.9
CORE_MAX = 0.12
ALPHA_MIN = 0.03  # below this a pixel counts as empty (for the crop and the frame trim)
SHEET = 1024
CELL_MAX = (340, 204)  # the biggest cell: 3 x 5 = 15 cells a sheet
PAD = 6


def load(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0


def matte(b, g):
    bd, gd = b[2:8, 2:8].mean(axis=(0, 1)), g[2:8, 2:8].mean(axis=(0, 1))
    span = np.maximum(gd - bd, 1e-3)
    a = 1.0 - ((g - b) / span).mean(axis=2)
    a = np.clip(a, 0, 1)
    c = np.where(a[..., None] > 1 / 255, (b - bd) / np.maximum(a[..., None], 1e-3), 0)
    c = np.clip(c, 0, 1)
    glow = c.max(axis=2) >= CORE_MAX
    c = np.where(glow[..., None], np.clip(c * LIFT, 0, 1), c)
    a = np.where(a > 0, a**ALPHA_GAMMA, 0)
    return c, a


def main():
    src, dst = sys.argv[1], sys.argv[2]
    meta = json.load(open(os.path.join(src, "meta.json")))
    ids = sys.argv[3].split(",") if len(sys.argv) > 3 else sorted(meta)
    os.makedirs(dst, exist_ok=True)
    lay_path = os.path.join(dst, "layout.json")
    layout = json.load(open(lay_path)) if os.path.exists(lay_path) else {}
    for mid in ids:
        m = meta[mid]
        layout[mid] = {"fps": m["fps"], "L": m["L"], "hits": m["hits"], "start": m["start"], "anchor": m["anchor"], "views": {}}
        for view, info in m["views"].items():
            d = os.path.join(src, mid, view)
            frames = []
            for k in range(m["frames"]):
                c, a = matte(load(os.path.join(d, f"b{k:04d}.png")), load(os.path.join(d, f"g{k:04d}.png")))
                frames.append((c, a))
            used = [k for k, (_, a) in enumerate(frames) if (a > ALPHA_MIN).any()]
            first, last = used[0], used[-1]
            mask = np.zeros(frames[0][1].shape, bool)
            for k in range(first, last + 1):
                mask |= frames[k][1] > ALPHA_MIN
            ys, xs = np.nonzero(mask)
            H, W = mask.shape
            x0, x1 = int(max(0, xs.min() - PAD)), int(min(W, xs.max() + 1 + PAD))
            y0, y1 = int(max(0, ys.min() - PAD)), int(min(H, ys.max() + 1 + PAD))
            cw, ch = x1 - x0, y1 - y0
            s = min(CELL_MAX[0] / cw, CELL_MAX[1] / ch, 1.0)
            cellw, cellh = max(1, int(cw * s)), max(1, int(ch * s))
            cols, rows = SHEET // cellw, SHEET // cellh
            per = cols * rows
            order = list(range(first, last + 1, 2)) + list(range(first + 1, last + 1, 2))
            sheets = []
            for i in range(0, len(order), per):
                chunk = order[i : i + per]
                n_rows = (len(chunk) + cols - 1) // cols
                sheet = Image.new("RGBA", (cols * cellw, n_rows * cellh), (0, 0, 0, 0))
                for j, k in enumerate(chunk):
                    c, a = frames[k]
                    rgba = np.dstack([c[y0:y1, x0:x1], a[y0:y1, x0:x1]])
                    img = Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").resize((cellw, cellh), Image.LANCZOS)
                    sheet.paste(img, ((j % cols) * cellw, (j // cols) * cellh))
                name = f"{mid}_{view}_{len(sheets)}.png"
                sheet.save(os.path.join(dst, name), optimize=True)
                sheets.append(name)
            layout[mid]["views"][view] = {
                "first": first,
                "count": last - first + 1,
                "evenCount": len(range(first, last + 1, 2)),
                "cols": cols,
                "perSheet": per,
                "cellW": cellw,
                "cellH": cellh,
                "crop": [x0, y0, cw, ch],
                "anchorPx": [info["anchorPx"][0] - x0, info["anchorPx"][1] - y0],
                "pxPerUnit": info["pxPerUnit"],
                "sheets": sheets,
                "rec": info["rec"],
            }
            print(mid, view, "frames", first, last, "crop", cw, ch, "cell", cellw, cellh, "sheets", len(sheets))
        json.dump(layout, open(lay_path, "w"))


if __name__ == "__main__":
    main()

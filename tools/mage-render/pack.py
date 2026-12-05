"""python3 pack.py <frames dir> <sheets out dir> [MG1,MG2|all]

Turns render.cjs output into Roblox flipbook sheets (1024x1024 max) plus layout.json for MageFXData.
Layers per move: <part>_<view>, part = caster | target, view = side | back | ground. The side and top
renders are split at the split point (side: by column along the cast; top: by row), the back render is
already split by depth. Side and back drop what lies within FLOOR units of the floor (that is the top's).
Per layer: alpha from the black/white pair (difference matte, normalised by the empty reference pair),
colour un-premultiplied, cropped to the union of every frame's visible pixels, scaled to fit at least
MIN_PER_SHEET cells per sheet (never up). Frames before the first visible one are skipped (FirstFrame),
the clock in game still starts at the move's start.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

SHEET = 1024
MIN_PER_SHEET = 16
ALPHA_MIN = 0.02
HAZE = 0.08
FEATHER = 10  # px: alpha fades to 0 at the crop edge (no hard rectangle)
PAD = 4


def load(p):
    return np.asarray(Image.open(p).convert("RGB"), dtype=np.float32) / 255.0


def matte(k, w, rk, rw):
    span = np.maximum(rw - rk, 0.05)
    a = 1.0 - np.max((w - k) / span, axis=2)
    a = np.clip(a, 0.0, 1.0)
    c = (k - (1.0 - a[..., None]) * rk) / np.maximum(a[..., None], ALPHA_MIN)
    return np.clip(c, 0.0, 1.0), a


FLOOR = 0.35


def pack_layer(fdir, n, out, stem, keep=None):
    rk, rw = load(os.path.join(fdir, "ref_k.png")), load(os.path.join(fdir, "ref_w.png"))
    frames = []
    for i in range(n):
        c, a = matte(load(os.path.join(fdir, f"k{i:04d}.png")), load(os.path.join(fdir, f"w{i:04d}.png")), rk, rw)
        # the bloom's wide faint haze reads as a grey plate over a bright game scene: drop it softly
        a = np.clip((a - HAZE) / (1.0 - HAZE), 0.0, 1.0)
        a[a < ALPHA_MIN] = 0.0
        if keep is not None:
            a = a * keep
        frames.append((c, a))
    vis = [i for i, (_, a) in enumerate(frames) if a.max() > 0.05]
    if not vis:
        return None
    first, last = vis[0], vis[-1]
    union = np.zeros(frames[0][1].shape, bool)
    for i in range(first, last + 1):
        union |= frames[i][1] > 0.05
    ys, xs = np.nonzero(union)
    H, W = union.shape
    x0, x1 = max(0, xs.min() - PAD), min(W, xs.max() + 1 + PAD)
    y0, y1 = max(0, ys.min() - PAD), min(H, ys.max() + 1 + PAD)
    cw, ch = x1 - x0, y1 - y0
    yy, xx = np.mgrid[0:H, 0:W]
    edge = np.minimum.reduce([xx - x0, x1 - 1 - xx, yy - y0, y1 - 1 - yy]).astype(np.float32)
    ramp = np.clip(edge / FEATHER, 0.0, 1.0)
    touches = x0 == 0 or y0 == 0 or x1 == W or y1 == H
    scale = min(1.0, math.sqrt(SHEET * SHEET / MIN_PER_SHEET / (cw * ch)), SHEET / cw, SHEET / ch)
    while True:
        ow, oh = max(1, int(cw * scale)), max(1, int(ch * scale))
        cols, rows = SHEET // ow, SHEET // oh
        if cols * rows >= MIN_PER_SHEET or scale < 0.2:
            break
        scale *= 0.95
    per = cols * rows
    count = last - first + 1
    sheets = []
    for s in range(math.ceil(count / per)):
        idx = list(range(first + s * per, min(last + 1, first + (s + 1) * per)))
        r = math.ceil(len(idx) / cols)
        img = Image.new("RGBA", (cols * ow, r * oh), (0, 0, 0, 0))
        for j, i in enumerate(idx):
            c, a = frames[i]
            rgba = np.dstack([c, a * ramp])[y0:y1, x0:x1]
            tile = Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").resize((ow, oh), Image.LANCZOS)
            img.paste(tile, ((j % cols) * ow, (j // cols) * oh))
        name = f"{stem}_{s}.png"
        img.save(os.path.join(out, name), optimize=True)
        sheets.append(name)
    return {
        "Sheets": sheets,
        "Crop": [int(x0), int(y0), int(cw), int(ch)],
        "Scale": round(scale, 4),
        "CellW": ow,
        "CellH": oh,
        "Cols": cols,
        "PerSheet": per,
        "FirstFrame": first,
        "Frames": count,
        "TouchesEdge": bool(touches),
    }


def main():
    src, out = sys.argv[1], sys.argv[2]
    which = sys.argv[3] if len(sys.argv) > 3 else "all"
    os.makedirs(out, exist_ok=True)
    lp = os.path.join(out, "layout.json")
    layout = json.load(open(lp)) if os.path.exists(lp) else {}
    ids = sorted(os.listdir(src)) if which == "all" else which.split(",")
    for mid in ids:
        mp = os.path.join(src, mid, "meta.json")
        if not os.path.exists(mp):
            continue
        meta = json.load(open(mp))
        entry = {"L": meta["L"], "Hits": meta["hits"], "Fps": meta["fps"], "Layers": {}}
        H, W = 600, 960
        rows = np.arange(H)[:, None] * np.ones((1, W))
        cols = np.ones((H, 1)) * np.arange(W)[None, :]
        for vname, v in meta["views"].items():
            anchors = v["anchors"]
            ppu = v["ppu"]
            if vname == "top":
                view, parts = "ground", [("caster", None), ("target", None)]
                axis = rows
            else:
                view = "back" if vname.startswith("back") else "side"
                if vname == "back_caster":
                    parts = [("caster", None)]
                elif vname == "back_target":
                    parts = [("target", None)]
                else:
                    parts = [("caster", None), ("target", None)]
                axis = cols
            split = v.get("split")
            for part, _ in parts:
                if part == "target" and "target" not in anchors:
                    continue
                keep = np.ones((H, W))
                if split is not None and len(parts) == 2:
                    k = 1 if view == "ground" else 0
                    sp = split[k]
                    ca = anchors["caster"][k]
                    on_caster_side = (axis < sp) if ca < sp else (axis >= sp)
                    keep = keep * (on_caster_side if part == "caster" else ~on_caster_side)
                if view != "ground":
                    floor_row = anchors["caster"][1] - FLOOR * ppu
                    keep = keep * (rows < floor_row)
                info = pack_layer(os.path.join(src, mid, vname), meta["frames"], out, f"{mid}_{part}_{view}", keep)
                if not info:
                    continue
                ax, ay = anchors[part]
                x0, y0 = info["Crop"][0], info["Crop"][1]
                info["View"] = view
                info["Part"] = part
                info["AnchorPx"] = [round((ax - x0) * info["Scale"], 2), round((ay - y0) * info["Scale"], 2)]
                info["StudsPerPx"] = round(1 / ppu / info["Scale"], 5)  # sample units per sheet pixel
                info["Depth"] = 0
                entry["Layers"][f"{part}_{view}"] = info
                print(mid, part, view, info["Frames"], "frames", len(info["Sheets"]), "sheets", info["CellW"], "x", info["CellH"], "edge" if info["TouchesEdge"] else "")
        entry["Invert"] = [round(i / meta["fps"], 4) for i, f in enumerate(meta["post"]) if f and f.get("inv")]
        entry["Post"] = [
            [round(i / meta["fps"], 3), round(f["post"]["con"], 3), round(f["post"]["bri"], 3), round(f["post"]["sat"], 3), round(f["post"]["bloom"], 3), round(f["post"]["light"], 3)]
            for i, f in enumerate(meta["post"])
            if f and f.get("post")
        ]
        layout[mid] = entry
    json.dump(layout, open(lp, "w"), indent=1)


if __name__ == "__main__":
    main()

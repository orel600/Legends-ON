"""python3 matte.py <baked dir> <sheets dir>
For every job folder bake.cjs wrote: recover RGBA from the black/white pair (alpha = 1 - (white - black) /
(white bg - black bg), colour = black / alpha), crop to the union of visible pixels, drop trailing empty
frames, pack into <=1024 px sprite sheets (plus mirrored copies when the job asks), and write layout.json
with the WarriorFlipbookConfig-style numbers (Cols, CellW/H, PerSheet, Frames, Fps, SizePx, AnchorPx, KnightPx)."""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageOps

src, dst = sys.argv[1:3]
os.makedirs(dst, exist_ok=True)
layout = {}
for name in sorted(os.listdir(src)):
    d = os.path.join(src, name)
    if not os.path.isfile(os.path.join(d, "meta.json")):
        continue
    meta = json.load(open(os.path.join(d, "meta.json")))
    n = meta["frames"]
    ims = []
    for i in range(n):
        b = np.asarray(Image.open(os.path.join(d, "b_%04d.png" % i)).convert("RGB"), dtype=np.float32) / 255
        w = np.asarray(Image.open(os.path.join(d, "w_%04d.png" % i)).convert("RGB"), dtype=np.float32) / 255
        wbg = np.median(w[:6, :6].reshape(-1, 3), axis=0)  # the white background after tone mapping
        a = np.clip(1 - (w - b) / np.maximum(wbg, 1e-3), 0, 1).max(axis=2)
        col = np.clip(b / np.maximum(a[..., None], 1e-3), 0, 1)
        a[a < 4 / 255] = 0
        rgba = np.dstack([col, a])
        ims.append(Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA"))
    boxes = [im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox() for im in ims]
    last = max(i for i, bx in enumerate(boxes) if bx)
    ims, boxes = ims[: last + 1], boxes[: last + 1]
    bb = [bx for bx in boxes if bx]
    W, H = meta["size"]
    x0 = max(0, min(bx[0] for bx in bb) - 4); y0 = max(0, min(bx[1] for bx in bb) - 4)
    x1 = min(W, max(bx[2] for bx in bb) + 4); y1 = min(H, max(bx[3] for bx in bb) + 4)
    w, h = x1 - x0, y1 - y0
    n = len(ims)
    best = None
    for cols in range(1, 9):
        cw = 1024 // cols
        s = min(cw / w, meta.get("maxScale", 0.6))
        if s < 0.22:
            continue
        cw, ch = int(w * s), int(h * s)
        rows = 1024 // ch
        per = cols * rows
        sheets = math.ceil(n / per)
        # fewest sheets, unless the job allows more for a sharper picture (maxSheets)
        key = (max(sheets, meta.get("maxSheets", 1)) if sheets <= meta.get("maxSheets", 1) else sheets, -s)
        if best is None or key < best[0]:
            best = (key, cols, rows, cw, ch)
    _, cols, rows, cw, ch = best
    per = cols * rows
    sheets = math.ceil(n / per)
    files = {False: [], True: []}
    for mir in [False, True] if meta.get("mirror") else [False]:
        for k in range(sheets):
            used = min(per, n - k * per)
            r = math.ceil(used / cols)
            sheet = Image.new("RGBA", (cw * cols, ch * r), (0, 0, 0, 0))
            for i in range(used):
                im = ims[k * per + i].crop((x0, y0, x1, y1)).resize((cw, ch), Image.LANCZOS)
                if mir:
                    im = ImageOps.mirror(im)
                sheet.alpha_composite(im, ((i % cols) * cw, (i // cols) * ch))
            fn = "%s_%d%s.png" % (name, k, "_mirror" if mir else "")
            sheet.save(os.path.join(dst, fn), optimize=True)
            files[mir].append(fn)
    ax, ay = meta["anchorPx"]
    layout[name] = dict(Cols=cols, CellW=cw, CellH=ch, PerSheet=per, Frames=n, Fps=meta["fps"], SizePx=[w, h],
                        AnchorPx=[round(ax - x0, 1), round(ay - y0, 1)], KnightPx=round(meta["knightPx"], 1),
                        HitAt=meta.get("hitAt"), Images=files[False], Mirrors=files[True], Source="%s %s %s look %s t %.3f-%.3f" % (meta["cls"], meta["move"], meta["style"], meta["look"], meta["t0"], meta["t1"]))
    print(name, n, "frames", sheets, "sheet(s)", (cols, rows, cw, ch), (w, h))
json.dump(layout, open(os.path.join(dst, "layout.json"), "w"), indent=1)

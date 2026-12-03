"""Packs frames/<job>/ (render_all.js) into <=1024 px sprite sheets in sheets/, plus mirrored copies where
jobs.json says so, and prints the WarriorFlipbookConfig entries (without ids) to sheets/layout.json.
Trailing empty frames are dropped; the crop is the union of every frame's visible pixels."""
import json, math, os
from PIL import Image, ImageOps

jobs = json.load(open(os.path.join(os.path.dirname(__file__), "jobs.json")))
os.makedirs("sheets", exist_ok=True)
layout = {}
for j in jobs:
    d = "frames/" + j["name"]
    files = sorted(os.listdir(d))
    ims = [Image.open(os.path.join(d, f)) for f in files]
    boxes = [im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox() for im in ims]
    last = max(i for i, b in enumerate(boxes) if b)
    ims, boxes = ims[: last + 1], boxes[: last + 1]
    bb = [b for b in boxes if b]
    x0 = max(0, min(b[0] for b in bb) - 4); y0 = max(0, min(b[1] for b in bb) - 4)
    x1 = min(1280, max(b[2] for b in bb) + 4); y1 = min(800, max(b[3] for b in bb) + 4)
    w, h = x1 - x0, y1 - y0
    n = len(ims)
    best = None
    for cols in range(1, 9):
        cw = 1024 // cols
        s = min(cw / w, 0.6)
        if s < 0.24:
            continue
        cw, ch = int(w * s), int(h * s)
        rows = 1024 // ch
        per = cols * rows
        sheets = math.ceil(n / per)
        key = (sheets, -s)
        if best is None or key < best[0]:
            best = (key, cols, rows, cw, ch)
    _, cols, rows, cw, ch = best
    per = cols * rows
    sheets = math.ceil(n / per)
    names = []
    for mir in [False, True] if j["mirror"] else [False]:
        for k in range(sheets):
            used = min(per, n - k * per)
            r = math.ceil(used / cols)
            sheet = Image.new("RGBA", (cw * cols, ch * r), (0, 0, 0, 0))
            for i in range(used):
                im = ims[k * per + i].crop((x0, y0, x1, y1)).resize((cw, ch), Image.LANCZOS)
                if mir:
                    im = ImageOps.mirror(im)
                sheet.alpha_composite(im, ((i % cols) * cw, (i // cols) * ch))
            fn = "%s_%d%s.png" % (j["name"], k, "_mirror" if mir else "")
            sheet.save("sheets/" + fn, optimize=True)
            names.append(fn)
    layout[j["name"]] = dict(
        Cols=cols, CellW=cw, CellH=ch, PerSheet=per, Frames=n, Fps=round(j["fps"], 3), Sheets=sheets,
        SizePx=[w, h], AnchorPx=[round(j["anchor"][0] - x0, 1), round(j["anchor"][1] - y0, 1)],
        KnightPx=j["knight"], Mirror=j["mirror"], Files=names,
    )
    print(j["name"], n, "frames", sheets, "sheet(s)", "x2" if j["mirror"] else "", (cols, rows, cw, ch), (w, h))
json.dump(layout, open("sheets/layout.json", "w"), indent=1)

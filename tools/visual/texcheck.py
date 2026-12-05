"""Texture checks (and an optional resize) for Roblox imports.

Checks every PNG/JPG/TGA under the given paths:
  * size <= 1024 px (team cap, art/WORKFLOW.md), power of two (warned, Roblox accepts any size)
  * alpha: does the image have real transparency; for flipbooks (FB_ / *_NxN names) do frames touch the edges
  * file size (Roblox image upload limit 20 MB; we warn over 4 MB)
Usage:
  python tools/visual/texcheck.py <file_or_dir> [...] [--json report.json]
  python tools/visual/texcheck.py --resize <in.png> <out.png> [--max 1024]   (never overwrites the input)
Exit code 1 if any file FAILs (oversize or unreadable).
"""

import argparse
import json
import os
import re
import sys

import numpy as np
from PIL import Image

EXTS = (".png", ".jpg", ".jpeg", ".tga")
CAP = 1024
GRID_RE = re.compile(r"_(\d+)x(\d+)(?:_|\.|$)")


def pot(n: int) -> bool:
    return n > 0 and n & (n - 1) == 0


def check(path: str) -> dict:
    r: dict = {"file": path, "status": "PASS", "notes": []}
    try:
        im = Image.open(path)
        im.load()
    except Exception as e:  # unreadable file
        return {"file": path, "status": "FAIL", "notes": [f"unreadable: {e}"]}
    w, h = im.size
    r.update(width=w, height=h, mode=im.mode, bytes=os.path.getsize(path))
    if max(w, h) > CAP:
        r["status"] = "FAIL"
        r["notes"].append(f"{w}x{h} over the {CAP} px cap (resize with --resize)")
    if not (pot(w) and pot(h)):
        r["notes"].append("not a power of two")
    if r["bytes"] > 4 * 1024 * 1024:
        r["notes"].append(f"large file {r['bytes'] // 1024} KB")
    if im.mode in ("RGBA", "LA", "P"):
        a = np.asarray(im.convert("RGBA"))[:, :, 3]
        r["alpha"] = "real" if a.min() < 250 else "flat (opaque)"
        m = GRID_RE.search(os.path.basename(path))
        if m:
            cols, rows = int(m.group(1)), int(m.group(2))
            cw, ch = w // cols, h // rows
            touching = 0
            for i in range(cols * rows):
                c = a[(i // cols) * ch : (i // cols + 1) * ch, (i % cols) * cw : (i % cols + 1) * cw]
                if c.size and max(c[0].max(), c[-1].max(), c[:, 0].max(), c[:, -1].max()) >= 40:
                    touching += 1
            r["grid"] = f"{cols}x{rows}"
            if touching:
                r["notes"].append(f"{touching} of {cols * rows} cells touch their edge (visible seams)")
    else:
        r["alpha"] = "none"
    if r["status"] == "PASS" and r["notes"]:
        r["status"] = "WARN"
    return r


def resize(src: str, dst: str, cap: int) -> None:
    if os.path.abspath(src) == os.path.abspath(dst):
        sys.exit("refusing to overwrite the input; give another output path")
    im = Image.open(src)
    w, h = im.size
    s = min(1.0, cap / max(w, h))
    out = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS) if s < 1 else im.copy()
    out.save(dst, optimize=True)
    print(json.dumps({"in": src, "out": dst, "from": [w, h], "to": list(out.size)}))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--json")
    ap.add_argument("--resize", nargs=2, metavar=("IN", "OUT"))
    ap.add_argument("--max", type=int, default=CAP)
    a = ap.parse_args()
    if a.resize:
        resize(a.resize[0], a.resize[1], a.max)
        return
    files = []
    for p in a.paths:
        if os.path.isdir(p):
            for dp, _, fn in os.walk(p):
                files += [os.path.join(dp, f) for f in fn if f.lower().endswith(EXTS)]
        else:
            files.append(p)
    results = [check(f) for f in sorted(files)]
    for r in results:
        size = f"{r.get('width', '?')}x{r.get('height', '?')}"
        print(f"{r['status']:4} {size:>9} {r.get('alpha', ''):14} {r['file']}  {'; '.join(r['notes'])}")
    counts = {s: sum(r["status"] == s for r in results) for s in ("PASS", "WARN", "FAIL")}
    print(json.dumps(counts))
    if a.json:
        json.dump(results, open(a.json, "w"), indent=1)
    sys.exit(1 if counts["FAIL"] else 0)


if __name__ == "__main__":
    main()

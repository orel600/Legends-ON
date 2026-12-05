"""Image sequence -> Roblox flipbook sprite sheet (generic; the job-specific packers in tools/wn-render and
assets_src/warrior/tools stay as they are).

Frames are placed row-major from the top-left, the order Roblox's ParticleEmitter.FlipbookLayout uses
(Grid2x2 / Grid4x4 / Grid8x8). The sheet is square and a power of two, 1024 px max (our texture cap).

Usage:
  python tools/visual/sheet.py <frames_dir_or_glob> <out.png> [--grid 4] [--size 1024] [--trim]
    --grid N   N x N cells (2, 4 or 8 for a ParticleEmitter flipbook); default: the smallest that fits
    --size S   sheet size in px (power of two, <= 1024); default 1024
    --trim     crop every frame to the union of all frames' visible pixels before scaling (keeps it centred)
Prints a JSON line: sheet, grid, cell px, frames used, FlipbookLayout value.
"""

import argparse
import glob
import json
import math
import os
import sys

from PIL import Image

GRIDS = (2, 4, 8)


def load_frames(src: str) -> list[str]:
    files = sorted(glob.glob(os.path.join(src, "*.png"))) if os.path.isdir(src) else sorted(glob.glob(src))
    if not files:
        sys.exit(f"no PNG frames found at {src}")
    return files


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out")
    ap.add_argument("--grid", type=int, default=0)
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--trim", action="store_true")
    a = ap.parse_args()
    if a.size > 1024 or a.size & (a.size - 1):
        sys.exit("--size must be a power of two and at most 1024")
    files = load_frames(a.src)
    ims = [Image.open(f).convert("RGBA") for f in files]
    n = len(ims)
    grid = a.grid or next((g for g in GRIDS if g * g >= n), 0)
    if not grid:
        sys.exit(f"{n} frames do not fit an 8x8 grid (64 max): drop frames or split the effect")
    if grid * grid < n:
        sys.exit(f"{n} frames do not fit --grid {grid} ({grid * grid} cells)")
    if grid not in GRIDS:
        print(f"warning: grid {grid} is not a ParticleEmitter FlipbookLayout (2, 4, 8)", file=sys.stderr)
    if a.trim:
        boxes = [im.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox() for im in ims]
        bb = [b for b in boxes if b]
        if not bb:
            sys.exit("every frame is fully transparent")
        box = (min(b[0] for b in bb), min(b[1] for b in bb), max(b[2] for b in bb), max(b[3] for b in bb))
        ims = [im.crop(box) for im in ims]
    cell = a.size // grid
    sheet = Image.new("RGBA", (a.size, a.size), (0, 0, 0, 0))
    for i, im in enumerate(ims):
        w, h = im.size
        s = min(cell / w, cell / h)
        fr = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
        x = (i % grid) * cell + (cell - fr.width) // 2
        y = (i // grid) * cell + (cell - fr.height) // 2
        sheet.paste(fr, (x, y))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    sheet.save(a.out, optimize=True)
    print(
        json.dumps(
            {
                "sheet": a.out,
                "grid": grid,
                "cell_px": cell,
                "frames": n,
                "empty_cells": grid * grid - n,
                "FlipbookLayout": f"Grid{grid}x{grid}" if grid in GRIDS else None,
                "bytes": os.path.getsize(a.out),
            }
        )
    )
    if grid * grid != n and grid in GRIDS:
        print(
            f"note: {grid * grid - n} empty cells; a ParticleEmitter plays all {grid * grid} cells "
            f"(set FlipbookMode=OneShot and pad, or re-time to {grid * grid} frames)",
            file=sys.stderr,
        )
    _ = math  # keep import for callers that extend the layout search


if __name__ == "__main__":
    main()

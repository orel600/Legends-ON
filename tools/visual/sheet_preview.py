"""Preview a flipbook sheet as an animated GIF (to look at, or to send to Orel) without opening Studio.

Usage:
  python tools/visual/sheet_preview.py <sheet.png> <out.gif> [--grid 4] [--fps 30] [--bg 30,30,36]
The grid defaults to the _NxN in the file name (T_Burst_4x4.png -> 4). Frames play row-major, the same
order a ParticleEmitter uses. The background colour stands in for the game scene (alpha is flattened onto it).
"""

import argparse
import re
import sys

from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet")
    ap.add_argument("out")
    ap.add_argument("--grid", type=int, default=0)
    ap.add_argument("--fps", type=int, default=30)
    ap.add_argument("--bg", default="30,30,36")
    a = ap.parse_args()
    grid = a.grid
    if not grid:
        m = re.search(r"_(\d+)x\1", a.sheet)
        if not m:
            sys.exit("give --grid (no _NxN in the file name)")
        grid = int(m.group(1))
    im = Image.open(a.sheet).convert("RGBA")
    cw, ch = im.width // grid, im.height // grid
    bg = tuple(int(v) for v in a.bg.split(","))
    frames = []
    for i in range(grid * grid):
        cell = im.crop(((i % grid) * cw, (i // grid) * ch, (i % grid + 1) * cw, (i // grid + 1) * ch))
        base = Image.new("RGBA", cell.size, bg + (255,))
        frames.append(Image.alpha_composite(base, cell).convert("P", palette=Image.ADAPTIVE))
    frames[0].save(a.out, save_all=True, append_images=frames[1:], duration=round(1000 / a.fps), loop=0)
    print(f"{a.out}: {len(frames)} frames, {cw}x{ch}, {a.fps} fps")


if __name__ == "__main__":
    main()

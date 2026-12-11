"""Export the Inferno sprites (vfx-designer SpriteData source .npz) as RGBA PNGs coloured through the inferno element's
ramps exactly as the kit's Sprites.luau does at load, so the game uses uploaded images instead of EditableImage
decoding. The sprite list and each sprite's ramp are read from Inferno.luau's SPRITES table (one source of truth)."""
import pathlib
import re
import numpy as np
from PIL import Image

KIT = pathlib.Path(r"C:/Orel claude/creative-work/fire-mage/vfx/kit")
SRC = KIT / "work/inferno/sprites"
OUT = pathlib.Path(__file__).parent / "png"
RAMPS = {  # Elements.inferno
    "ramp": [(0.0, (38, 34, 32)), (0.35, (124, 116, 110)), (0.7, (216, 210, 202)), (1.0, (255, 255, 255))],
    "smoke": [(0.0, (12, 9, 8)), (0.4, (42, 36, 34)), (1.0, (150, 142, 136))],
    "char": [(0.0, (10, 8, 7)), (0.5, (48, 38, 34)), (1.0, (122, 108, 100))],
}
src = (KIT / "scripts/luau/Inferno.luau").read_text(encoding="utf-8")
table = src[src.index("local SPRITES = {"):]
table = table[: table.index("\n}")]
SPRITES = re.findall(r'\{\s*"([a-z_]+)"(?:,\s*"([a-z]+)")?\s*\}', table)


def lut(stops):
    xs = [s[0] for s in stops]
    out = np.zeros((256, 3))
    for ch in range(3):
        out[:, ch] = np.interp(np.arange(256) / 255, xs, [s[1][ch] for s in stops])
    return np.floor(out + 0.5).astype(np.uint8)


OUT.mkdir(exist_ok=True)
for name, ramp in SPRITES:
    ramp = ramp or "ramp"
    f = SRC / f"inferno_{name}.npz"
    if not f.exists():
        print("MISSING", name)
        continue
    d = np.load(f)
    heat = np.clip(np.round(d["heat"] * 255), 0, 255).astype(np.uint8)
    alpha = np.clip(np.round(d["alpha"] * 255), 0, 255).astype(np.uint8)
    im = Image.fromarray(np.dstack([lut(RAMPS[ramp])[heat], alpha]), "RGBA")
    p2 = lambda n: 1 << (n - 1).bit_length()
    if (im.width, im.height) != (p2(im.width), p2(im.height)):
        im = im.resize((p2(im.width), p2(im.height)), Image.LANCZOS)  # Roblox flipbooks: power-of-two sheets
    im.save(OUT / f"inferno_{name}__{ramp}.png")
    print(f"inferno_{name}__{ramp}.png", im.size, int(d["grid"]))

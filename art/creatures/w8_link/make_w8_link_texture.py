# W8 "floating core" shield link: texture strip for a Roblox Beam (stretches between two Attachments, so it follows
# moving creatures with no per-frame mesh scaling). Tileable along U (beam length), V across the beam.
# Faceted look to match the art style: a hard bright core line, two stepped glow bands, and diamond "rune" links
# every 64 px along U so TextureSpeed scrolling reads as energy flowing from W8 to the shielded creature.
# Colours: W8's cyan eyes / teal (palette of build_w8_core.py), with alpha for the falloff.
# Usage: python make_w8_link_texture.py <out_dir>  ->  w8_shield_link.png (256 x 64, RGBA) + preview.
import os
import sys
from PIL import Image, ImageDraw

W, H = 256, 64
CORE = (210, 255, 255)        # near-white cyan
GLOW = (40, 215, 235)         # W8 eye cyan
TEAL = (10, 120, 135)


def make():
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    px = im.load()
    c = (H - 1) / 2
    for y in range(H):
        d = abs(y - c) / c                               # 0 centre .. 1 edge
        if d < 0.10:
            col, a = CORE, 255
        elif d < 0.28:
            col, a = GLOW, 220
        elif d < 0.55:
            col, a = TEAL, 120
        elif d < 0.80:
            col, a = TEAL, 45
        else:
            col, a = TEAL, 0
        for x in range(W):
            px[x, y] = (*col, a)
    d = ImageDraw.Draw(im)
    for i in range(4):                                   # diamond rune links, tile-safe (inside each 64 px cell)
        x0 = i * 64 + 32
        d.polygon([(x0 - 14, c), (x0, c - 15), (x0 + 14, c), (x0, c + 15)], fill=(*GLOW, 235))
        d.polygon([(x0 - 7, c), (x0, c - 7), (x0 + 7, c), (x0, c + 7)], fill=(*CORE, 255))
    return im


def preview(im, path):
    bg = Image.new('RGBA', (900, 260), (18, 20, 26, 255))
    strip = im.resize((im.width, 40))
    for x in range(40, 860, im.width):                   # tiled along a beam, to show the seam-free repeat
        bg.alpha_composite(strip.crop((0, 0, min(im.width, 860 - x), 40)), (x, 60))
    big = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
    bg.alpha_composite(big.crop((0, 0, 820, big.height)), (40, 120))
    bg.convert('RGB').save(path)


if __name__ == '__main__':
    out = sys.argv[1]
    im = make()
    im.save(os.path.join(out, 'w8_shield_link.png'))
    preview(im, os.path.join(out, 'w8_shield_link_preview.png'))

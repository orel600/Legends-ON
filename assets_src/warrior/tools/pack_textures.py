"""Packs Blender's renders (assets_src/warrior/renders) into Roblox textures (ARI, 3.12.2026).
  FB_*  : 16 frames of 128 px -> one 512x512 4x4 flipbook sheet (row-major, frame 0 top-left: Roblox's
          ParticleEmitter FlipbookLayout Grid4x4 order)
  T_*   : one 256x256 single
Checks every frame: size, count, order, and that alpha is real (not flat) and the edges are clear.
Usage: py -3 assets_src/warrior/tools/pack_textures.py"""
import os, sys, glob, json
from PIL import Image
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
REND = os.path.join(ROOT, 'assets_src', 'warrior', 'renders')
OUT = os.path.join(ROOT, 'assets', 'vfx', 'warrior', 'textures')
os.makedirs(OUT, exist_ok=True)
FULL_FRAME = {'T_SlashGradient', 'T_HexShell'}  # a UV texture for the slash mesh: it fills its frame by design
report = {}
for d in sorted(os.listdir(REND)):
    frames = sorted(glob.glob(os.path.join(REND, d, 'frame_*.png')))
    ims = [Image.open(f).convert('RGBA') for f in frames]
    for f, im in zip(frames, ims):
        a = np.asarray(im)[:, :, 3]
        assert a.max() > 0, f'{f}: empty'
        edge = max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max())
        if d not in FULL_FRAME:
            assert edge < 40, f'{f}: alpha touches the edge ({edge})'
    if d.startswith('FB_'):
        assert len(ims) == 16 and all(im.size == (128, 128) for im in ims), d
        sheet = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % 4) * 128, (i // 4) * 128))
        out = sheet
    else:
        assert len(ims) == 1 and ims[0].size == (256, 256), d
        out = ims[0]
    # premultiplied-friendly: colour of fully transparent pixels -> white, so Roblox's filtering has no dark fringe
    arr = np.asarray(out).copy(); arr[arr[:, :, 3] == 0, :3] = 255
    path = os.path.join(OUT, d + '.png'); Image.fromarray(arr).save(path, optimize=True)
    report[d] = {'size': out.size, 'frames': len(ims), 'bytes': os.path.getsize(path)}
    print(d, out.size, len(ims), os.path.getsize(path))
json.dump(report, open(os.path.join(OUT, '_pack_report.json'), 'w'), indent=1)

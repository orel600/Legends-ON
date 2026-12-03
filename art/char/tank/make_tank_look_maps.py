# Tank look maps (ARI 3.12.2026) for the "look like the 3D preview page" spec (art/vfx/tank-preview-3d/LOOK_SPEC.md).
# Plain Python (no deps): python art/char/tank/make_tank_look_maps.py
# Rod maps follow the rod's palette UVs (export_rod_model.py): every face samples the centre of one quadrant,
#   top-left = iron (shaft, studs), top-right = black (grip, bands), bottom-left = purple (ball/head).
# Page materials: black #0C0B10 metal .6 rough .35 | iron #3A3A44 metal .9 rough .30 | purple #5A2EA8 metal .3 rough .4,
#   emissive on the purple only. Body: flat roughness 0.75 (191) and metalness 0.10 (26) for its SurfaceAppearance.
# Output: assets/char/tank/look/*.png
import os
import struct
import zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'char', 'tank', 'look')
SIZE = 256


def png(path, w, h, pixel):
    """pixel(x, y) -> (r, g, b); y = 0 is the TOP row"""
    raw = b''.join(b'\x00' + b''.join(bytes(pixel(x, y)) for x in range(w)) for y in range(h))
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + \
        chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b'')
    open(path, 'wb').write(data)


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def quad(x, y):
    top, left = y < SIZE // 2, x < SIZE // 2
    return 'iron' if (top and left) else 'black' if top else 'purple' if left else 'black'


ROD = {   # colour, metalness, roughness, emissive mask
    'iron': (hexrgb('#3A3A44'), 0.90, 0.30, 0),
    'black': (hexrgb('#0C0B10'), 0.60, 0.35, 0),
    'purple': (hexrgb('#5A2EA8'), 0.30, 0.40, 255),
}
os.makedirs(OUT, exist_ok=True)
g = lambda v: (v, v, v)
png(os.path.join(OUT, 'tank_rod_color.png'), SIZE, SIZE, lambda x, y: ROD[quad(x, y)][0])
png(os.path.join(OUT, 'tank_rod_metalness.png'), SIZE, SIZE, lambda x, y: g(round(ROD[quad(x, y)][1] * 255)))
png(os.path.join(OUT, 'tank_rod_roughness.png'), SIZE, SIZE, lambda x, y: g(round(ROD[quad(x, y)][2] * 255)))
png(os.path.join(OUT, 'tank_rod_emissive_mask.png'), SIZE, SIZE, lambda x, y: g(ROD[quad(x, y)][3]))
png(os.path.join(OUT, 'tank_body_roughness.png'), 64, 64, lambda x, y: g(191))
png(os.path.join(OUT, 'tank_body_metalness.png'), 64, 64, lambda x, y: g(26))
print('\n'.join(sorted(os.listdir(OUT))))

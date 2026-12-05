# python3 convert.py <preview tex dir> : the approved sample's own greyscale maps (art/vfx/class-preview-3d/tex,
# branch claude/project-thread-ot3xmq) -> game copies: white RGB, the shape in the alpha (alpha = luminance), so the
# ParticleEmitter / Beam / ImageLabel colour sets the hue (same as art/vfx/tank-c/textures). No re-drawing.
import sys, numpy as np
from PIL import Image
NAMES = ['star', 'flash', 'glow', 'starsigil', 'hexsigil', 'smoke', 'ember']
for n in NAMES:
    a = np.asarray(Image.open(f'{sys.argv[1]}/{n}.png').convert('L'))
    rgba = np.dstack([np.full_like(a, 255)] * 3 + [a])
    Image.fromarray(rgba, 'RGBA').save(f'{n}.png', optimize=True)
    print(n, a.shape)
# single frames the sample draws without animating (frame index fixed): ember frame 0 (crunch sparks), star frame 6
# (the aura, cage knots and fence tops). Cropped from the same sheets, 128 px.
for n, f in [('ember', 0), ('star', 6)]:
    im = Image.open(f'{n}.png'); y, x = divmod(f, 4)
    im.crop((x * 128, y * 128, x * 128 + 128, y * 128 + 128)).save(f'{n}_{f}.png', optimize=True); print(f'{n}_{f}')

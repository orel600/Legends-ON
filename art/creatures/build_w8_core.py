# W8 "floating core" (buffer), hand-built faceted low-poly from the approved concept (c08_core).
# An orange crystal core held by two dark rock shell halves with horned heads and cyan eyes, rock arms on
# orange rods ending in claws, two curved rock tail spikes below (it floats; origin = lowest point).
# Fits WaveConfig W8 BodySize (2.4, 3.2, 2.4) studs.

PALETTE = {'rock': (0.045, 0.042, 0.04), 'lightrock': (0.17, 0.155, 0.14), 'orange': (0.80, 0.25, 0.04),
           'cyan': (0.05, 0.75, 0.85), 'ember': (0.30, 0.09, 0.02)}
BODY_SIZE = (2.4, 3.2, 2.4)


def build(Kit):
    k = Kit('w8_core', PALETTE)
    k.blob('orange', (0, 0, 1.0), (0.17, 0.17, 0.30))                         # core crystal
    for sx in (1, -1):
        for (x, z, r) in ((0.30, 0.62, 0.12), (0.36, 0.85, 0.14), (0.33, 1.10, 0.14), (0.25, 1.32, 0.13)):
            k.blob('rock', (sx * x, 0.02, z), (r, r * 1.9, r * 1.15))         # shell segments (deep, wrap the core)
        for (x, z) in ((0.34, 0.74), (0.35, 0.98), (0.30, 1.22)):
            k.blob('ember', (sx * x * 0.9, 0.02, z), (0.05, 0.05, 0.04), sub=0)   # glowing seams
        k.blob('rock', (sx * 0.20, 0, 1.47), (0.14, 0.20, 0.17))              # head
        k.cone('rock', (sx * 0.21, 0, 1.56), (sx * 0.12, 0.02, 1.88), 0.10, 0, 5)   # horn
        k.blob('cyan', (sx * 0.13, -0.18, 1.48), (0.03, 0.02, 0.025), sub=0)     # eye
        k.limb('orange', [(sx * 0.36, 0, 1.16), (sx * 0.60, -0.12, 1.06)], 0.03, 0.03, 4)   # upper arm rod (reaching forward)
        k.blob('lightrock', (sx * 0.64, -0.14, 0.98), (0.10, 0.10, 0.09))      # elbow rock
        k.limb('rock', [(sx * 0.65, -0.14, 0.90), (sx * 0.68, -0.20, 0.66)], 0.08, 0.06, 5)    # forearm
        k.blob('ember', (sx * 0.68, -0.20, 0.62), (0.04, 0.04, 0.03), sub=0)     # wrist
        for dx, dy in ((-0.08, -0.05), (0.0, 0.05), (0.09, -0.04)):           # claws
            k.cone('rock', (sx * 0.68, -0.20 + dy * 0.5, 0.62), (sx * (0.68 + dx), -0.26 + dy, 0.32), 0.04, 0, 4)
        k.limb('rock', [(sx * 0.10, 0, 0.62), (sx * 0.13, 0.04, 0.36), (sx * 0.05, 0.08, 0.02)], 0.10, 0.015, 5)   # tail spike
    for sx in (1, -1):                                                          # back plates
        k.blob('rock', (sx * 0.14, 0.24, 1.0), (0.12, 0.10, 0.34))
    return k

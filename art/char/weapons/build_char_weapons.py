# Hand-built faceted low-poly weapons for the archer, mage and assassin (concepts REF-*-CONCEPT, detail drawings).
# Built in STUDS (Kit.finish(None, pivot) converts to metres, 1 stud = 0.28 m). Weapon axis = +Z, pivot = grip centre;
# front of the weapon (bow belly, blade edge) toward -Y. One palette texture per weapon (Roblox keeps colour).
# Sizes for a 5.5-stud character: bow 4.9 tall, quiver 2.05 (with 3 arrows), staff 5.62, each hooked blade 2.4,
# arrow 2.6 (projectile: points forward along -Y = Roblox -Z, pivot at its centre).
import math

WOOD = (0.16, 0.06, 0.03); GREEN = (0.08, 0.16, 0.06); BRONZE = (0.48, 0.25, 0.08); GRIP = (0.03, 0.02, 0.018)
STRING = (0.10, 0.07, 0.05); LEATHER = (0.12, 0.06, 0.03); FLETCH = (0.70, 0.65, 0.52); STEEL = (0.38, 0.39, 0.41)
IVORY = (0.62, 0.58, 0.50); NAVY = (0.02, 0.03, 0.08); CYAN = (0.10, 0.55, 0.75); DARK = (0.025, 0.024, 0.026)
WINE = (0.20, 0.025, 0.035)


def bow(Kit):
    k = Kit('ArcherBow', {'wood': WOOD, 'green': GREEN, 'bronze': BRONZE, 'grip': GRIP, 'string': STRING})
    H = 2.2                                                   # half height
    # limb centreline: recurve (belly toward +Y, tips flick back toward -Y)
    def limb_pt(t):                                           # t 0 grip -> 1 tip
        z = 0.30 + t * (H - 0.30)
        y = 0.55 * math.sin(math.pi * min(t, 0.85) / 0.85 * 0.5) - (0.35 * ((t - 0.80) / 0.20) ** 2 if t > 0.8 else 0)
        return y, z
    for sz in (1, -1):
        pts = [(0, limb_pt(i / 8)[0], sz * limb_pt(i / 8)[1]) for i in range(9)]
        for i in range(8):
            key = 'green' if i in (0, 1, 6) else 'wood'
            r0 = 0.13 - 0.010 * i; r1 = 0.13 - 0.010 * (i + 1)
            k.cone(key, pts[i], pts[i + 1], r0, r1, 4, twist=math.pi / 4)
        k.blob('bronze', pts[1], (0.12, 0.12, 0.12), sub=0)    # bronze collar at the riser
        tip = pts[-1]
        k.cone('bronze', tip, (0, tip[1] - 0.05, sz * (H + 0.25)), 0.10, 0, 4)   # bronze tip cap
        k.cone('string', (0, tip[1] - 0.02, sz * (H - 0.02)), (0, -0.0, 0), 0.018, 0.018, 4)   # string half
    k.cone('grip', (0, 0, -0.32), (0, 0, 0.32), 0.12, 0.12, 6)    # wrapped grip
    for z in (-0.20, 0.0, 0.20):
        k.cone('grip', (0, 0, z - 0.03), (0, 0, z + 0.03), 0.135, 0.135, 6)
    return k, (0, 0, 0)


def quiver(Kit):
    k = Kit('ArcherQuiver', {'leather': LEATHER, 'bronze': BRONZE, 'wood': WOOD, 'fletch': FLETCH, 'steel': STEEL})
    k.cone('leather', (0, 0, 0), (0, 0, 1.45), 0.26, 0.32, 6)                 # tube, wider at the mouth
    for z in (0.15, 1.30):
        k.cone('bronze', (0, 0, z), (0, 0, z + 0.09), 0.30 + 0.05 * z, 0.30 + 0.05 * z, 6)
    k.box('leather', (0, 0.30, 0.75), (0.16, 0.05, 1.5))                      # strap
    for i, (x, y) in enumerate(((-0.10, -0.05), (0.08, 0.06), (0.0, -0.12))):  # 3 arrows sticking out
        k.cone('wood', (x, y, 0.6), (x * 1.3, y * 1.3, 2.05), 0.025, 0.025, 4)
        k.cone('fletch', (x * 1.3, y * 1.3, 1.70), (x * 1.3, y * 1.3, 2.05), 0.09, 0.02, 3, twist=i)
    return k, (0, 0, 0.75)


def staff(Kit):
    k = Kit('MageStaff', {'ivory': IVORY, 'bronze': BRONZE, 'navy': NAVY, 'cyan': CYAN})
    k.cone('bronze', (0, 0, -1.7), (0, 0, -2.25), 0.12, 0, 5)                 # bronze spike foot
    k.cone('navy', (0, 0, -1.7), (0, 0, -0.9), 0.09, 0.09, 6)                 # wrapped lower grip
    for z in (-1.55, -1.35, -1.15):
        k.cone('navy', (0, 0, z), (0, 0, z + 0.05), 0.105, 0.105, 6)
    k.blob('bronze', (0, 0, -0.85), (0.15, 0.15, 0.22), sub=0)               # bronze knot
    k.cone('ivory', (0, 0, -0.75), (0, 0, 2.15), 0.085, 0.075, 6)             # ivory shaft
    k.blob('bronze', (0, 0, 2.25), (0.20, 0.20, 0.16), sub=0)                # head mount
    k.blob('cyan', (0, -0.02, 2.30), (0.07, 0.05, 0.07), sub=0)              # small inset gem
    for sx in (1, -1):                                                         # bronze claw prongs
        k.limb('bronze', [(0, 0, 2.30), (sx * 0.38, 0, 2.55), (sx * 0.40, 0, 2.95), (sx * 0.22, 0, 3.30)], 0.07, 0.02, 4)
    k.blob('cyan', (0, 0, 2.95), (0.22, 0.17, 0.42), sub=0)                  # big diamond crystal
    return k, (0, 0, 0)


def hook_blade(Kit, name, mirror=1):
    k = Kit(name, {'steel': STEEL, 'bronze': BRONZE, 'wine': WINE, 'dark': DARK})
    k.cone('bronze', (0, 0, -0.55), (0, 0, -0.80), 0.10, 0, 4)                # pommel spike
    k.blob('bronze', (0, 0, -0.52), (0.09, 0.09, 0.07), sub=0)
    k.cone('wine', (0, 0, -0.48), (0, 0, 0.32), 0.075, 0.075, 6)               # wine-wrapped grip
    for z in (-0.30, -0.10, 0.10):
        k.cone('wine', (0, 0, z), (0, 0, z + 0.05), 0.088, 0.088, 6)
    k.limb('bronze', [(mirror * -0.25, 0, 0.30), (0, 0, 0.40), (mirror * 0.25, 0, 0.50)], 0.05, 0.035, 4)   # guard hook
    # crescent blade sweeping out and up from the guard, edge toward -Y (thin in Y)
    pts = []
    for i in range(9):
        t = i / 8; a = math.radians(170 * t)                     # crescent: out to the side, then hooking back up
        pts.append((mirror * (0.10 + 0.75 * math.sin(a)), 0, 0.42 + 0.62 * (1 - math.cos(a)) * 0.9 + 0.05 * t))
    for i in range(8):
        w0 = 0.22 * (1 - i / 8) + 0.02; w1 = 0.22 * (1 - (i + 1) / 8) + 0.02
        k.cone('steel', pts[i], pts[i + 1], w0, w1, 3, twist=math.pi / 2)
    return k, (0, 0, 0)


def arrow(Kit):
    """projectile prop: points FORWARD (Blender -Y = Roblox -Z, a part's LookVector); pivot at the arrow's centre"""
    k = Kit('ArcherArrow', {'wood': WOOD, 'steel': STEEL, 'fletch': FLETCH, 'bronze': BRONZE})
    L = 2.6
    k.cone('wood', (0, L / 2 - 0.05, 0), (0, -L / 2 + 0.30, 0), 0.035, 0.035, 5)          # shaft
    k.cone('bronze', (0, -L / 2 + 0.36, 0), (0, -L / 2 + 0.28, 0), 0.05, 0.05, 5)          # ferrule
    k.cone('steel', (0, -L / 2 + 0.30, 0), (0, -L / 2, 0), 0.10, 0, 4, twist=0.785)        # broadhead
    for i in range(3):                                                                    # 3 vanes
        a = i * 2.094
        k.cone('fletch', (0, L / 2 - 0.10, 0), (0, L / 2 - 0.55, 0), 0.13, 0.02, 3, twist=a)
    k.cone('bronze', (0, L / 2, 0), (0, L / 2 - 0.06, 0), 0.045, 0.045, 5)                 # nock
    return k, (0, 0, 0)


def mirrored_blade(Kit):
    """left blade = the right blade mirrored in X (exact mirror: same geometry, flipped winding)"""
    import bmesh
    from mathutils import Matrix
    k, pivot = hook_blade(Kit, 'AssassinBladeL', 1)
    bmesh.ops.transform(k.bm, matrix=Matrix.Diagonal((-1, 1, 1, 1)), verts=k.bm.verts)
    bmesh.ops.reverse_faces(k.bm, faces=k.bm.faces)
    return k, pivot


BUILDS = {'archer': [('char_archer_bow', bow), ('char_archer_quiver', quiver), ('char_archer_arrow', arrow)],
          'mage': [('char_mage_staff', staff)],
          'assassin': [('char_assassin_blade_r', lambda K: hook_blade(K, 'AssassinBladeR', 1)),
                       ('char_assassin_blade_l', lambda K: mirrored_blade(K))]}

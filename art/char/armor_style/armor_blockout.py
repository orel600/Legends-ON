"""ARI (2.12.2026): quick armour-set BLOCKOUTS for the style note (Warrior / Archer / Mage / Assassin, tiers T1-T3).
Not game assets: low-poly primitive bands, domes and capes fitted to each class rig's body, parented to the bones,
rendered bare / T1 / T2 / T3 (front three-quarter) + T3 back. Read-only on the repo.
args: repo, out, classes (list), [blend]"""
import bpy
import traceback

G = {"bpy": bpy, "args": args, "__name__": "armor_blockout"}
BODY = r'''
import math
from mathutils import Matrix, Vector

REPO, OUT = args["repo"], args["out"]
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
exec(open(REPO + "/art/char/warrior/anims/anim_tools.py", encoding="utf-8").read())

RIGS = {"warrior": "warrior/char_warrior_rig.fbx", "archer": "archer/char_archer_rig.fbx",
        "mage": "mage/char_mage_rig.fbx", "assassin": "assassin/char_assassin_rig.fbx"}
# The family look of the Tank's "Claude" set: dark gunmetal shells, one class accent colour on inset panels,
# thin cyan glow strips on the top tier only.
SHELL = (0.10, 0.10, 0.12, 1)
GLOW = (0.35, 0.95, 1.0, 1)
ACCENT = {"warrior": (0.18, 0.36, 0.85, 1), "archer": (0.30, 0.50, 0.18, 1),
          "mage": (0.85, 0.66, 0.20, 1), "assassin": (0.62, 0.08, 0.12, 1)}

def mat(name, col):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.diffuse_color = col; return m

BONES = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
         "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg",
         "RightFoot"]

def seg_dist(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (p - (a + ab * t)).length, t

def body_points():
    """rest-pose body vertices, each assigned to its nearest bone segment"""
    a = arm(); reset_pose(); segs = {n: (a.matrix_world @ a.pose.bones[n].head, a.matrix_world @ a.pose.bones[n].tail) for n in BONES}
    per = {n: [] for n in BONES}
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or o.name.startswith("AB_"):
            continue
        M = o.matrix_world
        for i, v in enumerate(o.data.vertices):
            if i % 2:
                continue                                  # every 2nd vertex is plenty for a radius estimate
            p = M @ v.co; best = None
            for n, (h, t) in segs.items():
                d, tt = seg_dist(p, h, t)
                if best is None or d < best[0]:
                    best = (d, n, tt)
            per[best[1]].append((p, best[2]))
    return segs, per

def frame(h, t):
    u = (t - h).normalized(); x = Vector((1, 0, 0)); x = x - u * x.dot(u)
    if x.length < 0.3:
        x = Vector((0, 1, 0)) - u * u.y
    x.normalize(); y = u.cross(x)
    return u, x, y

def radii(bone, a0, a1, pct=0.85):
    h, t = SEGS[bone]; u, x, y = frame(h, t)
    xs = sorted(abs((p - h).dot(x)) for p, tt in PER[bone] if a0 <= tt <= a1)
    ys = sorted(abs((p - h).dot(y)) for p, tt in PER[bone] if a0 <= tt <= a1)
    if len(xs) < 8:
        return 0.3, 0.3
    k = lambda s: s[min(len(s) - 1, int(len(s) * pct))]
    return k(xs), k(ys)

PIECES = []    # (object, tier)

def tube(name, bone, a0, a1, tier, role, grow=1.12, flare=1.0, sides=10, pad=0.03, rx=None, ry=None):
    """an open elliptical band around bone from fraction a0 to a1, fitted to the body there"""
    h, t = SEGS[bone]; u, x, y = frame(h, t); L = (t - h).length
    fx, fy = radii(bone, a0, a1)
    fx = (rx or fx) * grow + pad; fy = (ry or fy) * grow + pad
    verts, faces = [], []
    for ring, (aa, s) in enumerate(((a0, 1.0), (a1, flare))):
        c = h + u * (L * aa)
        for i in range(sides):
            ang = 2 * math.pi * i / sides
            verts.append(c + x * (math.cos(ang) * fx * s) + y * (math.sin(ang) * fy * s))
    for i in range(sides):
        j = (i + 1) % sides; faces.append((i, j, sides + j, sides + i))
    return add(name, verts, faces, bone, tier, role)

def dome(name, bone, tier, role, scale=1.15, lift=0.02, out=0.04, squash=0.8):
    """shoulder pad: a low hemisphere over the upper-arm head"""
    h, t = SEGS[bone]; u, x, y = frame(h, t); fx, fy = radii(bone, 0.0, 0.35)
    r = max(fx, fy) * scale; side = 1 if h.x > 0 else -1
    c = h + Vector((side * out, 0, lift)); verts, faces = [], []
    rings, segs = 4, 10
    for i in range(rings + 1):
        th = (math.pi / 2) * i / rings
        for j in range(segs):
            ph = 2 * math.pi * j / segs
            verts.append(c + Vector((math.cos(ph) * math.cos(th) * r * 1.05, math.sin(ph) * math.cos(th) * r,
                                     math.sin(th) * r * squash)))
    for i in range(rings):
        for j in range(segs):
            k = (j + 1) % segs; faces.append((i * segs + j, i * segs + k, (i + 1) * segs + k, (i + 1) * segs + j))
    return add(name, verts, faces, bone, tier, role)

def cape(name, tier, role, length=2.6, width=1.3, flare=1.4):
    """a 2x4 quad strip hanging behind the back from the shoulder line"""
    h, t = SEGS["UpperTorso"]; fx, fy = radii("UpperTorso", 0.3, 0.9)
    top = h + (t - h) * 0.85; back = fy * 1.15 + 0.08; verts, faces = [], []
    for r in range(5):
        f = r / 4; w = fx * width * (1 + (flare - 1) * f)
        for c in range(3):
            verts.append(Vector((top.x + (c - 1) * w, top.y + back + 0.18 * f, top.z - length * f)))
    for r in range(4):
        for c in range(2):
            i = r * 3 + c; faces.append((i, i + 1, i + 4, i + 3))
    return add(name, verts, faces, "UpperTorso", tier, role)

def add(name, verts, faces, bone, tier, role):
    me = bpy.data.meshes.new("AB_" + name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    ob = bpy.data.objects.new("AB_" + name, me); bpy.context.scene.collection.objects.link(ob)
    me.materials.append(MATS[role])
    a = arm(); M = ob.matrix_world.copy()
    ob.parent = a; ob.parent_type = "BONE"; ob.parent_bone = bone; ob.matrix_world = M
    PIECES.append((ob, tier)); return ob

def both(fn, name, bone, *a, **k):
    fn(name + "_L", "Left" + bone, *a, **k); fn(name + "_R", "Right" + bone, *a, **k)

def trim(name, bone, at, tier, grow=1.14, w=0.05):
    tube(name, bone, at, at + w, tier, "glow", grow=grow)

# ------------------------------------------------------------------ the sets (tier = first tier that has the piece)
def set_warrior():
    both(tube, "Bracer", "LowerArm", 0.40, 0.95, 1, "shell")
    both(tube, "Boot", "LowerLeg", 0.72, 1.0, 1, "shell", flare=1.1)
    tube("Belt", "LowerTorso", 0.55, 0.95, 1, "accent", grow=1.08)
    both(dome, "Pauldron", "UpperArm", 2, "shell")
    tube("Chest", "UpperTorso", 0.10, 0.62, 2, "accent", grow=1.10)
    both(tube, "Greave", "LowerLeg", 0.18, 0.70, 2, "shell")
    both(tube, "Tasset", "UpperLeg", 0.05, 0.40, 3, "shell", flare=1.15)
    both(tube, "Sleeve", "UpperArm", 0.40, 0.75, 3, "accent", grow=1.0)
    cape("Cape", 3, "accent", length=2.8)
    trim("ChestTrim", "UpperTorso", 0.60, 3, grow=1.16); both(trim, "BracerTrim", "LowerArm", 0.40, 3)

def set_archer():
    both(tube, "Bracer", "LowerArm", 0.45, 0.95, 1, "shell")
    both(tube, "Boot", "LowerLeg", 0.65, 1.0, 1, "accent", flare=1.08)
    tube("Belt", "LowerTorso", 0.60, 0.90, 1, "shell", grow=1.06)
    dome("Pauldron_L", "LeftUpperArm", 2, "shell", scale=1.2)          # one pad, on the bow shoulder
    tube("Vest", "UpperTorso", 0.15, 0.55, 2, "accent", grow=1.07)
    both(tube, "ThighGuard", "UpperLeg", 0.20, 0.55, 2, "shell")
    both(tube, "Greave", "LowerLeg", 0.20, 0.62, 3, "shell")
    cape("Cloak", 3, "accent", length=1.9, width=0.8, flare=1.2)
    trim("VestTrim", "UpperTorso", 0.53, 3, grow=1.12); trim("PadTrim", "LeftUpperArm", 0.05, 3, grow=1.6)

def set_mage():
    both(tube, "Cuff", "LowerArm", 0.60, 0.95, 1, "accent", flare=1.25)
    tube("Sash", "LowerTorso", 0.55, 0.90, 1, "accent", grow=1.08)
    both(dome, "Mantle", "UpperArm", 2, "shell", scale=1.45, squash=0.5)
    tube("Chest", "UpperTorso", 0.20, 0.60, 2, "shell", grow=1.08)
    tube("Collar", "UpperTorso", 0.86, 1.02, 3, "accent", grow=1.15, flare=1.45)
    cape("Cape", 3, "accent", length=3.4, flare=1.6)
    trim("ChestTrim", "UpperTorso", 0.58, 3, grow=1.14); both(trim, "CuffTrim", "LowerArm", 0.92, 3, grow=1.45)

def set_assassin():
    both(tube, "Bracer", "LowerArm", 0.40, 0.95, 1, "shell")
    tube("Wrap", "LowerTorso", 0.55, 0.92, 1, "accent", grow=1.06)
    both(tube, "Boot", "LowerLeg", 0.70, 1.0, 1, "shell")
    dome("Pauldron_L", "LeftUpperArm", 2, "shell", scale=1.05, squash=0.6)
    tube("Harness", "UpperTorso", 0.20, 0.50, 2, "accent", grow=1.05)
    both(tube, "ThighStrap", "UpperLeg", 0.35, 0.50, 2, "shell")
    tube("Mask", "Head", 0.02, 0.28, 3, "shell", grow=1.10)
    dome("Pauldron_R", "RightUpperArm", 3, "shell", scale=1.05, squash=0.6)
    both(tube, "Greave", "LowerLeg", 0.25, 0.65, 3, "accent")
    both(trim, "BracerTrim", "LowerArm", 0.40, 3); trim("HarnessTrim", "UpperTorso", 0.48, 3, grow=1.1)

SETS = {"warrior": set_warrior, "archer": set_archer, "mage": set_mage, "assassin": set_assassin}

def render_views(cls, paths):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"; sc.display.shading.background_type = "VIEWPORT"
    sc.display.shading.background_color = (0.55, 0.57, 0.62); sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = 360; sc.render.resolution_y = 480
    camd = bpy.data.cameras.new("C"); camd.lens = 60
    c = bpy.data.objects.new("C", camd); sc.collection.objects.link(c); sc.camera = c
    target = Vector((0, 0, 0.15))
    shots = [("bare", 0, Vector((-0.55, -1.0, 0.15))), ("T1", 1, Vector((-0.55, -1.0, 0.15))),
             ("T2", 2, Vector((-0.55, -1.0, 0.15))), ("T3", 3, Vector((-0.55, -1.0, 0.15))),
             ("T3back", 3, Vector((0.6, 1.0, 0.2)))]
    for tag, tier, d in shots:
        for ob, t in PIECES:
            ob.hide_render = t > tier
        c.location = target + d.normalized() * 15.0
        c.rotation_euler = (target - c.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = OUT + "/%s_%s.png" % (cls, tag); bpy.ops.render.render(write_still=True)
        paths.append(sc.render.filepath)

RESULT = {}
for cls in args["classes"]:
    reset(); PIECES.clear()
    bpy.ops.import_scene.fbx(filepath=REPO + "/assets/char/" + RIGS[cls])
    body = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    MATS = {"shell": mat("AB_shell", SHELL), "accent": mat("AB_accent_" + cls, ACCENT[cls]), "glow": mat("AB_glow", GLOW)}
    SEGS, PER = body_points()
    SETS[cls]()
    tris = {t: tri_count([o for o, tt in PIECES if tt <= t]) for t in (1, 2, 3)}
    paths = []; render_views(cls, paths)
    sheet(paths, OUT + "/sheet_%s.png" % cls, 5)
    RESULT[cls] = {"body_tris": tri_count(body), "blockout_tris_by_tier": tris,
                   "pieces": {t: sorted(o.name[3:] for o, tt in PIECES if tt == t) for t in (1, 2, 3)}}
    if args.get("blend"):
        bpy.ops.wm.save_as_mainfile(filepath=args["blend"].replace("{cls}", cls), copy=True)
'''
try:
    exec(BODY, G)
    __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}

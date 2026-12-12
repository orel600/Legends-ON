# Writes files only (run with --no-replay): review frames of FM5_Wave for Orel, neutral gray only (Workbench, single
# gray colour, no materials, fx attrs, world or effects). The 12 shape keys s0..s11 blend in order over 1.2 s at
# 30 fps while the wave stays in place, so the shape change reads on its own. Views: side, three-quarter.
import os

OUT = "C:/Orel claude/creative-work/fire-mage/3d-fx/v4/film/v5_gray"
FPS, LIFE = 30, 1.2
N = int(FPS * LIFE)
sc = C.scene
r = sc.render
sh = sc.display.shading
old = (r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera, sh.light, sh.color_type, tuple(sh.single_color),
       sh.show_cavity, r.film_transparent)
r.engine = "BLENDER_WORKBENCH"
r.resolution_x, r.resolution_y = 1280, 720
r.film_transparent = False
sh.light = "STUDIO"
sh.color_type = "SINGLE"
sh.single_color = (0.55, 0.55, 0.55)
sh.show_cavity = True
hidden = []
for o in D.objects:
    if o.type in ("MESH", "CURVE", "EMPTY", "LIGHT") and not o.name.startswith("FM5_Wave") and not o.hide_render:
        o.hide_render = True
        hidden.append(o)
crest = D.objects["FM5_Wave"]
was_hidden = crest.hide_render
crest.hide_render = False
keys = crest.data.shape_keys.key_blocks
saved = {kb.name: kb.value for kb in keys}
bb = [crest.matrix_world @ Vector(c) for c in crest.bound_box]
mid = sum(bb, Vector()) / 8
span = max((a - b).length for a in bb for b in bb)
cam_d = D.cameras.new("ReviewCam")
cam = D.objects.new("ReviewCam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
VIEWS = {"side": Vector((0, -1, 0.12)), "three_quarter": Vector((0.75, -0.75, 0.35))}
for view, d in VIEWS.items():
    os.makedirs(os.path.join(OUT, view), exist_ok=True)
    cam_d.lens = 35
    pos = mid + d.normalized() * span * 1.35
    cam.location = pos
    cam.rotation_euler = (mid - pos).to_track_quat("-Z", "Y").to_euler()
    for f in range(N + 1):
        u = min(f / N * 11, 10.999)
        k, w = int(u), u - int(u)
        for kb in keys[1:]:
            kb.value = (1 - w) if kb.name == f"s{k}" else (w if kb.name == f"s{k + 1}" else 0.0)
        r.filepath = os.path.join(OUT, view, f"{f:03d}.png")
        bpy.ops.render.render(write_still=True)
for kb in keys:
    kb.value = saved[kb.name]
for o in hidden:
    o.hide_render = False
crest.hide_render = was_hidden
D.objects.remove(cam)
D.cameras.remove(cam_d)
(r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera, sh.light, sh.color_type, sc_col, sh.show_cavity,
 r.film_transparent) = old
sh.single_color = sc_col
result = {"frames": N + 1, "keys": [kb.name for kb in keys], "span": span}

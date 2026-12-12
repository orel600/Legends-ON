# Writes files only (run with --no-replay): the neutral wave's whole life as frame sequences, blending the shape
# keys s0..s11 continuously, while the wave travels 26 studs (MageKitConfig.Tsunami Length 26 at WaveSpeed 30,
# about 0.87 s). Views: "game" = Legends ON third person behind the caster (zoom 20, ~25 deg down, FOV 70);
# "side" = a fixed camera beside the lane, the angle of the Flow references 187/188. 30 fps.
import os

OUT = "C:/Orel claude/creative-work/fire-mage/3d-fx/v4/film/frames"
FPS, LIFE, TRAVEL = 30, 1.2, 26.0
N = int(FPS * LIFE)
sc = C.scene
r = sc.render
old = (r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera)
r.engine = "BLENDER_WORKBENCH"
r.resolution_x, r.resolution_y = 960, 540
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "MATERIAL"
sc.display.shading.show_cavity = True
for o in D.objects:
    if o.name.startswith("REF"):
        o.hide_render = True
waves = [o for o in D.objects if o.name.startswith("FM4_") and o.type == "MESH" and o.data.shape_keys and not o.hide_render]
home = [ob.location.copy() for ob in waves]
cam_d = D.cameras.new("ClipCam")
cam_d.sensor_fit = "HORIZONTAL"
cam = D.objects.new("ClipCam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
caster = Vector((7.5, 0, 0))
VIEWS = {"game": (caster + Vector((18.0, 2.5, 10.5)), caster + Vector((-12, 0, 2.0)), 15),
         "side": (Vector((-8, -30, 5.0)), Vector((-12, 0, 4.0)), 22),
         "enemy": (Vector((-46, -12, 1.8)), Vector((-14, 0, 5.0)), 24)}  # an enemy's eye height, ahead and to the side
for view, (pos, aim, lens) in VIEWS.items():
    os.makedirs(os.path.join(OUT, view), exist_ok=True)
    cam_d.lens = lens
    cam.location = pos
    cam.rotation_euler = (aim - pos).to_track_quat("-Z", "Y").to_euler()
    for f in range(N + 1):
        t = f / N
        u = min(t * 11, 10.999)
        k, w = int(u), u - int(u)
        for ob, h in zip(waves, home):
            ob.location = h + Vector((-TRAVEL * t, 0, 0))
            for kb in ob.data.shape_keys.key_blocks[1:]:
                kb.value = (1 - w) if kb.name == f"s{k}" else (w if kb.name == f"s{k + 1}" else 0.0)
        r.filepath = os.path.join(OUT, view, f"{f:03d}.png")
        bpy.ops.render.render(write_still=True)
for ob, h in zip(waves, home):
    ob.location = h
    for kb in ob.data.shape_keys.key_blocks[1:]:
        kb.value = 1.0 if kb.name == "s7" else 0.0
D.objects.remove(cam)
D.cameras.remove(cam_d)
r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera = old
say(f"{N + 1} frames per view")

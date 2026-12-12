# Writes files only (run with --no-replay): renders the neutral wave's life stages from the Legends ON gameplay
# camera (third person, about 12 studs behind and 5 above the caster, who stands 3 m behind the wave's back toe and
# watches it travel away) and from the side, as strips for Gate B. Workbench, solid grey, so only the shape speaks.
import os

OUT = "C:/Orel claude/creative-work/fire-mage/3d-fx/v4/checks"
TAG = globals().get("TAG", "g")
STAGES = [1, 3, 5, 7, 9, 11]
sc = C.scene
r = sc.render
old = (r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera)
r.engine = "BLENDER_WORKBENCH"
r.resolution_x, r.resolution_y = 640, 360
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "MATERIAL"
sc.display.shading.show_cavity = True
for o in D.objects:
    if o.name.startswith("REF"):
        o.hide_render = True
cam_d = D.cameras.new("GateCam")
cam_d.lens = 24
cam = D.objects.new("GateCam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
# Legends ON third person: start zoom 20 studs (CameraConfig.ThirdPersonStartZoom), about 25 deg down, FOV 70.
# The caster stands at x = +7.5; the wave travels 26 studs away over its life (MageKitConfig.Tsunami Length), so the
# game camera is placed relative to the moving wave: it falls back by 26 * t.
VIEWS = {"game": ((7.5 + 18.0, 2.5, 10.5), (-1, 0, 3.0)), "side": ((-1, -26, 4.5), (-1, 0, 4.2))}
waves = [o for o in D.objects if o.name.startswith("FM4_") and o.type == "MESH" and o.data.shape_keys and not o.hide_render]
for view, (pos, aim) in VIEWS.items():
    cam_d.sensor_fit = "HORIZONTAL"
    cam_d.lens = 15 if view == "game" else 35
    for k in STAGES:
        back = Vector((26.0 * k / 11, 0, 0)) if view == "game" else Vector()
        cam.location = Vector(pos) + back
        cam.rotation_euler = (Vector(aim) + Vector((26.0 * k / 11 * .35, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler() if view == "game" else (Vector(aim) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        for ob in waves:
            for kb in ob.data.shape_keys.key_blocks[1:]:
                kb.value = 1.0 if kb.name == f"s{k}" else 0.0
        r.filepath = os.path.join(OUT, f"{TAG}_{view}_s{k:02d}.png")
        bpy.ops.render.render(write_still=True)
for ob in waves:
    for kb in ob.data.shape_keys.key_blocks[1:]:
        kb.value = 1.0 if kb.name == "s7" else 0.0
D.objects.remove(cam)
D.cameras.remove(cam_d)
r.engine, r.resolution_x, r.resolution_y, r.filepath, sc.camera = old
say("rendered")

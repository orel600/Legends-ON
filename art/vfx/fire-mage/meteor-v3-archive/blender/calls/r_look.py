# check render (Eevee): dark world, one cool key, 3/4 view. Writes checks/<name>.png
import os
name = globals().get("NAME", "render")
sc = C.scene
sc.render.engine = 'BLENDER_EEVEE_NEXT' if 'BLENDER_EEVEE_NEXT' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE'
sc.render.resolution_x, sc.render.resolution_y = 900, 700
w = sc.world or D.worlds.new("W"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.012, 0.012, 0.016, 1)
try:
    sc.eevee.use_bloom = True
except Exception:
    pass
sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
cam = D.objects.get("CheckCam")
if not cam:
    cam = D.objects.new("CheckCam", D.cameras.new("CheckCam")); sc.collection.objects.link(cam)
cam.location = Vector(CAM)
d = Vector((0, 0, 0)) - cam.location
cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
cam.data.lens = 70
sc.camera = cam
key = D.objects.get("CheckKey")
if not key:
    key = D.objects.new("CheckKey", D.lights.new("CheckKey", 'SUN')); sc.collection.objects.link(key)
key.data.energy = 2.5; key.data.color = (0.75, 0.8, 1.0); key.rotation_euler = Euler((math.radians(50), 0, math.radians(140)))
sc.render.filepath = os.path.join(r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor\checks", name + ".png")
bpy.ops.render.render(write_still=True)
print("rendered", sc.render.filepath, sc.render.engine)

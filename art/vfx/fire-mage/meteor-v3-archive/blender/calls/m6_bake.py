# Game asset: join core + slabs + chips into one mesh, UV it, bake the look-dev material into Roblox
# SurfaceAppearance maps (color with the hot seams painted in, emissive mask, roughness, normal). 1024 px.
import os
TEX = r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor\tex"
sc = C.scene
for o in [o for o in D.objects if o.name == "FM_Meteor"]:
    D.objects.remove(o)
parts = [o for o in sc.objects if o.name.startswith(("FM_MeteorSlab", "FM_MeteorCore", "FM_MeteorChip"))]
dups = []
for o in parts:
    d = o.copy(); d.data = o.data.copy(); sc.collection.objects.link(d); dups.append(d)
# the core's glow and the crust's "wall" both become one attribute set: core gets wall=1 everywhere
core = [d for d in dups if d.data.name.startswith("FM_MeteorCore")][0]
w = core.data.attributes.get("wall") or core.data.attributes.new("wall", 'FLOAT', 'POINT')
for i in range(len(core.data.vertices)):
    w.data[i].value = 1.0
bpy.ops.object.select_all(action='DESELECT')
for d in dups:
    d.select_set(True)
C.view_layer.objects.active = dups[0]
bpy.ops.object.join()
ob = C.view_layer.objects.active; ob.name = "FM_Meteor"; ob.data.name = "FM_Meteor"
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.006)
bpy.ops.object.mode_set(mode='OBJECT')
# one bake material per source material: add an image node (active) to both materials
imgs = {}
for key in ("color", "emit", "rough", "normal"):
    im = D.images.get("FM_Meteor_" + key) or D.images.new("FM_Meteor_" + key, 1024, 1024, alpha=False, float_buffer=(key == "normal"))
    im.colorspace_settings.name = 'sRGB' if key == "color" else 'Non-Color'
    imgs[key] = im
def set_active(img):
    for m in ob.data.materials:
        nt = m.node_tree
        n = nt.nodes.get("BAKE") or nt.nodes.new("ShaderNodeTexImage"); n.name = "BAKE"
        n.image = img; nt.nodes.active = n
sc.render.engine = 'CYCLES'; sc.cycles.samples = 16
try:
    sc.cycles.device = 'GPU'
except Exception:
    pass
bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); C.view_layer.objects.active = ob
bk = sc.render.bake; bk.margin = 6
# color: diffuse color only; emission: the glow (both materials emit through their graphs)
set_active(imgs["color"]); bk.use_pass_direct = False; bk.use_pass_indirect = False; bk.use_pass_color = True
bpy.ops.object.bake(type='DIFFUSE')
set_active(imgs["emit"]); bpy.ops.object.bake(type='EMIT')
set_active(imgs["rough"]); bpy.ops.object.bake(type='ROUGHNESS')
set_active(imgs["normal"]); bk.normal_space = 'TANGENT'; bpy.ops.object.bake(type='NORMAL')
for k, im in imgs.items():
    im.filepath_raw = os.path.join(TEX, f"FM_Meteor_{k}.png"); im.file_format = 'PNG'; im.save()
print("tris", len(ob.data.polygons), "baked", list(imgs))

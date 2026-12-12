# V8 texture sim: a burning sheet (fuel from a thin slab, flames rising freely), high resolution on a small domain,
# no noise up-res (it reads as fur). Rendered later into looping flame-surface flipbooks.
# blender -b --python build_sheet.py -- RES OUT.blend
import bpy, sys, os
a = sys.argv[sys.argv.index("--") + 1 :]
RES, OUT = int(a[0]), a[1]
CACHE = os.path.join(os.path.dirname(OUT), f"cache_sheet_{RES}")
F0, F1 = 1, 150
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.frame_start, sc.frame_end = F0, F1
sc.render.fps = 30

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.35))
src = bpy.context.object
src.name = "Fuel"
src.scale = (7.0, 0.35, 0.3)
bpy.ops.object.transform_apply(scale=True)
fm = src.modifiers.new("Fluid", "FLUID")
fm.fluid_type = "FLOW"
fs = fm.flow_settings
fs.flow_type = "BOTH"
fs.flow_behavior = "INFLOW"
fs.flow_source = "MESH"
fs.surface_distance = 0.15
fs.volume_density = 1.0
fs.subframes = 1
fs.use_initial_velocity = True
fs.velocity_coord = (0, 0, 3.0)
fs.fuel_amount = 4.0
fs.temperature = 3.0
fs.density = 0.35
tex = bpy.data.textures.new("emitNoise", "CLOUDS")
tex.noise_scale = 0.35
tex.noise_depth = 2
tex.contrast = 2.2
fs.use_texture = True
fs.noise_texture = tex
fs.texture_map_type = "AUTO"
fs.texture_size = 1.0
fs.texture_offset = 0.0
fs.keyframe_insert("texture_offset", frame=F0)
fs.texture_offset = 9.0
fs.keyframe_insert("texture_offset", frame=F1)
src.hide_render = True

bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 0, 4))
tb = bpy.context.object
tb.field.strength = 3.0
tb.field.size = 0.9
tb.field.flow = 0.4
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 6.0))
dom = bpy.context.object
dom.name = "FireDomain"
dom.scale = (9.0, 1.8, 12.0)
bpy.ops.object.transform_apply(scale=True)
dm = dom.modifiers.new("Fluid", "FLUID")
dm.fluid_type = "DOMAIN"
d = dm.domain_settings
d.domain_type = "GAS"
d.resolution_max = RES
d.cache_directory = CACHE
d.cache_type = "ALL"
d.cache_frame_start, d.cache_frame_end = F0, F1
d.cache_data_format = "OPENVDB"
d.alpha = 0.0
d.beta = 2.2
d.vorticity = 0.5
d.use_dissolve_smoke = True
d.dissolve_speed = 5
d.burning_rate = 0.12
d.flame_smoke = 0.1
d.flame_vorticity = 1.0
d.flame_ignition = 0.7
d.flame_max_temp = 3.0
for s in ("front", "back", "right", "left", "top"):
    setattr(d, f"use_collision_border_{s}", False)
d.use_collision_border_bottom = True
d.use_noise = False
d.use_adaptive_domain = False
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("BUILT", OUT, RES)

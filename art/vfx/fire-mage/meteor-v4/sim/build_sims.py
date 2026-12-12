# Meteor V4 Mantaflow sims (offline, for flipbook atlases). One scene per run:
#   comet: fire + smoke streaming back from a sphere (the comet-head flame envelope, ref 067). The flow runs -Z so the
#          rendered cell has the head at the top and the flame streaming down (= texture "up" along the velocity in a
#          VelocityParallel particle).
#   boom:  the impact eruption (ref 068): a hard upward burst from the ground, white-hot core, then a smoke cap; plus a
#          slower ring of smoke rolling out along the ground.
# usage: blender -b --factory-startup --python build_sims.py -- WHICH RES OUT.blend CACHE_DIR
import bpy, sys, os

a = sys.argv[sys.argv.index("--") + 1:]
WHICH, RES, OUT, CACHE = a[0], int(a[1]), a[2], a[3]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.fps = 30


def clouds(name, size):
    t = bpy.data.textures.new(name, "CLOUDS")
    t.noise_scale = size
    t.noise_depth = 3
    t.contrast = 1.5
    return t


def flow(obj, fuel, temp, dens, vel, surf=1.0):
    fm = obj.modifiers.new("Fluid", "FLUID")
    fm.fluid_type = "FLOW"
    fs = fm.flow_settings
    fs.flow_type = "BOTH"
    fs.flow_behavior = "INFLOW"
    fs.flow_source = "MESH"
    fs.surface_distance = surf
    fs.volume_density = 0.6
    fs.subframes = 2
    fs.fuel_amount = fuel
    fs.temperature = temp
    fs.density = dens
    fs.smoke_color = (0.06, 0.05, 0.045)
    fs.use_initial_velocity = True
    fs.velocity_coord = vel
    fs.use_texture = True
    fs.noise_texture = clouds("emit_" + obj.name, 0.5)
    fs.texture_map_type = "AUTO"
    fs.texture_size = 0.4
    return fs


def domain(loc, size, f0, f1, alpha, beta, ground):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    dom = bpy.context.object
    dom.name = "Domain"
    dom.scale = size
    bpy.ops.object.transform_apply(scale=True)
    d = dom.modifiers.new("Fluid", "FLUID")
    d.fluid_type = "DOMAIN"
    d = d.domain_settings
    d.domain_type = "GAS"
    d.resolution_max = RES
    d.cache_directory = CACHE
    d.cache_type = "ALL"
    d.cache_frame_start, d.cache_frame_end = f0, f1
    d.cache_data_format = "OPENVDB"
    d.alpha = alpha
    d.beta = beta
    d.vorticity = 0.35
    d.use_dissolve_smoke = True
    d.dissolve_speed = 30
    d.burning_rate = 0.9
    d.flame_smoke = 0.9
    d.flame_vorticity = 1.4
    d.flame_ignition = 1.2
    d.flame_max_temp = 3.2
    for side in ("front", "back", "right", "left", "top", "bottom"):
        setattr(d, f"use_collision_border_{side}", side == "bottom" and ground)
    d.use_noise = RES >= 96
    d.noise_scale = 2
    d.noise_strength = 1.2
    return dom


if WHICH == "comet":
    sc.frame_start, sc.frame_end = 1, 110
    sc.gravity = (0, 0, 9.81)  # buoyancy then pushes the hot gas -Z: it streams back from the head like a fast fall
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=2.2, location=(0, 0, 0))
    src = bpy.context.object
    src.name = "Head"
    flow(src, 0.7, 2.0, 0.5, (0, 0, -22.0), 0.6)
    src.hide_render = True
    bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 0, -8))
    t = bpy.context.object
    t.field.strength = 14.0
    t.field.size = 1.6
    t.field.flow = 0.5
    bpy.ops.object.effector_add(type="WIND", location=(0, 0, 6))
    w = bpy.context.object
    w.field.strength = -30.0  # along the field's +Z axis, negative: blows -Z (the relative airflow past the meteor)
    dc = domain((0, 0, -9), (14, 14, 26), 1, 110, 0.0, 3.0, False); dc.modifiers["Fluid"].domain_settings.burning_rate = 0.55
else:
    sc.frame_start, sc.frame_end = 1, 96
    sc.gravity = (0, 0, -9.81)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=2.6, location=(0, 0, 1.2))
    src = bpy.context.object
    src.name = "Burst"
    fs = flow(src, 1.0, 3.0, 1.0, (0, 0, 22.0), 1.2)
    for attr, v0 in (("fuel_amount", 1.0), ("density", 1.0), ("temperature", 3.0)):
        setattr(fs, attr, v0)
        fs.keyframe_insert(attr, frame=10)
        setattr(fs, attr, 0.0)
        fs.keyframe_insert(attr, frame=14)
    src.hide_render = True
    # round 2: a hot emitter that RISES fast (z 1 -> 17 over 0.4 s) lays the vertical eruption column along its path;
    # inflow velocity alone burnt out at the ground in the first bake
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.8, location=(0, 0, 1.0))
    rise = bpy.context.object
    rise.name = "Rise"
    fq = flow(rise, 1.0, 3.2, 0.8, (0, 0, 30.0), 1.0)
    rise.keyframe_insert("location", frame=1)
    rise.location = (0, 0, 17.0)
    rise.scale = (0.55, 0.55, 0.55)
    rise.keyframe_insert("location", frame=13)
    rise.keyframe_insert("scale", frame=13)
    rise.scale = (1, 1, 1)
    rise.keyframe_insert("scale", frame=1)
    for attr, v0 in (("fuel_amount", 1.0), ("density", 0.8)):
        setattr(fq, attr, v0)
        fq.keyframe_insert(attr, frame=12)
        setattr(fq, attr, 0.0)
        fq.keyframe_insert(attr, frame=15)
    rise.hide_render = True
    bpy.ops.mesh.primitive_torus_add(major_radius=3.2, minor_radius=0.8, location=(0, 0, 0.6))
    ring = bpy.context.object
    ring.name = "Ring"
    fr = flow(ring, 0.25, 1.4, 1.2, (0, 0, 2.0), 1.0)
    fr.velocity_normal = 6.0
    for attr, v0 in (("fuel_amount", 0.25), ("density", 1.2)):
        setattr(fr, attr, v0)
        fr.keyframe_insert(attr, frame=4)
        setattr(fr, attr, 0.0)
        fr.keyframe_insert(attr, frame=8)
    ring.hide_render = True
    bpy.ops.object.effector_add(type="TURBULENCE", location=(0, 0, 8))
    t = bpy.context.object
    t.field.strength = 10.0
    t.field.size = 2.0
    t.field.flow = 0.4
    db = domain((0, 0, 14), (34, 34, 28), 1, 96, 0.05, 2.6, True); db.modifiers["Fluid"].domain_settings.burning_rate = 0.3
os.makedirs(CACHE, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("BUILT", WHICH, OUT)

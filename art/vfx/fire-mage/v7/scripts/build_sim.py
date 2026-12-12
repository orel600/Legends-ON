# V7 Inferno Tsunami: Mantaflow fire simulation scene, built from the V5 WaveRig5 guide (12 life stages, 17 lanes x 32).
# Usage: blender -b --python build_sim.py -- RES OUT.blend [CACHE_DIR]
# Axes: Blender x = rig X (forward = -X), y = -rig Z (width), z = rig Y (up). 1 BU = 1 stud. Wave-local (no drift: the
# game moves the whole effect forward). Time: 30 fps, frame 1 = cast t 0, frame 60 = t 1.97.
import bpy, json, math, sys, os

argv = sys.argv[sys.argv.index("--") + 1 :]
RES = int(argv[0])
OUT = argv[1]
CACHE = argv[2] if len(argv) > 2 else os.path.join(os.path.dirname(OUT), f"cache_r{RES}")
HERE = os.path.dirname(os.path.abspath(__file__))
ST = json.load(open(os.path.join(HERE, "..", "waverig5.json")))
FPS, F0, F1 = 30, 1, 60
LIFE, RISE = 1.55, 0.3

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.fps = FPS
sc.frame_start, sc.frame_end = F0, F1


def bl(p):
    return (p[0] / 100, -p[2] / 100, p[1] / 100)


# ---------------------------------------------------------------- the guide mesh: one closed profile loop per lane
NL, NP = 17, 32
loop_idx = list(range(16)) + list(range(30, 15, -1))  # back base->tip, inner (tip-1)->base: 31 verts, closed loop
NLOOP = len(loop_idx)


def crescent(p, l):
    # the V5 game's crescent: the ends roll lower and trail behind the centre (Tsunami5 laneH / laneLag)
    e = abs(l / (NL - 1) * 2 - 1)
    h = 1 - 0.30 * e ** 2.2
    lag = 4.5 * e ** 2.0
    x, y, z = p
    return (x * (0.7 + 0.3 * h) + lag, y, z * h)


def stage_verts(s):
    return [crescent(bl(ST[s][l][i]), l) for l in range(NL) for i in loop_idx]


verts = stage_verts(0)
faces = []
for l in range(NL - 1):
    for j in range(NLOOP):
        a, b = l * NLOOP + j, l * NLOOP + (j + 1) % NLOOP
        faces.append((a, b, b + NLOOP, a + NLOOP))
# end caps: the profile loops at both ends closed, so the wave is a solid body (volume emission fills it)
faces.append(tuple(range(NLOOP - 1, -1, -1)))
faces.append(tuple((NL - 1) * NLOOP + j for j in range(NLOOP)))
me = bpy.data.meshes.new("WaveGuide")
me.from_pydata(verts, [], faces)
me.update()
wave = bpy.data.objects.new("WaveGuide", me)
sc.collection.objects.link(wave)
wave.shape_key_add(name="Basis")
for s in range(12):
    k = wave.shape_key_add(name=f"s{s:02d}")
    for vi, co in enumerate(stage_verts(s)):
        k.data[vi].co = co
    k.value = 0.0


def outCubic(x):
    return 1 - (1 - x) ** 3


def lifeX(t):
    if t < RISE:
        return 0.27 * outCubic(t / RISE)
    return min(0.27 + 0.73 * (t - RISE) / (LIFE - RISE), 1.0)


kb = wave.data.shape_keys.key_blocks
for f in range(F0 - 2, F1 + 3):
    t = max(0.0, (f - F0) / FPS)
    x = lifeX(t) * 11
    k0 = min(int(math.floor(x)), 10)
    w = x - k0
    for s in range(12):
        val = (1 - w) if s == k0 else (w if s == k0 + 1 else 0.0)
        kb[f"s{s:02d}"].value = val
        kb[f"s{s:02d}"].keyframe_insert("value", frame=f)
for fc in wave.data.shape_keys.animation_data.action.fcurves if hasattr(wave.data.shape_keys.animation_data.action, "fcurves") else []:
    for p in fc.keyframe_points:
        p.interpolation = "LINEAR"

# emission weight: the back face and crest burn hardest, the inner face and the foot less (patchy via the flow texture)
vg = wave.vertex_groups.new(name="emit")
for l in range(NL):
    e = abs(l / (NL - 1) * 2 - 1)
    for j in range(NLOOP):
        u = j / 15 if j <= 15 else (NLOOP - j) / 15  # 0 at the ground .. 1 at the lip, both faces
        back = j <= 15
        wgt = (0.35 + 0.65 * u) * (1.0 if back else 0.55) * (1 - 0.5 * e ** 3)
        vg.add([l * NLOOP + j], wgt, "REPLACE")
sub = wave.modifiers.new("sub", "SUBSURF")
sub.levels = sub.render_levels = 1

# flow: fuel from the moving surface, carrying the surface's own velocity (so the fire rolls with the wave)
fm = wave.modifiers.new("Fluid", "FLUID")
fm.fluid_type = "FLOW"
fs = fm.flow_settings
fs.flow_type = "BOTH"
fs.flow_behavior = "INFLOW"
fs.flow_source = "MESH"
fs.use_plane_init = False
fs.surface_distance = 1.4
fs.volume_density = 0.45
fs.subframes = 2
fs.use_initial_velocity = True
fs.velocity_factor = 1.4
fs.velocity_normal = 0.6
fs.fuel_amount = 0.9
fs.temperature = 2.2
fs.density = 0.6
fs.smoke_color = (0.05, 0.03, 0.02)
fs.density_vertex_group = "emit"
# patchy, moving emission: a noise texture scrolled over time -> irregular tongues, no stripes
tex = bpy.data.textures.new("emitNoise", "CLOUDS")
tex.noise_scale = 0.9
tex.noise_depth = 3
tex.contrast = 1.6
fs.use_texture = True
fs.noise_texture = tex
fs.texture_map_type = "AUTO"
fs.texture_size = 0.35
fs.texture_offset = 0.0
fs.keyframe_insert("texture_offset", frame=F0)
fs.texture_offset = 3.0
fs.keyframe_insert("texture_offset", frame=F1)
# the fire stops feeding as the wave collapses
fs.keyframe_insert("fuel_amount", frame=int(F0 + (LIFE - 0.2) * FPS))
fs.fuel_amount = 0.0
fs.keyframe_insert("fuel_amount", frame=int(F0 + (LIFE + 0.05) * FPS))
fs.density = 0.6
fs.keyframe_insert("density", frame=int(F0 + (LIFE - 0.2) * FPS))
fs.density = 0.0
fs.keyframe_insert("density", frame=int(F0 + (LIFE + 0.05) * FPS))

# guide: a copy of the moving surface drags the gas along the wave's own motion (curl over and forward)
guide = wave.copy()
guide.data = wave.data.copy()
guide.name = "WaveGuideVel"
sc.collection.objects.link(guide)
guide.modifiers.remove(guide.modifiers["Fluid"])
gm = guide.modifiers.new("Fluid", "FLUID")
gm.fluid_type = "EFFECTOR"
es = gm.effector_settings
es.effector_type = "GUIDE"
es.guide_mode = "AVERAGED"
es.velocity_factor = 1.6
es.subframes = 2
es.use_plane_init = False
es.surface_distance = 1.6
guide.hide_render = True
wave.hide_render = True

# curl: a vortex on the hollow's axis (across the width) rolls the burning gas forward over the crest
bpy.ops.object.effector_add(type="VORTEX", location=(-7.0, 0, 6.5), rotation=(math.radians(90), 0, 0))
vort = bpy.context.object
vort.name = "Curl"
vort.field.strength = -6.0
vort.field.use_max_distance = True
vort.field.distance_max = 12.0
vort.field.falloff_type = "SPHERE"
vort.field.keyframe_insert("strength", frame=F0)
bpy.ops.object.effector_add(type="TURBULENCE", location=(-4, 0, 6))
turb = bpy.context.object
turb.name = "Turb"
turb.field.strength = 9.0
turb.field.size = 2.2
turb.field.flow = 0.6

# domain
bpy.ops.mesh.primitive_cube_add(size=1, location=(-8.0, 0, 10.0))
dom = bpy.context.object
dom.name = "FireDomain"
dom.scale = (44, 36, 24)
bpy.ops.object.transform_apply(scale=True)
dm = dom.modifiers.new("Fluid", "FLUID")
dm.fluid_type = "DOMAIN"
d = dm.domain_settings
d.domain_type = "GAS"
d.resolution_max = RES
d.time_scale = 1.0
d.cache_directory = CACHE
d.cache_type = "ALL"
d.cache_frame_start, d.cache_frame_end = F0, F1
d.cache_data_format = "OPENVDB"
d.alpha = 0.0  # smoke weight: no sinking
d.beta = 0.35  # heat buoyancy kept low: the wave's motion leads, not a column rising
d.vorticity = 0.25
d.use_dissolve_smoke = True
d.dissolve_speed = 8
d.burning_rate = 1.6
d.flame_smoke = 0.25
d.flame_vorticity = 1.2
d.flame_ignition = 1.1
d.flame_max_temp = 3.0
for side in ("front", "back", "right", "left", "top", "bottom"):
    setattr(d, f"use_collision_border_{side}", False)
d.use_guide = True
d.guide_source = "EFFECTOR"
d.guide_alpha = 4.0
d.guide_beta = 4
d.guide_vel_factor = 1.0
d.use_noise = RES >= 128
d.noise_scale = 2
d.noise_strength = 1.4
d.use_adaptive_domain = False

os.makedirs(CACHE, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("BUILT", OUT, "res", RES, "cache", CACHE)

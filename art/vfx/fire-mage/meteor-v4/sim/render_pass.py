# Render one atlas pass of a baked meteor sim (Cycles GPU, orthographic side view, square frames).
# blender -b SIM.blend --python render_pass.py -- PASS OUTDIR RES SPP F0:F1 CX,CZ SCALE
#   PASS fire:  flame emission on black (alpha derived in pack.py; additive particles in Roblox)
#   PASS smoke: smoke density only, transparent film; warm-grey, lit by a cool key from above and a warm fire glow
#               from below (never black ink: D4 of the V4 plan)
import bpy, sys, os, math
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
PASS, OUT, RES, SPP = a[0], a[1], int(a[2]), int(a[3])
F0, F1 = (int(x) for x in a[4].split(":"))
CX, CZ = (float(x) for x in a[5].split(","))
SCALE = float(a[6])
sc = bpy.context.scene
prefs = bpy.context.preferences.addons["cycles"].preferences
prefs.compute_device_type = "OPTIX"
prefs.get_devices()
for dv in prefs.devices:
    dv.use = dv.type != "CPU"
sc.render.engine = "CYCLES"
sc.cycles.device = "GPU"
sc.cycles.samples = SPP
sc.cycles.use_denoising = False
sc.cycles.volume_step_rate = 0.5
sc.cycles.volume_max_steps = 1024
sc.render.resolution_x = sc.render.resolution_y = RES
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_depth = "16"
sc.view_settings.view_transform = "Standard"
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]
dom = bpy.data.objects["Domain"]
m = bpy.data.materials.new("Atlas_" + PASS)
nt = m.node_tree
N, L = nt.nodes, nt.links
N.clear()
out = N.new("ShaderNodeOutputMaterial")
pv = N.new("ShaderNodeVolumePrincipled")
pv.inputs["Blackbody Intensity"].default_value = 0.0
if PASS == "fire":
    sc.render.film_transparent = False
    sc.render.image_settings.color_mode = "RGB"
    bg.inputs[1].default_value = 0.0
    af = N.new("ShaderNodeAttribute"); af.attribute_name = "flame"
    ramp = N.new("ShaderNodeValToRGB"); r = ramp.color_ramp
    # pale gold / amber active flame, deep red edge, brief white-hot core (policy 06 palette)
    r.elements[0].position, r.elements[0].color = 0.0, (0, 0, 0, 1)
    r.elements[1].position, r.elements[1].color = 1.0, (1.0, 0.96, 0.85, 1)
    for pos, col in ((0.08, (0.25, 0.02, 0.005, 1)), (0.25, (0.85, 0.16, 0.02, 1)), (0.45, (1.0, 0.45, 0.07, 1)),
                     (0.65, (1.0, 0.70, 0.25, 1)), (0.85, (1.0, 0.88, 0.55, 1))):
        e = r.elements.new(pos); e.color = col
    pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = 1.6
    mul = N.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = float(os.environ.get("FIRE_EMIT", "4"))
    L.new(af.outputs["Fac"], ramp.inputs["Fac"]); L.new(ramp.outputs["Color"], pv.inputs["Emission Color"])
    L.new(af.outputs["Fac"], pw.inputs[0]); L.new(pw.outputs[0], mul.inputs[0]); L.new(mul.outputs[0], pv.inputs["Emission Strength"])
    pv.inputs["Density"].default_value = 0.0
else:
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    bg.inputs[1].default_value = 0.35
    bg.inputs[0].default_value = (0.55, 0.58, 0.62, 1)  # cool sky fill
    ad = N.new("ShaderNodeAttribute"); ad.attribute_name = "density"
    mul = N.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = float(os.environ.get("SMOKE_DENS", "6"))
    L.new(ad.outputs["Fac"], mul.inputs[0]); L.new(mul.outputs[0], pv.inputs["Density"])
    pv.inputs["Color"].default_value = (0.42, 0.40, 0.38, 1)  # warm grey ash
    pv.inputs["Anisotropy"].default_value = 0.2
    sun = bpy.data.objects.new("Key", bpy.data.lights.new("Key", "SUN")); sc.collection.objects.link(sun)
    sun.data.energy = 3.0; sun.rotation_euler = (math.radians(35), math.radians(20), 0)
    glow = bpy.data.objects.new("Glow", bpy.data.lights.new("Glow", "AREA")); sc.collection.objects.link(glow)
    glow.data.energy = 4000; glow.data.size = 10; glow.data.color = (1.0, 0.45, 0.15)
    glow.location = (CX, -6, CZ - SCALE * 0.55); glow.rotation_euler = (math.radians(-120), 0, 0)
L.new(pv.outputs[0], out.inputs["Volume"])
dom.data.materials.clear()
dom.data.materials.append(m)
cam = bpy.data.cameras.new("AtlasCam"); cam.type = "ORTHO"; cam.ortho_scale = SCALE
co = bpy.data.objects.new("AtlasCam", cam); sc.collection.objects.link(co); sc.camera = co
co.location = Vector((CX, -60, CZ)); co.rotation_euler = (math.radians(90), 0, 0)
os.makedirs(OUT, exist_ok=True)
for f in range(F0, F1 + 1):
    sc.frame_set(f)
    sc.render.filepath = os.path.join(OUT, f"f{f:03d}.png")
    bpy.ops.render.render(write_still=True)
print("DONE", PASS, OUT)

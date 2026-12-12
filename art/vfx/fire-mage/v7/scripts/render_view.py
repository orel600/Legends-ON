# Render the baked fire from a camera. Usage:
# blender -b SIM.blend --python render_view.py -- VIEW OUTDIR W H SAMPLES STEP [clip_near clip_far]
# VIEW: side | game | q34 (the game's QASide / QABehind / QA34 cameras, in the wave's local frame at mid-life)
#       or ortho_side / ortho_back for atlas slices (with clip planes).
import bpy, sys, os, math
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1 :]
VIEW, OUT, W, H, SPP, STEP = a[0], a[1], int(a[2]), int(a[3]), int(a[4]), int(a[5])
CLIP = (float(a[6]), float(a[7])) if len(a) > 7 else None
F_ONLY = [int(x) for x in a[8].split(",")] if len(a) > 8 else None
sc = bpy.context.scene
os.makedirs(OUT, exist_ok=True)

# GPU
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind
        prefs.get_devices()
        if any(dv.type == kind for dv in prefs.devices):
            break
    except Exception:
        pass
for dv in prefs.devices:
    dv.use = dv.type != "CPU"
sc.render.engine = "CYCLES"
sc.cycles.device = "GPU"
sc.cycles.samples = SPP
sc.cycles.use_denoising = SPP >= 32
sc.cycles.volume_step_rate = 1.0
sc.cycles.volume_max_steps = 512
sc.render.film_transparent = False  # emission-only volume: alpha is derived from luminance in the atlas step
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"
sc.view_settings.look = "None"
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0

# fire material: thermal gradient on the flame field (white-hot core -> yellow -> orange -> deep red), thin dark smoke
dom = bpy.data.objects["FireDomain"]
m = bpy.data.materials.get("FireVol") or bpy.data.materials.new("FireVol")
m.use_nodes = True
nt = m.node_tree
nt.nodes.clear()
N = nt.nodes
out = N.new("ShaderNodeOutputMaterial")
pv = N.new("ShaderNodeVolumePrincipled")
af = N.new("ShaderNodeAttribute"); af.attribute_name = "flame"
ad = N.new("ShaderNodeAttribute"); ad.attribute_name = "density"
ramp = N.new("ShaderNodeValToRGB")
r = ramp.color_ramp
r.elements[0].position, r.elements[0].color = 0.0, (0.0, 0.0, 0.0, 1)
r.elements[1].position, r.elements[1].color = 1.0, (1.0, 0.97, 0.88, 1)
for pos, col in ((0.08, (0.25, 0.02, 0.005, 1)), (0.25, (0.85, 0.16, 0.02, 1)), (0.5, (1.0, 0.45, 0.06, 1)),
                 (0.75, (1.0, 0.78, 0.30, 1))):
    e = r.elements.new(pos); e.color = col
pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = float(os.environ.get("FIRE_POW", "1.8"))
mul = N.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = float(os.environ.get("FIRE_EMIT", "38"))
dmul = N.new("ShaderNodeMath"); dmul.operation = "MULTIPLY"; dmul.inputs[1].default_value = float(os.environ.get("FIRE_DENS", "1.2"))
L = nt.links
L.new(af.outputs["Fac"], ramp.inputs["Fac"])
L.new(ramp.outputs["Color"], pv.inputs["Emission Color"])
L.new(af.outputs["Fac"], pw.inputs[0]); L.new(pw.outputs[0], mul.inputs[0])
L.new(ad.outputs["Fac"], dmul.inputs[0])
# slice mask (atlas layers): SLICE="axis,lo,hi" keeps only the band lo..hi along x or y (soft 0.4-stud edges)
SL = os.environ.get("SLICE")
if SL:
    ax, lo, hi = SL.split(",")
    lo, hi = float(lo), float(hi)
    geo = N.new("ShaderNodeNewGeometry")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Position"], sep.inputs[0])
    m1 = N.new("ShaderNodeMapRange"); m1.interpolation_type = "SMOOTHSTEP"
    m1.inputs["From Min"].default_value, m1.inputs["From Max"].default_value = lo - 0.4, lo + 0.4
    m2 = N.new("ShaderNodeMapRange"); m2.interpolation_type = "SMOOTHSTEP"
    m2.inputs["From Min"].default_value, m2.inputs["From Max"].default_value = hi + 0.4, hi - 0.4
    comp = sep.outputs["X" if ax == "x" else "Y"]
    L.new(comp, m1.inputs["Value"]); L.new(comp, m2.inputs["Value"])
    mk = N.new("ShaderNodeMath"); mk.operation = "MULTIPLY"
    L.new(m1.outputs["Result"], mk.inputs[0]); L.new(m2.outputs["Result"], mk.inputs[1])
    e2 = N.new("ShaderNodeMath"); e2.operation = "MULTIPLY"
    d2 = N.new("ShaderNodeMath"); d2.operation = "MULTIPLY"
    L.new(mul.outputs[0], e2.inputs[0]); L.new(mk.outputs[0], e2.inputs[1])
    L.new(dmul.outputs[0], d2.inputs[0]); L.new(mk.outputs[0], d2.inputs[1])
    L.new(e2.outputs[0], pv.inputs["Emission Strength"]); L.new(d2.outputs[0], pv.inputs["Density"])
else:
    L.new(mul.outputs[0], pv.inputs["Emission Strength"]); L.new(dmul.outputs[0], pv.inputs["Density"])
pv.inputs["Color"].default_value = (0.04, 0.03, 0.025, 1)
pv.inputs["Blackbody Intensity"].default_value = 0.0
L.new(pv.outputs[0], out.inputs["Volume"])
dom.data.materials.clear()
dom.data.materials.append(m)

# cameras (game cameras converted into the wave frame: caster feet at x = +8, wave mid-life)
cam = bpy.data.cameras.new("C")
co = bpy.data.objects.new("Cam", cam)
sc.collection.objects.link(co)
sc.camera = co


def aim(pos, tgt, fov_v):
    co.location = Vector(pos)
    d = Vector(tgt) - Vector(pos)
    co.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.sensor_fit = "VERTICAL"
    cam.angle_y = math.radians(fov_v)


if VIEW == "side":
    aim((-10, -36, 6.5), (-10, 0, 6.5), 58)
elif VIEW == "game":
    aim((26, 0, 10), (-4, 0, 5), 70)
elif VIEW == "q34":
    aim((17, -16, 14), (-10, 0, 5), 62)
elif VIEW == "ortho_side":  # looking +y across the width: the C profile
    cam.type = "ORTHO"; cam.ortho_scale = float(os.environ.get("ORTHO", "34"))
    co.location = Vector((float(os.environ.get("CX", "-6")), -40, float(os.environ.get("CZ", "9"))))
    co.rotation_euler = (math.radians(90), 0, 0)
elif VIEW == "ortho_back":  # from behind the caster looking -x: the wave's face as the gameplay camera sees it
    cam.type = "ORTHO"; cam.ortho_scale = float(os.environ.get("ORTHO", "34"))
    co.location = Vector((40, float(os.environ.get("CY", "0")), float(os.environ.get("CZ", "9"))))
    co.rotation_euler = (math.radians(90), 0, math.radians(90))
if CLIP:
    cam.clip_start, cam.clip_end = CLIP

frames = F_ONLY or list(range(sc.frame_start, sc.frame_end + 1, STEP))
for f in frames:
    sc.frame_set(f)
    sc.render.filepath = os.path.join(OUT, f"f{f:03d}.png")
    bpy.ops.render.render(write_still=True)
print("RENDERED", VIEW, len(frames))

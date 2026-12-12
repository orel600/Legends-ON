# Render every atlas stream of the baked fire in one Blender session.
# blender -b SIM.blend --python render_atlas.py -- OUTDIR RES SPP FRAMES(a:b:step) [only_stream]
# A stream = one slice band (side: a width band; back: a depth band) x one tile (side: a length band; back: a width
# band), seen orthographically, square 18 x 18 studs, z 0..18. Emission only, on black (alpha derived in pack.py).
import bpy, sys, os, math, json
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1 :]
OUT, RES, SPP = a[0], int(a[1]), int(a[2])
f0, f1, st = (int(x) for x in a[3].split(":"))
ONLY = a[4] if len(a) > 4 else None
EMIT = float(os.environ.get("FIRE_EMIT", "3"))
POW = float(os.environ.get("FIRE_POW", "1.8"))
SQ = 20.0
Z0, Z1 = -0.5, 19.5

SIDE_SLICES = [(-18, -6), (-6, 6), (6, 18)]  # y bands
SIDE_TILES = [(-27, -7), (-7, 13)]  # x bands
BACK_SLICES = [(-27, -13.67), (-13.67, -0.33), (-0.33, 13)]  # x bands
BACK_TILES = [(-18, 0), (0, 18)]  # y bands
streams = []
for i, sb in enumerate(SIDE_SLICES):
    for j, tb in enumerate(SIDE_TILES):
        streams.append({"name": f"s{i}{j}", "axis": "side", "slice": sb, "tile": tb})
for i, sb in enumerate(BACK_SLICES):
    for j, tb in enumerate(BACK_TILES):
        streams.append({"name": f"b{i}{j}", "axis": "back", "slice": sb, "tile": tb})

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
sc.render.film_transparent = False
sc.render.resolution_x = sc.render.resolution_y = RES
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGB"
sc.render.image_settings.color_depth = "16"
sc.view_settings.view_transform = "Standard"
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0

dom = bpy.data.objects["FireDomain"]
m = bpy.data.materials.new("FireAtlas")
nt = m.node_tree
N, L = nt.nodes, nt.links
N.clear()
out = N.new("ShaderNodeOutputMaterial")
pv = N.new("ShaderNodeVolumePrincipled")
af = N.new("ShaderNodeAttribute"); af.attribute_name = "flame"
ramp = N.new("ShaderNodeValToRGB")
r = ramp.color_ramp
r.elements[0].position, r.elements[0].color = 0.0, (0.0, 0.0, 0.0, 1)
r.elements[1].position, r.elements[1].color = 1.0, (1.0, 0.97, 0.88, 1)
# thermal path (ref 188): deep red rim -> orange -> amber -> gold -> white-hot core
for pos, col in ((0.1, (0.22, 0.015, 0.004, 1)), (0.28, (0.80, 0.13, 0.015, 1)), (0.5, (1.0, 0.40, 0.05, 1)),
                 (0.72, (1.0, 0.70, 0.22, 1)), (0.9, (1.0, 0.90, 0.6, 1))):
    e = r.elements.new(pos); e.color = col
pw = N.new("ShaderNodeMath"); pw.operation = "POWER"; pw.inputs[1].default_value = POW
mul = N.new("ShaderNodeMath"); mul.operation = "MULTIPLY"; mul.inputs[1].default_value = EMIT
L.new(af.outputs["Fac"], ramp.inputs["Fac"])
L.new(ramp.outputs["Color"], pv.inputs["Emission Color"])
L.new(af.outputs["Fac"], pw.inputs[0]); L.new(pw.outputs[0], mul.inputs[0])
geo = N.new("ShaderNodeNewGeometry")
sep = N.new("ShaderNodeSeparateXYZ")
L.new(geo.outputs["Position"], sep.inputs[0])


def band(comp_name):
    m1 = N.new("ShaderNodeMapRange"); m1.interpolation_type = "SMOOTHSTEP"
    m2 = N.new("ShaderNodeMapRange"); m2.interpolation_type = "SMOOTHSTEP"
    comp = sep.outputs[comp_name]
    L.new(comp, m1.inputs["Value"]); L.new(comp, m2.inputs["Value"])
    mk = N.new("ShaderNodeMath"); mk.operation = "MULTIPLY"
    L.new(m1.outputs["Result"], mk.inputs[0]); L.new(m2.outputs["Result"], mk.inputs[1])
    return m1, m2, mk


bx1, bx2, bxk = band("X")
by1, by2, byk = band("Y")
mk = N.new("ShaderNodeMath"); mk.operation = "MULTIPLY"
L.new(bxk.outputs[0], mk.inputs[0]); L.new(byk.outputs[0], mk.inputs[1])
e2 = N.new("ShaderNodeMath"); e2.operation = "MULTIPLY"
L.new(mul.outputs[0], e2.inputs[0]); L.new(mk.outputs[0], e2.inputs[1])
L.new(e2.outputs[0], pv.inputs["Emission Strength"])
pv.inputs["Density"].default_value = 0.0
pv.inputs["Blackbody Intensity"].default_value = 0.0
L.new(pv.outputs[0], out.inputs["Volume"])
dom.data.materials.clear()
dom.data.materials.append(m)
SOFT = 0.6


OUTER = {-18.0, 18.0, -27.0, 13.0}  # the fire's outer limits: a long fade inside, never a cut
SOFT_OUT = 3.0


def setband(m1, m2, lo, hi):
    sl = SOFT_OUT if lo in OUTER else SOFT
    sh = SOFT_OUT if hi in OUTER else SOFT
    m1.inputs["From Min"].default_value, m1.inputs["From Max"].default_value = lo - sl, lo + sl
    m2.inputs["From Min"].default_value, m2.inputs["From Max"].default_value = hi + sh, hi - sh


cam = bpy.data.cameras.new("AtlasCam")
cam.type = "ORTHO"
cam.ortho_scale = SQ
co = bpy.data.objects.new("AtlasCam", cam)
sc.collection.objects.link(co)
sc.camera = co
meta = []
for s in streams:
    if ONLY and s["name"] != ONLY:
        continue
    tlo, thi = s["tile"]
    tc = (tlo + thi) / 2
    zc = (Z0 + Z1) / 2
    if s["axis"] == "side":
        setband(by1, by2, *s["slice"]); setband(bx1, bx2, tlo, thi)
        co.location = Vector((tc, -60, zc)); co.rotation_euler = (math.radians(90), 0, 0)
        ctr = (tc, (s["slice"][0] + s["slice"][1]) / 2, zc)
    else:
        setband(bx1, bx2, *s["slice"]); setband(by1, by2, tlo, thi)
        co.location = Vector((60, tc, zc)); co.rotation_euler = (math.radians(90), 0, math.radians(90))
        ctr = ((s["slice"][0] + s["slice"][1]) / 2, tc, zc)
    d = os.path.join(OUT, s["name"])
    os.makedirs(d, exist_ok=True)
    for f in range(f0, f1 + 1, st):
        sc.frame_set(f)
        sc.render.filepath = os.path.join(d, f"f{f:03d}.png")
        bpy.ops.render.render(write_still=True)
    meta.append({"name": s["name"], "axis": s["axis"], "center_blender": ctr, "size": SQ})
    print("STREAM", s["name"], flush=True)
json.dump(meta, open(os.path.join(OUT, f"meta{'_' + ONLY if ONLY else ''}.json"), "w"), indent=1)
print("DONE")

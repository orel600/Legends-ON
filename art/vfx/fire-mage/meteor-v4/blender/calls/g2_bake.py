# Bake high -> shell low (game-ready.md section 4), 1024 px, Cycles GPU, private bake scene. Maps for Roblox
# SurfaceAppearance: color (RGBA: alpha = 0 in the main fissures -> cut out over the Neon core), normal (OpenGL),
# roughness, emissive mask (fine crack web + hot rims). Plus a separate crack mask PNG.
import os
import numpy as np
OUT = r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor-v4\tex"
os.makedirs(OUT, exist_ok=True)
hi, low = D.objects["Meteor_Hi"], D.objects["FM_MeteorV4_Shell"]
mat = D.materials["MeteorRock"]; nt = mat.node_tree
outn = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
attr = {n.attribute_name: n for n in nt.nodes if n.type == 'ATTRIBUTE'}
fine = next(n for n in nt.nodes if n.type == 'MATH' and n.operation == 'MULTIPLY' and any(l.from_node == attr["near"] for l in n.inputs[1].links))
emi = nt.nodes.new("ShaderNodeEmission"); emi.inputs["Strength"].default_value = 1.0
# emissive mask = max(fine web, 0.55 * bleed^1.5)  (rims glow, fading off the seams)
bp = nt.nodes.new("ShaderNodeMath"); bp.operation = 'POWER'; bp.inputs[1].default_value = 1.5; nt.links.new(attr["bleed"].outputs["Fac"], bp.inputs[0])
bm_ = nt.nodes.new("ShaderNodeMath"); bm_.operation = 'MULTIPLY'; bm_.inputs[1].default_value = 0.55; nt.links.new(bp.outputs[0], bm_.inputs[0])
em_mask = nt.nodes.new("ShaderNodeMath"); em_mask.operation = 'MAXIMUM'; nt.links.new(fine.outputs[0], em_mask.inputs[0]); nt.links.new(bm_.outputs[0], em_mask.inputs[1])
# low material receives the bake
lm = D.materials.get("FM_MeteorV4_bake") or D.materials.new("FM_MeteorV4_bake")
lnt = lm.node_tree; low.data.materials.clear(); low.data.materials.append(lm)
RES = 1024
imgs = {}
for key, data in (("color", False), ("normal", True), ("rough", True), ("emit", True), ("crack", True)):
    nm = "FM_MeteorV4_" + key
    old = D.images.get(nm)
    if old: D.images.remove(old)
    im = D.images.new(nm, RES, RES, alpha=False, float_buffer=(key == "normal"), is_data=data); imgs[key] = im
node = lnt.nodes.new("ShaderNodeTexImage")
sc = D.scenes.new("MeteorBake"); vl = sc.view_layers[0]
for o in (hi, low): sc.collection.objects.link(o)
sc.render.engine = 'CYCLES'; sc.cycles.samples = 16
try:
    C.preferences.addons['cycles'].preferences.compute_device_type = 'CUDA'; C.preferences.addons['cycles'].preferences.get_devices()
    for dv in C.preferences.addons['cycles'].preferences.devices: dv.use = (dv.type != 'CPU')
    sc.cycles.device = 'GPU'
except Exception as e:
    print("GPU off:", e)
hv, lv = hi.hide_get(), low.hide_get()
hi.hide_set(False); low.hide_set(False)
def bake(key, btype, **kw):
    node.image = imgs[key]; lnt.nodes.active = node
    with C.temp_override(scene=sc, view_layer=vl, active_object=low, object=low, selected_objects=[hi, low], selected_editable_objects=[hi, low]):
        for o in (hi, low): o.select_set(True, view_layer=vl)
        vl.objects.active = low
        bpy.ops.object.bake(type=btype, use_selected_to_active=True, cage_extrusion=0.06, max_ray_distance=0.2, margin=8, margin_type='EXTEND', use_clear=True, **kw)
    im = imgs[key]; im.filepath_raw = os.path.join(OUT, im.name + ".png"); im.file_format = 'PNG'; im.save()
# colour = rock + heated rims only (the fissure glow is emissive / cut out, never orange paint)
bc_link = bsdf.inputs["Base Color"].links[0]; bc_from = bc_link.from_socket
mixr = next(n for n in nt.nodes if n.type == 'MIX' and n.inputs["B"].default_value[0] < 0.3 and n.data_type == 'RGBA')
nt.links.new(mixr.outputs["Result"], bsdf.inputs["Base Color"])
bake("color", 'DIFFUSE', pass_filter={'COLOR'})
nt.links.new(bc_from, bsdf.inputs["Base Color"])
bake("normal", 'NORMAL', normal_space='TANGENT')
bake("rough", 'ROUGHNESS')
link = nt.links.new(emi.outputs[0], outn.inputs["Surface"])
nt.links.new(em_mask.outputs[0], emi.inputs["Color"]); bake("emit", 'EMIT')
nt.links.new(attr["crack"].outputs["Fac"], emi.inputs["Color"]); bake("crack", 'EMIT')
nt.links.new(bsdf.outputs[0], outn.inputs["Surface"])
for n in (emi, bp, bm_, em_mask): nt.nodes.remove(n)
D.scenes.remove(sc); hi.hide_set(hv); low.hide_set(lv)
# Roblox colour map: RGBA, alpha cut in the main fissures (soft edge so the cut is antialiased)
def arr(im):
    a = np.empty(len(im.pixels), np.float32); im.pixels.foreach_get(a); return a.reshape(RES, RES, 4)
col, cr = arr(imgs["color"]), arr(imgs["crack"])[..., 0]
alpha = np.clip(1.0 - (cr - 0.18) / 0.22, 0, 1)
rgba = col.copy(); rgba[..., 3] = alpha
out = D.images.new("FM_MeteorV4_colorA", RES, RES, alpha=True); out.pixels.foreach_set(rgba.ravel())
out.filepath_raw = os.path.join(OUT, "FM_MeteorV4_colorA.png"); out.file_format = 'PNG'; out.save()
print("baked", sorted(os.listdir(OUT)), "cut share", float((alpha < 0.5).mean()))

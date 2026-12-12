# Look-dev material on the high (also the bake source): basalt/charcoal rock, glow in the fissures, hot bleed on rims.
ob = D.objects["Meteor_Hi"]
m = D.materials.get("MeteorRock") or D.materials.new("MeteorRock")
nt = m.node_tree; nt.nodes.clear()
def n(t, x, y, **kw):
    node = nt.nodes.new(t); node.location = (x, y)
    for k, v in kw.items(): setattr(node, k, v)
    return node
out = n("ShaderNodeOutputMaterial", 900, 0); bsdf = n("ShaderNodeBsdfPrincipled", 600, 0)
ac = n("ShaderNodeAttribute", -900, 200, attribute_name="crack"); an = n("ShaderNodeAttribute", -1500, 0, attribute_name="near")
# secondary crack web, in the shader so it stays crisp in the bake: warped Voronoi distance-to-edge, cut into runs,
# kept near the main seams so cracks branch off them (no planar cuts: this is a mask + bump only)
tc0 = n("ShaderNodeTexCoord", -2100, 0)
wn = n("ShaderNodeTexNoise", -1900, 100); wn.inputs["Scale"].default_value = 1.1; wn.inputs["Detail"].default_value = 3.0
wsub = n("ShaderNodeVectorMath", -1700, 100, operation='SUBTRACT'); wsub.inputs[1].default_value = (0.5, 0.5, 0.5)
wsc = n("ShaderNodeVectorMath", -1550, 100, operation='SCALE'); wsc.inputs["Scale"].default_value = 0.8
wad = n("ShaderNodeVectorMath", -1400, 150, operation='ADD')
nt.links.new(tc0.outputs["Object"], wn.inputs["Vector"]); nt.links.new(wn.outputs["Color"], wsub.inputs[0])
nt.links.new(wsub.outputs[0], wsc.inputs[0]); nt.links.new(tc0.outputs["Object"], wad.inputs[0]); nt.links.new(wsc.outputs[0], wad.inputs[1])
vor = n("ShaderNodeTexVoronoi", -1250, 150, feature='DISTANCE_TO_EDGE'); vor.inputs["Scale"].default_value = 2.2
nt.links.new(wad.outputs[0], vor.inputs["Vector"])
edge = n("ShaderNodeMapRange", -1100, 150); edge.inputs["From Min"].default_value = 0.0; edge.inputs["From Max"].default_value = 0.012
edge.inputs["To Min"].default_value = 1.0; edge.inputs["To Max"].default_value = 0.0
nt.links.new(vor.outputs["Distance"], edge.inputs["Value"])
sn = n("ShaderNodeTexNoise", -1250, -100); sn.inputs["Scale"].default_value = 3.7; sn.inputs["Detail"].default_value = 1.0
nt.links.new(wad.outputs[0], sn.inputs["Vector"])
seg = n("ShaderNodeMapRange", -1100, -100); seg.inputs["From Min"].default_value = 0.5; seg.inputs["From Max"].default_value = 0.62
nt.links.new(sn.outputs["Fac"], seg.inputs["Value"])
m1 = n("ShaderNodeMath", -950, 50, operation='MULTIPLY'); nt.links.new(edge.outputs["Result"], m1.inputs[0]); nt.links.new(seg.outputs["Result"], m1.inputs[1])
af = n("ShaderNodeMath", -820, 0, operation='MULTIPLY'); nt.links.new(m1.outputs[0], af.inputs[0]); nt.links.new(an.outputs["Fac"], af.inputs[1])
af.outputs[0].name
ab = n("ShaderNodeAttribute", -900, -200, attribute_name="bleed")
tc = n("ShaderNodeTexCoord", -1300, -500)
# rock albedo: dark basalt with mottled grey-brown variation and a few lighter ash-grey highlights on knobs
nz = n("ShaderNodeTexNoise", -900, -500); nz.inputs["Scale"].default_value = 3.0; nz.inputs["Detail"].default_value = 8.0
nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
ramp = n("ShaderNodeValToRGB", -650, -500); el = ramp.color_ramp.elements
el[0].position, el[0].color = 0.35, (0.020, 0.019, 0.019, 1); el[1].position, el[1].color = 0.75, (0.085, 0.080, 0.078, 1)
nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
# heat colour on the rock rims: deep red-brown where the bleed is high
mixr = n("ShaderNodeMix", -300, -300, data_type='RGBA'); mixr.inputs["B"].default_value = (0.22, 0.045, 0.012, 1)
pw = n("ShaderNodeMath", -500, -200, operation='POWER'); pw.inputs[1].default_value = 2.2
nt.links.new(ab.outputs["Fac"], pw.inputs[0]); nt.links.new(pw.outputs[0], mixr.inputs["Factor"])
nt.links.new(ramp.outputs["Color"], mixr.inputs["A"])
# fissure mask = max(crack, fine)
mx = n("ShaderNodeMath", -600, 100, operation='MAXIMUM'); nt.links.new(ac.outputs["Fac"], mx.inputs[0]); nt.links.new(af.outputs[0], mx.inputs[1])
mixc = n("ShaderNodeMix", 0, -100, data_type='RGBA'); mixc.inputs["B"].default_value = (1.0, 0.42, 0.08, 1)
nt.links.new(mx.outputs[0], mixc.inputs["Factor"]); nt.links.new(mixr.outputs["Result"], mixc.inputs["A"])
nt.links.new(mixc.outputs["Result"], bsdf.inputs["Base Color"])
# emission: fissures white-gold at the core of the crack, orange at the rims; bleed adds a faint rim glow
em = n("ShaderNodeValToRGB", -300, 300); e = em.color_ramp.elements
e[0].position, e[0].color = 0.0, (0, 0, 0, 1); e[1].position, e[1].color = 1.0, (1.0, 0.62, 0.18, 1)
emx = n("ShaderNodeMath", -450, 300, operation='MAXIMUM'); bl2 = n("ShaderNodeMath", -600, 350, operation='MULTIPLY'); bl2.inputs[1].default_value = 0.18
nt.links.new(ab.outputs["Fac"], bl2.inputs[0]); nt.links.new(mx.outputs[0], emx.inputs[0]); nt.links.new(bl2.outputs[0], emx.inputs[1])
nt.links.new(emx.outputs[0], em.inputs["Fac"])
nt.links.new(em.outputs["Color"], bsdf.inputs["Emission Color"]); bsdf.inputs["Emission Strength"].default_value = 3.0
rr = n("ShaderNodeMapRange", 0, 200); rr.inputs["From Min"].default_value = 0; rr.inputs["From Max"].default_value = 1
rr.inputs["To Min"].default_value = 0.88; rr.inputs["To Max"].default_value = 0.55
nt.links.new(mx.outputs[0], rr.inputs["Value"]); nt.links.new(rr.outputs["Result"], bsdf.inputs["Roughness"])
bump = n("ShaderNodeBump", 300, -400); bump.inputs["Strength"].default_value = 0.8; bump.inputs["Distance"].default_value = 0.01
inv = n("ShaderNodeMath", 150, -400, operation='SUBTRACT'); inv.inputs[0].default_value = 1.0; nt.links.new(af.outputs[0], inv.inputs[1])
nt.links.new(inv.outputs[0], bump.inputs["Height"]); nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
nt.links.new(bsdf.outputs[0], out.inputs[0])
ob.data.materials.clear(); ob.data.materials.append(m)
print("material ok")

# Look material on the high poly: charcoal basalt crust, molten cracks by the "heat" attribute (thermal ramp, ref 060)
ob = D.objects["FM_Meteor_Hi"]
m = D.materials.get("FM_MeteorHi") or D.materials.new("FM_MeteorHi")
m.use_nodes = True
nt = m.node_tree; nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
h = nt.nodes.new("ShaderNodeAttribute"); h.attribute_name = "heat"
ramp = nt.nodes.new("ShaderNodeValToRGB")
e = ramp.color_ramp.elements
e[0].position, e[0].color = 0.05, (0, 0, 0, 1)
e[1].position, e[1].color = 1.0, (1.0, 0.85, 0.45, 1)
for pos, c in ((0.25, (0.35, 0.03, 0.005, 1)), (0.5, (0.95, 0.2, 0.02, 1)), (0.78, (1.0, 0.5, 0.08, 1))):
    el = e.new(pos); el.color = c
# crust albedo: dark basalt with noise variation, scorched lighter near cracks
nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 18; nz.inputs["Detail"].default_value = 8
cr = nt.nodes.new("ShaderNodeValToRGB")
cr.color_ramp.elements[0].color = (0.018, 0.016, 0.015, 1); cr.color_ramp.elements[1].color = (0.075, 0.06, 0.052, 1)
c = nt.nodes.new("ShaderNodeAttribute"); c.attribute_name = "crack"
mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'
nt.links.new(nz.outputs["Fac"], cr.inputs["Fac"])
nt.links.new(cr.outputs["Color"], mix.inputs[6])
mix.inputs[7].default_value = (0.16, 0.05, 0.02, 1)  # scorched rim of the cracks
nt.links.new(c.outputs["Fac"], mix.inputs["Factor"])
nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.82
nt.links.new(h.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
bsdf.inputs["Emission Strength"].default_value = 6.0
nt.links.new(bsdf.outputs[0], out.inputs[0])
ob.data.materials.clear(); ob.data.materials.append(m)

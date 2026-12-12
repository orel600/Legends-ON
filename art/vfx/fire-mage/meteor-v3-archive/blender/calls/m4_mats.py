# Look-dev materials: molten core (thermal ramp, white-hot to deep red by a noise field), basalt slabs with a rough
# bumped surface and a hot underside rim toward the leading face (ref 060: glowing seams, charcoal plates)
def mat(name):
    m = D.materials.get(name) or D.materials.new(name); m.use_nodes = True; m.node_tree.nodes.clear(); return m, m.node_tree
m, nt = mat("FM_MeteorCore")
out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission")
nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 3.5; nz.inputs["Detail"].default_value = 6
ramp = nt.nodes.new("ShaderNodeValToRGB"); e = ramp.color_ramp.elements
e[0].position, e[0].color = 0.3, (0.5, 0.04, 0.005, 1); e[1].position, e[1].color = 0.72, (1.0, 0.82, 0.4, 1)
el = e.new(0.5); el.color = (1.0, 0.32, 0.03, 1)
nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"]); nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
em.inputs["Strength"].default_value = 4.0; nt.links.new(em.outputs[0], out.inputs[0])
D.objects["FM_MeteorCore"].data.materials.clear(); D.objects["FM_MeteorCore"].data.materials.append(m)
m, nt = mat("FM_MeteorCrust")
out = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled")
tc = nt.nodes.new("ShaderNodeTexCoord")
n1 = nt.nodes.new("ShaderNodeTexNoise"); n1.inputs["Scale"].default_value = 9; n1.inputs["Detail"].default_value = 10; n1.inputs["Roughness"].default_value = 0.65
vo = nt.nodes.new("ShaderNodeTexVoronoi"); vo.inputs["Scale"].default_value = 22
cr = nt.nodes.new("ShaderNodeValToRGB"); c = cr.color_ramp.elements
c[0].color = (0.022, 0.02, 0.019, 1); c[1].color = (0.16, 0.135, 0.12, 1)
for L in ((tc.outputs["Object"], n1.inputs["Vector"]), (tc.outputs["Object"], vo.inputs["Vector"]), (n1.outputs["Fac"], cr.inputs["Fac"]), (cr.outputs["Color"], b.inputs["Base Color"])):
    nt.links.new(*L)
bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.9; bump.inputs["Distance"].default_value = 0.02
mx = nt.nodes.new("ShaderNodeMath"); mx.operation = 'ADD'
nt.links.new(n1.outputs["Fac"], mx.inputs[0]); nt.links.new(vo.outputs["Distance"], mx.inputs[1])
nt.links.new(mx.outputs[0], bump.inputs["Height"]); nt.links.new(bump.outputs[0], b.inputs["Normal"])
rr = nt.nodes.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value = 0.62; rr.inputs["To Max"].default_value = 0.95
nt.links.new(n1.outputs["Fac"], rr.inputs["Value"]); nt.links.new(rr.outputs["Result"], b.inputs["Roughness"])
wa = nt.nodes.new("ShaderNodeAttribute"); wa.attribute_name = "wall"
wr = nt.nodes.new("ShaderNodeValToRGB"); w_ = wr.color_ramp.elements
w_[0].position, w_[0].color = 0.15, (0, 0, 0, 1); w_[1].position, w_[1].color = 1.0, (1.0, 0.45, 0.06, 1)
el = w_.new(0.5); el.color = (0.6, 0.08, 0.01, 1)
# fine molten veins inside the plates (ref 060's branching hairline cracks): a voronoi edge mask, thin
ve = nt.nodes.new("ShaderNodeTexVoronoi"); ve.feature = 'DISTANCE_TO_EDGE'; ve.inputs["Scale"].default_value = 2.4
wn = nt.nodes.new("ShaderNodeTexNoise"); wn.inputs["Scale"].default_value = 2.5; wn.inputs["Detail"].default_value = 3
wm = nt.nodes.new("ShaderNodeMix"); wm.data_type = 'VECTOR'; wm.inputs["Factor"].default_value = 0.35
nt.links.new(tc.outputs["Object"], wm.inputs[4]); nt.links.new(wn.outputs["Color"], wm.inputs[5])
nt.links.new(tc.outputs["Object"], wn.inputs["Vector"])
nt.links.new(wm.outputs[1], ve.inputs["Vector"])
vr = nt.nodes.new("ShaderNodeMapRange"); vr.inputs["From Min"].default_value = 0.0; vr.inputs["From Max"].default_value = 0.02
vr.inputs["To Min"].default_value = 0.75; vr.inputs["To Max"].default_value = 0.0
nt.links.new(ve.outputs["Distance"], vr.inputs["Value"])
mk = nt.nodes.new("ShaderNodeTexNoise"); mk.inputs["Scale"].default_value = 1.6
nt.links.new(tc.outputs["Object"], mk.inputs["Vector"])
mkr = nt.nodes.new("ShaderNodeMapRange"); mkr.inputs["From Min"].default_value = 0.5; mkr.inputs["From Max"].default_value = 0.62
nt.links.new(mk.outputs["Fac"], mkr.inputs["Value"])
vm = nt.nodes.new("ShaderNodeMath"); vm.operation = 'MULTIPLY'
nt.links.new(vr.outputs["Result"], vm.inputs[0]); nt.links.new(mkr.outputs["Result"], vm.inputs[1])
mxv = nt.nodes.new("ShaderNodeMath"); mxv.operation = 'MAXIMUM'
nt.links.new(wa.outputs["Fac"], mxv.inputs[0]); nt.links.new(vm.outputs[0], mxv.inputs[1])
nt.links.new(mxv.outputs[0], wr.inputs["Fac"]); nt.links.new(wr.outputs["Color"], b.inputs["Emission Color"])
b.inputs["Emission Strength"].default_value = 3.0
nt.links.new(b.outputs[0], out.inputs[0])
for o in D.objects:
    if o.name.startswith("FM_MeteorSlab"):
        o.data.materials.clear(); o.data.materials.append(m)

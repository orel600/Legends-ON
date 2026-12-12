# Wire the baked maps into the shell's material (what the engine will show), hide the high and the decimate test.
import os
TEX = r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor-v4\tex"
sh = D.objects["FM_MeteorV4_Shell"]
m = D.materials.get("FM_MeteorV4_game") or D.materials.new("FM_MeteorV4_game"); nt = m.node_tree; nt.nodes.clear()
outn = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled")
def tex(k, data):
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = D.images.load(os.path.join(TEX, f"FM_MeteorV4_{k}.png"), check_existing=True); n.image.reload()
    if data: n.image.colorspace_settings.name = 'Non-Color'
    return n
c, nm, r, e = tex("colorA", False), tex("normal", True), tex("rough", True), tex("emit", True)
nmap = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(c.outputs["Color"], b.inputs["Base Color"]); nt.links.new(c.outputs["Alpha"], b.inputs["Alpha"])
nt.links.new(nm.outputs["Color"], nmap.inputs["Color"]); nt.links.new(nmap.outputs["Normal"], b.inputs["Normal"])
nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs["Factor"].default_value = 1.0
mul.inputs["B"].default_value = (1.0, 0.45, 0.1, 1); nt.links.new(e.outputs["Color"], mul.inputs["A"])
nt.links.new(mul.outputs["Result"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 3.0
nt.links.new(b.outputs[0], outn.inputs[0])
m.blend_method = 'HASHED' if hasattr(m, "blend_method") else None
sh.data.materials.clear(); sh.data.materials.append(m)
D.objects["Meteor_Hi"].hide_set(True); D.objects["Meteor_Hi"].hide_render = True
for o in D.collections["03 - Body"].objects: o.hide_set(True); o.hide_render = True
print("wired")

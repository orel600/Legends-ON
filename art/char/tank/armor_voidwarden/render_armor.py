# Eevee preview of the Voidwarden set on the Tank body: front / 3-4 / side / back. Glow via the emissive mask.
# Run: blender -b <out>/tank_armor_Voidwarden.blend -P render_armor.py -- <out_dir>
import math
import os
import sys

import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index('--') + 1]
R = os.path.join(OUT, 'renders'); os.makedirs(R, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
sc.render.resolution_x, sc.render.resolution_y = 900, 1200
sc.view_settings.view_transform = 'AgX' if 'AgX' in [i.identifier for i in sc.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Filmic'

# material: palette colour + metal/rough maps + emission from the mask
m = bpy.data.materials['Set_Voidwarden_Mat']; nt = m.node_tree
bs = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
tex = [n for n in nt.nodes if n.type == 'TEX_IMAGE'][0]
def img_node(name):
    n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load(os.path.join(OUT, 'export', name + '.png'))
    n.image.colorspace_settings.name = 'Non-Color'; n.interpolation = 'Closest'
    nt.links.new(tex.inputs['Vector'] if False else n.inputs['Vector'], nt.nodes.new('ShaderNodeUVMap').outputs[0])
    return n
met = img_node('Set_Voidwarden_metalness'); rou = img_node('Set_Voidwarden_roughness'); em = img_node('Set_Voidwarden_emissive_mask')
nt.links.new(met.outputs['Color'], bs.inputs['Metallic']); nt.links.new(rou.outputs['Color'], bs.inputs['Roughness'])
nt.links.new(tex.outputs['Color'], bs.inputs['Emission Color'])
mul = nt.nodes.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = 3.0
nt.links.new(em.outputs['Color'], mul.inputs[0]); nt.links.new(mul.outputs[0], bs.inputs['Emission Strength'])

# body: matte dark skin-ish grey so the armour reads
for o in bpy.data.objects:
    if o.type == 'MESH' and not o.name.startswith('SG_') and not o.name.startswith('Set_'):
        bm = bpy.data.materials.new('BodyPreview'); bm.use_nodes = True
        p = bm.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = (0.09, 0.08, 0.1, 1)
        p.inputs['Roughness'].default_value = 0.7
        o.data.materials.clear(); o.data.materials.append(bm)

w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.03, 0.035, 0.05, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.6
def light(name, loc, energy, col):
    ld = bpy.data.lights.new(name, 'AREA'); ld.energy = energy; ld.color = col; ld.size = 4
    ob = bpy.data.objects.new(name, ld); sc.collection.objects.link(ob); ob.location = loc
    ob.rotation_euler = (Vector((0, 0, 0.5)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
light('Key', (4, -6, 5), 900, (1.0, 0.95, 0.9)); light('Rim', (-4, 6, 4), 700, (0.55, 0.4, 1.0))
light('Fill', (-6, -3, 1), 250, (0.6, 0.7, 1.0))

cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 60
target = Vector((0, 0, 0.0))
for name, ang, dist, tz, z in [('front', 0, 15, 0.0, 0.6), ('q34', 35, 15, 0.0, 1.2), ('side', 90, 15, 0.0, 0.6),
                               ('back', 180, 15, 0.0, 0.6), ('upper', 20, 8, 1.3, 2.4)]:
    a = math.radians(ang); t = Vector((0, 0, tz))
    cam.location = Vector((math.sin(a) * dist, -math.cos(a) * dist, z + tz))
    cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(R, f'voidwarden_{name}.png'); bpy.ops.render.render(write_still=True)
print('RENDERED')

# Preview of the rod with real maps (metal/rough/emissive from the palette PNGs) under the LOOK_SPEC light rig.
# Run: blender -b <out>/char_tank_rod_v3.blend -P render_rod.py -- <out> <png>
import math
import os
import sys

import bpy
from mathutils import Vector

OUT, PNG = sys.argv[sys.argv.index('--') + 1:][:2]
sc = bpy.context.scene
ob = [o for o in sc.objects if o.type == 'MESH'][0]
mat = ob.data.materials[0]; nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']
uvn = nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map = 'PaletteUV'


def tex(name, cs='Non-Color'):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(OUT, name))
    t.image.colorspace_settings.name = cs; t.interpolation = 'Closest'; nt.links.new(uvn.outputs[0], t.inputs[0])
    return t
col = [n for n in nt.nodes if n.type == 'TEX_IMAGE'][0]; nt.links.new(uvn.outputs[0], col.inputs[0])
nt.links.new(tex('tank_rod_v3_metalness.png').outputs['Color'], bsdf.inputs['Metallic'])
nt.links.new(tex('tank_rod_v3_roughness.png').outputs['Color'], bsdf.inputs['Roughness'])
em = tex('tank_rod_v3_emissive_mask.png')
mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
mix.inputs['Factor'].default_value = 1.0
nt.links.new(em.outputs['Color'], mix.inputs['A']); mix.inputs['B'].default_value = (0.165, 0.04, 0.376, 1)
nt.links.new(mix.outputs['Result'], bsdf.inputs['Emission Color']); bsdf.inputs['Emission Strength'].default_value = 1.6

sc.render.engine = 'BLENDER_EEVEE'
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.view_settings.view_transform = 'AgX'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.012, 0.009, 0.016, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.6


def sun(name, rgb, e, d):
    l = bpy.data.lights.new(name, 'SUN'); l.color = rgb; l.energy = e
    o = bpy.data.objects.new(name, l); sc.collection.objects.link(o)
    o.rotation_euler = Vector(d).to_track_quat('-Z', 'Y').to_euler()
sun('key', (1, 0.94, 0.91), 3.2, (0.4, 0.6, -0.8))
sun('rim1', (0.54, 0.17, 1.0), 4.0, (-0.6, -0.8, 0.1))
sun('rim2', (1.0, 0.1, 0.18), 2.0, (0.8, -0.5, 0.1))

# two copies: full rod (3/4) and a head close-up
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50


def shot(loc, tgt, path):
    cam.location = loc; cam.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
ob.rotation_euler = (0, 0, 0)
shot((0.3, -7.6, 1.8), (0.0, 0, 0), PNG.replace('.png', '_full.png'))
shot((1.4, -2.6, 1.1), (1.25, 0, 0), PNG.replace('.png', '_head.png'))
shot((-1.0, -2.2, 0.9), (-1.8, 0, 0), PNG.replace('.png', '_grip.png'))

"""Artist preview of a built monster FBX with its full map set (EEVEE, Color + Normal + Roughness + Metalness +
Emissive mask): front 3/4, side, back. Previews only: acceptance is QUINN in the real arena room.
blender -b --factory-startup -P render_monster.py -- <fbx> <maps_dir> <tag> <out.png>"""
import os
import sys

import bpy
from mathutils import Vector

fbx, maps, tag, out = sys.argv[sys.argv.index('--') + 1:][:4]
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.fbx(filepath=fbx)
mesh = max((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: len(o.data.polygons))
m = bpy.data.materials.new('pv'); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']


def tex(name, cs):
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(maps, '%s_%s.png' % (tag, name)))
    t.image.colorspace_settings.name = cs; return t


c = tex('color', 'sRGB'); nt.links.new(c.outputs[0], bs.inputs['Base Color'])
r = tex('roughness', 'Non-Color'); nt.links.new(r.outputs[0], bs.inputs['Roughness'])
me_ = tex('metalness', 'Non-Color'); nt.links.new(me_.outputs[0], bs.inputs['Metallic'])
n = tex('normal', 'Non-Color'); nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0], nm.inputs['Color'])
nt.links.new(nm.outputs[0], bs.inputs['Normal'])
e = tex('emissive_mask', 'Non-Color'); mul = nt.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'
mul.inputs['Factor'].default_value = 1; nt.links.new(c.outputs[0], mul.inputs['A']); nt.links.new(e.outputs[0], mul.inputs['B'])
nt.links.new(mul.outputs['Result'], bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value = 3.0
mesh.data.materials.clear(); mesh.data.materials.append(m)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_EEVEE'
sc.render.resolution_x, sc.render.resolution_y = 640, 720; sc.view_settings.view_transform = 'AgX'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.34, 0.38, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.9
for rot, en in (((50, 0, 30), 3.5), ((60, 0, -140), 1.5)):
    ld = bpy.data.lights.new('l', 'SUN'); ld.energy = en; lo = bpy.data.objects.new('l', ld); sc.collection.objects.link(lo)
    import math
    lo.rotation_euler = tuple(math.radians(a) for a in rot)
vs = [mesh.matrix_world @ v.co for v in mesh.data.vertices]
lo_ = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
ctr = (lo_ + hi) / 2; size = max(hi - lo_)
cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cd.ortho_scale = size * 1.15; cam = bpy.data.objects.new('c', cd)
sc.collection.objects.link(cam); sc.camera = cam
paths = []
for i, d in enumerate((Vector((-0.6, -1, 0.15)), Vector((-1, 0, 0.05)), Vector((0.6, 1, 0.2)))):
    cam.location = ctr + d.normalized() * 30
    cam.rotation_euler = (ctr - cam.location).to_track_quat('-Z', 'Y').to_euler()
    p = out.replace('.png', '_%d.png' % i); sc.render.filepath = p; bpy.ops.render.render(write_still=True); paths.append(p)
print('RENDERED', paths)

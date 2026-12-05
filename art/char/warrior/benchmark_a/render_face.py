"""Face close-up of the Benchmark A static with a given colour map (ARI 5.12, eye check; preview only).
blender -b --factory-startup -P render_face.py -- <static.fbx> <color.png> <out.png>"""
import math
import sys

import bpy
from mathutils import Vector

fbx, col, out = sys.argv[sys.argv.index('--') + 1:][:3]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.import_scene.fbx(filepath=fbx)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
img = bpy.data.images.load(col)
for m in ob.data.materials:
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE':
            n.image = img
sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
sc.render.resolution_x = 900; sc.render.resolution_y = 450; sc.view_settings.view_transform = 'Standard'
camd = bpy.data.cameras.new('c'); camd.lens = 85; cam = bpy.data.objects.new('c', camd); sc.collection.objects.link(cam); sc.camera = cam
H = max((ob.matrix_world @ v.co).z for v in ob.data.vertices)
tgt = Vector((0, 0, H * 0.92))
shots = []
for i, (ang, nm) in enumerate(((0, 'front'), (35, 'three_quarter'))):
    a = math.radians(ang); cam.location = tgt + Vector((math.sin(a) * 1.4, -math.cos(a) * 1.4, 0.05))
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = out.replace('.png', '_%s.png' % nm); bpy.ops.render.render(write_still=True)
print('DONE')

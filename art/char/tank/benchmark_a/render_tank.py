"""Artist preview renders of a Tank rig FBX (front, back, 3/4 and a face close-up). Previews only: acceptance is in game.
blender -b --factory-startup -P render_tank.py -- <rig.fbx> <out_prefix>"""
import math
import sys

import bpy
from mathutils import Vector

fbx, pre = sys.argv[-2:]
bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.fbx(filepath=fbx, axis_forward='Z', axis_up='Y')
body = max((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: len(o.data.polygons))
vs = [body.matrix_world @ v.co for v in body.data.vertices]
lo = Vector([min(v[i] for v in vs) for i in range(3)]); hi = Vector([max(v[i] for v in vs) for i in range(3)])
c = (lo + hi) / 2; H = hi.z - lo.z
sc = bpy.context.scene; sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_WORKBENCH'
sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
sc.display.shading.show_backface_culling = True; sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x, sc.render.resolution_y = 700, 900
cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
# the rig faces -Y or +Y: try both, the face shot uses the side with the face (higher skin share is hard to know): front = -Y
shots = [('front', Vector((0, -1, 0)), H * 1.08, c), ('back', Vector((0, 1, 0)), H * 1.08, c),
         ('three_q', Vector((0.7, -0.7, 0.05)), H * 1.08, c),
         ('face', Vector((0, -1, 0)), H * 0.22, Vector((c.x, c.y, hi.z - H * 0.09)))]
for tag, d, scale, tgt in shots:
    cd.ortho_scale = scale
    cam.location = tgt + d.normalized() * 20
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Z').to_euler()
    sc.render.filepath = '%s_%s.png' % (pre, tag); bpy.ops.render.render(write_still=True)
print('rendered', pre)

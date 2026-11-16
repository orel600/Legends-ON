# Proof sheet renders for one creature object in the current scene: front / side / 3-4 / back, 420 px, EEVEE.
import math
import os
import bpy
from mathutils import Vector


def render(ob, outdir, prefix):
    sc = bpy.context.scene
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.85, 0.85, 0.88, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
    sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sc.collection.objects.link(sun)
    sun.data.energy = 3.0; sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    r = sc.render; r.engine = 'BLENDER_EEVEE'; sc.view_settings.view_transform = 'Standard'
    r.resolution_x = r.resolution_y = 420; sc.eevee.taa_render_samples = 16
    r.image_settings.media_type = 'IMAGE'; r.image_settings.file_format = 'PNG'
    bb = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    lo = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb)))
    hi = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
    c = (lo + hi) / 2; dist = max(hi - lo) * 2.4
    os.makedirs(outdir, exist_ok=True)
    for n, v in (('front', Vector((0, -1, 0.12))), ('side', Vector((1, 0, 0.12))), ('q34', Vector((0.75, -0.75, 0.45))),
                 ('back', Vector((0, 1, 0.15)))):
        cam.location = c + v.normalized() * dist
        cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = 50
        r.filepath = os.path.join(outdir, f'{prefix}_{n}.png'); bpy.ops.render.render(write_still=True)

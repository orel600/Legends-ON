# Add baked ambient occlusion to a Tripo creature colour map, on the ORIGINAL UV and geometry (no re-unwrap, no
# remesh, no colour shift beyond the darkening in crevices). Why (measured on W10 Brute): resolution is NOT the limit
# (about 380 texels/unit at 1024, the monster is ~250 px tall on screen); the Tripo map simply has no fine detail
# (flat colour per facet: mean edge strength 0.007, 8 colours = 49% of all texels). Roblox has no mesh AO at
# runtime, so the depth must be in the map. Real geometry-derived detail, not sharpening.
#   blender -b --factory-startup -P art/creatures/bake_ao_detail.py -- <model.glb> <out_dir> <name> [--strength 0.65] [--size 1024]
import json, os, sys
import bpy

argv = sys.argv[sys.argv.index('--') + 1:]
src, out_dir, name = argv[0], argv[1], argv[2]
SIZE = int(argv[argv.index('--size') + 1]) if '--size' in argv else 1024
STRENGTH = float(argv[argv.index('--strength') + 1]) if '--strength' in argv else 0.65
os.makedirs(out_dir, exist_ok=True)
for o in list(bpy.data.objects):
    if o.name in ('Cube', 'Light', 'Camera'):
        bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 12][0]
ob.data.transform(ob.matrix_world)
ob.matrix_world.identity()
me = ob.data
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = 96
sc.cycles.use_denoising = False
sc.render.bake.margin = 5
sc.render.bake.margin_type = 'EXTEND'
sc.render.bake.use_selected_to_active = False
ob.select_set(True)
bpy.context.view_layer.objects.active = ob
mat = me.materials[0]
nt = mat.node_tree
src_img = next(n.image for n in nt.nodes if n.type == 'TEX_IMAGE')
ao = bpy.data.images.new(name + '_ao', SIZE, SIZE, alpha=False)
ao.colorspace_settings.name = 'Non-Color'
tn = nt.nodes.new('ShaderNodeTexImage')
tn.image = ao
nt.nodes.active = tn
bpy.ops.object.bake(type='AO')
ao_path = os.path.join(out_dir, name + '_ao.png')
ao.filepath_raw = ao_path
ao.file_format = 'PNG'
ao.save()

import numpy as np
from PIL import Image
# colour bytes straight from the source map (saved as-is, so no colour-space conversion anywhere)
tmp = os.path.join(out_dir, name + '_src.png')
src_img.filepath_raw = tmp
src_img.file_format = 'PNG'
src_img.save()
col = Image.open(tmp).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)  # square -> uniform downscale, no stretch
aoim = Image.open(ao_path).convert('L')
c = np.array(col).astype(np.float32)
a = np.array(aoim).astype(np.float32)[:, :, None] / 255.0
out = c * (1.0 - STRENGTH + STRENGTH * a)
col.save(os.path.join(out_dir, name + '_color_base.png'))
Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), 'RGB').save(os.path.join(out_dir, name + '_color_ao.png'))
os.remove(tmp)
aop = a
px = c / 255.0
out = out / 255.0
rep = {'name': name, 'size': SIZE, 'ao_strength': STRENGTH, 'ao_mean': float(aop.mean()),
       'edge_strength_base': float(np.abs(np.diff(px.mean(2), axis=1)).mean()),
       'edge_strength_ao': float(np.abs(np.diff(out.mean(2), axis=1)).mean())}
json.dump(rep, open(os.path.join(out_dir, 'report.json'), 'w'), indent=1)
print('##REPORT', json.dumps(rep))

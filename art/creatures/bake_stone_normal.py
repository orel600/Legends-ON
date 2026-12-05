# Bake a rock-grain + hairline-crack NORMAL map for a Tripo creature, on its ORIGINAL UV (no re-unwrap, geometry and
# colour map untouched). Why: measured on W10, the Tripo colour map has no fine detail and AO alone only adds soft
# depth (in-game tested); a normal map is what makes surfaces catch light crisply in Roblox (SurfaceAppearance.NormalMap).
# The noise is sampled in OBJECT space, so grain size is the same on every island (no UV stretching).
#   blender -b --factory-startup -P art/creatures/bake_stone_normal.py -- <model.glb> <out_dir> <name> [--grain 70] [--crack 18] [--str 0.35]
import json, os, sys
import bpy

argv = sys.argv[sys.argv.index('--') + 1:]
src, out_dir, name = argv[0], argv[1], argv[2]
def opt(k, d):
    return float(argv[argv.index(k) + 1]) if k in argv else d
GRAIN, CRACK, STR, SIZE = opt('--grain', 70.0), opt('--crack', 18.0), opt('--str', 0.35), int(opt('--size', 1024))
os.makedirs(out_dir, exist_ok=True)
for o in list(bpy.data.objects):
    if o.name in ('Cube', 'Light', 'Camera'):
        bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 12][0]
ob.data.transform(ob.matrix_world)
ob.matrix_world.identity()
me = ob.data
mat = bpy.data.materials.new('N')
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
tc = nt.nodes.new('ShaderNodeTexCoord')
g = nt.nodes.new('ShaderNodeTexNoise'); g.inputs['Scale'].default_value = GRAIN; g.inputs['Detail'].default_value = 6; g.inputs['Roughness'].default_value = 0.6
v = nt.nodes.new('ShaderNodeTexVoronoi'); v.feature = 'DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value = CRACK
cr = nt.nodes.new('ShaderNodeMapRange'); cr.inputs[1].default_value = 0.0; cr.inputs[2].default_value = 0.03; cr.inputs[3].default_value = 0.0; cr.inputs[4].default_value = 1.0; cr.clamp = True
mix = nt.nodes.new('ShaderNodeMath'); mix.operation = 'MULTIPLY_ADD'  # grain * crackmask... see below
m2 = nt.nodes.new('ShaderNodeMath'); m2.operation = 'MULTIPLY'
nt.links.new(tc.outputs['Object'], g.inputs['Vector']); nt.links.new(tc.outputs['Object'], v.inputs['Vector'])
nt.links.new(v.outputs['Distance'], cr.inputs[0])
nt.links.new(g.outputs['Fac'], m2.inputs[0]); nt.links.new(cr.outputs[0], m2.inputs[1])  # height = grain * (0 in cracks, 1 on stone)
bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = STR; bump.inputs['Distance'].default_value = 0.02
nt.links.new(m2.outputs[0], bump.inputs['Height'])
bsdf = nt.nodes.new('ShaderNodeBsdfDiffuse'); nt.links.new(bump.outputs[0], bsdf.inputs['Normal'])
out = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(bsdf.outputs[0], out.inputs[0])
me.materials.clear(); me.materials.append(mat)
img = bpy.data.images.new(name + '_normal', SIZE, SIZE, alpha=False)
img.colorspace_settings.name = 'Non-Color'
tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = img; nt.nodes.active = tn
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 8; sc.cycles.use_denoising = False
sc.render.bake.margin = 5; sc.render.bake.margin_type = 'EXTEND'; sc.render.bake.use_selected_to_active = False
sc.render.bake.normal_space = 'TANGENT'
ob.select_set(True); bpy.context.view_layer.objects.active = ob
bpy.ops.object.bake(type='NORMAL')
p = os.path.join(out_dir, name + '_stone_normal.png')
img.filepath_raw = p; img.file_format = 'PNG'; img.save()
json.dump({'name': name, 'grain': GRAIN, 'crack': CRACK, 'strength': STR, 'size': SIZE}, open(os.path.join(out_dir, 'normal_report.json'), 'w'))
print('##REPORT', p)

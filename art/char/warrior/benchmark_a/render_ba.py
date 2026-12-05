import bpy, sys, os, math
from mathutils import Vector
blend, outdir = [a for a in sys.argv if a.endswith(".blend")][0], [a for a in sys.argv if a.startswith("/tmp/bench/out")][-1]
bpy.ops.wm.open_mainfile(filepath=blend)
A = bpy.data.objects['WarriorBody']
for o in list(bpy.data.objects):
    if o.name != A.name: bpy.data.objects.remove(o)
B = A.copy(); B.data = A.data.copy(); bpy.context.scene.collection.objects.link(B)
def mat(name, uvname, col, rough=None, metal=None, emis=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    uvn = nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map = uvname
    def tex(path, non_color=False):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path)
        if non_color: t.image.colorspace_settings.name = 'Non-Color'
        nt.links.new(uvn.outputs[0], t.inputs[0]); return t
    nt.links.new(tex(col).outputs[0], bs.inputs['Base Color'])
    if rough: nt.links.new(tex(rough, True).outputs[0], bs.inputs['Roughness'])
    else: bs.inputs['Roughness'].default_value = 0.5
    if metal: nt.links.new(tex(metal, True).outputs[0], bs.inputs['Metallic'])
    if emis:
        ct = tex(col); mt = tex(emis, True); mul = nt.nodes.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.inputs[1].default_value = 6.0
        nt.links.new(ct.outputs[0], bs.inputs['Emission Color']); nt.links.new(mt.outputs[0], mul.inputs[0]); nt.links.new(mul.outputs[0], bs.inputs['Emission Strength'])
    return m
A.data.materials.clear(); A.data.materials.append(mat('before', A.data.uv_layers[0].name, os.path.join(outdir, 'warrior_color_old.png')))
B.data.materials.clear(); B.data.materials.append(mat('after', 'UVClean', os.path.join(outdir, 'warrior_color_v2.png'), os.path.join(outdir, 'warrior_roughness.png'), os.path.join(outdir, 'warrior_metalness.png'), os.path.join(outdir, 'warrior_emissive_mask.png')))
bb = [A.matrix_world @ Vector(c) for c in A.bound_box]; H = max(c.z for c in bb) - min(c.z for c in bb); W = max(c.x for c in bb) - min(c.x for c in bb)
B.location.x += W * 1.25
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = False
w = bpy.data.worlds.new('w'); w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (0.10, 0.11, 0.14, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.6; sc.world = w
def light(kind, loc, rot, en, col=(1, 1, 1), size=1):
    d = bpy.data.lights.new(kind + str(len(bpy.data.lights)), kind); d.energy = en; d.color = col
    if kind == 'AREA': d.size = size
    o = bpy.data.objects.new(d.name, d); o.location = loc; o.rotation_euler = [math.radians(x) for x in rot]; sc.collection.objects.link(o)
light('SUN', (0, 0, 5), (50, 0, -30), 3.0)
light('SUN', (0, 0, 5), (60, 0, 160), 2.5, (0.3, 0.9, 1.0))  # cyan rim from behind (the hero rim light)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cx = W * 0.625; front = min(c.y for c in bb)
def shot(name, target_z, dist, lens, res):
    global cx
    cam.data.lens = lens; cam.location = (cx, front - dist, target_z); cam.rotation_euler = (math.radians(90), 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = res; sc.render.filepath = os.path.join(outdir, name); bpy.ops.render.render(write_still=True)
zmin = min(c.z for c in bb)
print('facing check: front y', front, 'H', H)
import sys as _s
hv = [A.matrix_world @ v.co for v in A.data.vertices]; hv = [p for p in hv if p.z > zmin + 0.87 * H]
hx = sum(p.x for p in hv) / len(hv); hz = sum(p.z for p in hv) / len(hv)
if 'face' in _s.argv:
    for nm, x in (('face_before.png', hx), ('face_after.png', hx + W * 1.25)):
        cx = x; shot(nm, hz, H * 0.55, 85, (700, 800))
else:
    shot('ba_full.png', zmin + H * 0.5, H * 2.6, 50, (1400, 1000))

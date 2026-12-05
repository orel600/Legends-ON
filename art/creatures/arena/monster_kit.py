"""Arena monster kit (ARI 12-05; DANA docs/concept/arena-monsters-brief.md, the pro bar MAX/Orel set).
A body is a Skin-modifier graph over an existing creature skeleton (one vertex per joint, a radius per joint), so the
mesh is organic, closed and already laid along the bones; add-ons (horns, spikes, plates, shields) are extra pieces.
  low  = skin + 1 subdivision, decimated to the slot's budget (the game mesh, skinned to the skeleton)
  high = skin + 3 subdivisions + displacement (hide folds, crack relief) + the add-ons, for the bakes
Bakes high -> low on one 1024 UV atlas: tangent normal, curvature, a painted colour (procedural hide / mid / bone /
glow) and the glow mask; maps = Color (x curvature edge light), Normal, Roughness, Metalness, Emissive mask.
Frames: built in Blender with Roblox (x, y, z) = Blender (-x, z, y) (export_armor.py's to_roblox), front = Blender -Y.
The skeleton comes from a Studio dump (art/creatures/<rig>/rig_dump.json: bone CFrames), rebuilt bone for bone so the
existing clips drive the new mesh."""
import json
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

RES = 1024


def hexrgb(h):
    return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def r2b(p):                       # Roblox position -> Blender
    return Vector((-p[0], p[2], p[1]))


def r2b_rot(R):                   # Roblox rotation (3x3 rows) -> Blender: B = C R C^-1, C = [(-1,0,0),(0,0,1),(0,1,0)]
    C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
    return C @ Matrix(R) @ C.inverted()


def load_skeleton(dump_path, name='Armature', ground=None):
    """an armature matching the dumped bones (world rest CFrames). Returns (arm, joints {bone: Blender pos}, offset)"""
    d = json.load(open(dump_path))
    bones = [it for it in d['items'] if it['c'] == 'Bone']
    ys = [it['w'][1] for it in bones]
    g = ground if ground is not None else min(ys) - 0.08
    root = [it for it in d['items'] if it['c'] == 'MeshPart'][0]
    off = Vector((root['cf'][0], g, root['cf'][2]))
    am = bpy.data.armatures.new(name); arm = bpy.data.objects.new(name, am); bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode='EDIT')
    J = {}; kids = {}
    for it in bones:
        kids.setdefault(it['p'], []).append(it['n'])
    for it in bones:
        w = it['w']; p = r2b([w[0] - off.x, w[1] - off.y, w[2] - off.z]); J[it['n']] = p
    for it in bones:
        eb = am.edit_bones.new(it['n']); w = it['w']
        R = r2b_rot([w[3:6], w[6:9], w[9:12]])
        eb.head = J[it['n']]
        ln = 0.12
        if it['n'] in kids:
            ln = max(0.05, min((J[c] - J[it['n']]).length for c in kids[it['n']]))
        y = R.col[1]; z = R.col[2]
        eb.tail = eb.head + y.normalized() * ln
        eb.align_roll(z)
    for it in bones:
        if it['p'] in am.edit_bones:
            am.edit_bones[it['n']].parent = am.edit_bones[it['p']]
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm, J, off


def skin_body(name, J, edges, radii, root):
    """a Skin-modifier body: vertices at the joints (plus extra named points), edges between them, radius per vertex"""
    names = list(J)
    me = bpy.data.meshes.new(name); me.from_pydata([J[n] for n in names], [(names.index(a), names.index(b)) for a, b in edges], [])
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    sk = ob.modifiers.new('skin', 'SKIN'); sk.use_smooth_shade = True; sk.branch_smoothing = 0.6
    for i, n in enumerate(names):
        rx, ry = radii.get(n, (0.1, 0.1)) if isinstance(radii.get(n, 0.1), tuple) else (radii.get(n, 0.1),) * 2
        me.skin_vertices[0].data[i].radius = (rx, ry)
        me.skin_vertices[0].data[i].use_root = (n == root)
    return ob


def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def subdivide(ob, levels):
    m = ob.modifiers.new('sub', 'SUBSURF'); m.levels = m.render_levels = levels; apply_mods(ob)


def cone_piece(name, base, tip, r0, r1=0.0, sides=8, bend=None, segs=5):
    """a (curved) horn / spike: rings from base to tip, optional bend vector added along the length (squared)"""
    base, tip = Vector(base), Vector(tip); bm = bmesh.new(); rings = []
    d = tip - base; L = d.length; z = d.normalized()
    x = z.cross(Vector((0, 0, 1)) if abs(z.z) < 0.9 else Vector((1, 0, 0))).normalized(); y = z.cross(x)
    for k in range(segs + 1):
        t = k / segs; c = base + d * t + ((Vector(bend) * t * t) if bend else Vector()); r = r0 + (r1 - r0) * t
        rings.append([bm.verts.new(c + (x * math.cos(2 * math.pi * j / sides) + y * math.sin(2 * math.pi * j / sides)) * max(r, 0.002))
                      for j in range(sides)])
    for k in range(segs):
        for j in range(sides):
            bm.faces.new((rings[k][j], rings[k][(j + 1) % sides], rings[k + 1][(j + 1) % sides], rings[k + 1][j]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    return ob


def tag(ob, part):
    """per-face 'part' attribute: 0 hide, 1 bone, 2 plate, 3 cloth (the paint reads it)"""
    a = ob.data.attributes.get('part') or ob.data.attributes.new('part', 'INT', 'FACE')
    for p in ob.data.polygons:
        a.data[p.index].value = part


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = name; objs[0].data.name = name
    return objs[0]


def decimate_to(ob, tris):
    now = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if now > tris:
        m = ob.modifiers.new('dec', 'DECIMATE'); m.ratio = tris / now; apply_mods(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode='OBJECT')
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def atlas(ob):
    bpy.context.view_layer.objects.active = ob; bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True)
    while ob.data.uv_layers:
        ob.data.uv_layers.remove(ob.data.uv_layers[0])
    ob.data.uv_layers.new(name='UVMap')
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.2, island_margin=0.003, correct_aspect=True)
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='ANY', scale=True, margin_method='FRACTION', margin=0.003,
                            shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')


def paint_material(pal, crack_zone, crack_scale=7.0):
    """the procedural paint on the high mesh: hide -> mid by belly/limb gradient, bone parts, glow cracks (voronoi
    edges inside crack_zone(x,y,z) expressed as a gradient node set: here a sphere centre + radius)"""
    m = bpy.data.materials.new('paint'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission'); nt.links.new(em.outputs[0], out.inputs[0])
    tc = nt.nodes.new('ShaderNodeTexCoord'); attr = nt.nodes.new('ShaderNodeAttribute'); attr.attribute_name = 'part'
    attr.attribute_type = 'GEOMETRY'
    vor = nt.nodes.new('ShaderNodeTexVoronoi'); vor.feature = 'DISTANCE_TO_EDGE'; vor.inputs['Scale'].default_value = crack_scale
    nt.links.new(tc.outputs['Object'], vor.inputs['Vector'])
    crk = nt.nodes.new('ShaderNodeMapRange'); crk.inputs[1].default_value = 0.0; crk.inputs[2].default_value = 0.035
    crk.inputs[3].default_value = 1.0; crk.inputs[4].default_value = 0.0; nt.links.new(vor.outputs['Distance'], crk.inputs[0])
    # zone: 1 inside the sphere (centre, radius), fading out
    sep = nt.nodes.new('ShaderNodeVectorMath'); sep.operation = 'DISTANCE'; nt.links.new(tc.outputs['Object'], sep.inputs[0])
    sep.inputs[1].default_value = crack_zone[0]
    zone = nt.nodes.new('ShaderNodeMapRange'); zone.inputs[1].default_value = crack_zone[1] * 0.6
    zone.inputs[2].default_value = crack_zone[1]; zone.inputs[3].default_value = 1.0; zone.inputs[4].default_value = 0.0
    nt.links.new(sep.outputs['Value'], zone.inputs[0])
    gl = nt.nodes.new('ShaderNodeMath'); gl.operation = 'MULTIPLY'; nt.links.new(crk.outputs[0], gl.inputs[0]); nt.links.new(zone.outputs[0], gl.inputs[1])
    isbody = nt.nodes.new('ShaderNodeMath'); isbody.operation = 'LESS_THAN'; isbody.inputs[1].default_value = 0.5
    nt.links.new(attr.outputs['Fac'], isbody.inputs[0])
    glow = nt.nodes.new('ShaderNodeMath'); glow.operation = 'MULTIPLY'; nt.links.new(gl.outputs[0], glow.inputs[0]); nt.links.new(isbody.outputs[0], glow.inputs[1])
    # hide -> mid: a big noise for mottling + lighter towards the belly (object -Y and lower z)
    noise = nt.nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value = 3.0; nt.links.new(tc.outputs['Object'], noise.inputs['Vector'])
    mix1 = nt.nodes.new('ShaderNodeMix'); mix1.data_type = 'RGBA'; mix1.inputs['A'].default_value = hexrgb(pal['hide']) + [1]
    mix1.inputs['B'].default_value = hexrgb(pal['mid']) + [1]
    nr = nt.nodes.new('ShaderNodeMapRange'); nr.inputs[1].default_value = 0.42; nr.inputs[2].default_value = 0.62
    nt.links.new(noise.outputs['Fac'], nr.inputs[0]); nt.links.new(nr.outputs[0], mix1.inputs['Factor'])
    # part colours
    def col(h):
        c = nt.nodes.new('ShaderNodeRGB'); c.outputs[0].default_value = hexrgb(h) + [1]; return c.outputs[0]
    isbone = nt.nodes.new('ShaderNodeMath'); isbone.operation = 'COMPARE'; isbone.inputs[1].default_value = 1; isbone.inputs[2].default_value = 0.1
    nt.links.new(attr.outputs['Fac'], isbone.inputs[0])
    isplate = nt.nodes.new('ShaderNodeMath'); isplate.operation = 'COMPARE'; isplate.inputs[1].default_value = 2; isplate.inputs[2].default_value = 0.1
    nt.links.new(attr.outputs['Fac'], isplate.inputs[0])
    iscloth = nt.nodes.new('ShaderNodeMath'); iscloth.operation = 'COMPARE'; iscloth.inputs[1].default_value = 3; iscloth.inputs[2].default_value = 0.1
    nt.links.new(attr.outputs['Fac'], iscloth.inputs[0])
    m2 = nt.nodes.new('ShaderNodeMix'); m2.data_type = 'RGBA'; nt.links.new(mix1.outputs['Result'], m2.inputs['A'])
    nt.links.new(col(pal['bone']), m2.inputs['B']); nt.links.new(isbone.outputs[0], m2.inputs['Factor'])
    m3 = nt.nodes.new('ShaderNodeMix'); m3.data_type = 'RGBA'; nt.links.new(m2.outputs['Result'], m3.inputs['A'])
    nt.links.new(col(pal.get('plate', pal['mid'])), m3.inputs['B']); nt.links.new(isplate.outputs[0], m3.inputs['Factor'])
    m4 = nt.nodes.new('ShaderNodeMix'); m4.data_type = 'RGBA'; nt.links.new(m3.outputs['Result'], m4.inputs['A'])
    nt.links.new(col(pal.get('cloth', pal['mid'])), m4.inputs['B']); nt.links.new(iscloth.outputs[0], m4.inputs['Factor'])
    m5 = nt.nodes.new('ShaderNodeMix'); m5.data_type = 'RGBA'; nt.links.new(m4.outputs['Result'], m5.inputs['A'])
    nt.links.new(col(pal['glow']), m5.inputs['B']); nt.links.new(glow.outputs[0], m5.inputs['Factor'])
    m.node_tree['glow_socket'] = 0
    return m, em, m5, glow, attr


def bake_maps(low, high, pal, out, tag_name, crack_zone, metal=None, rough=None):
    """normal, curvature, colour and glow mask, high -> low; writes the 4 game maps + debug"""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
    bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = 0.06; bk.max_ray_distance = 0.15
    bk.margin = 6; bk.use_clear = True
    def img(n, fill):
        i = bpy.data.images.new(n, RES, RES, alpha=False, float_buffer=True); i.colorspace_settings.name = 'Non-Color'
        i.pixels = list(fill) * (RES * RES); return i
    T = {k: img('t_' + k, f) for k, f in (('normal', (0.5, 0.5, 1, 1)), ('curv', (0.5, 0.5, 0.5, 1)), ('col', (0, 0, 0, 1)),
                                          ('glow', (0, 0, 0, 1)), ('part', (0, 0, 0, 1)))}
    pm, em, colsock, glowsock, attr = paint_material(pal, crack_zone)
    nt = pm.node_tree
    g = nt.nodes.new('ShaderNodeNewGeometry'); cr = nt.nodes.new('ShaderNodeValToRGB')
    cr.color_ramp.elements[0].position = 0.42; cr.color_ramp.elements[1].position = 0.58
    nt.links.new(g.outputs['Pointiness'], cr.inputs[0])
    pdiv = nt.nodes.new('ShaderNodeMath'); pdiv.operation = 'DIVIDE'; pdiv.inputs[1].default_value = 3.0
    nt.links.new(attr.outputs['Fac'], pdiv.inputs[0])
    high.data.materials.clear(); high.data.materials.append(pm)
    lm = bpy.data.materials.new('lo'); lm.use_nodes = True; lt = lm.node_tree
    tx = lt.nodes.new('ShaderNodeTexImage'); lt.nodes.active = tx
    low.data.materials.clear(); low.data.materials.append(lm)
    bpy.ops.object.select_all(action='DESELECT'); high.select_set(True); low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for k, src in (('normal', None), ('curv', cr.outputs[0]), ('col', colsock.outputs['Result']), ('glow', glowsock.outputs[0]),
                   ('part', pdiv.outputs[0])):
        tx.image = T[k]
        if k == 'normal':
            sc.cycles.samples = 1; bk.normal_space = 'TANGENT'
            bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(bs.outputs[0], nt.nodes['Material Output'].inputs[0])
            bpy.ops.object.bake(type='NORMAL')
            nt.links.new(em.outputs[0], nt.nodes['Material Output'].inputs[0])
        else:
            sc.cycles.samples = 4 if k == 'curv' else 1
            nt.links.new(src, em.inputs[0]); bpy.ops.object.bake(type='EMIT')
        print('baked', tag_name, k)
    A = {k: np.array(T[k].pixels[:], np.float32).reshape(RES, RES, 4)[:, :, :3] for k in T}
    used = A['col'].sum(-1) > 0.005
    cv = np.clip((A['curv'][:, :, 0] - 0.5) * 2, -1, 1)
    glow = A['glow'][:, :, 0] > 0.5
    col = A['col'].copy()
    edge = np.clip(cv, 0, 1)[:, :, None]; crev = np.clip(-cv, 0, 1)[:, :, None]
    col = col * (1 - 0.45 * crev) + edge * 0.35 * (np.array([0.62, 0.58, 0.52], np.float32) - col * 0.5)
    col[glow] = A['col'][glow]
    part = np.round(A['part'][:, :, 0] * 3).astype(int)
    met = np.zeros((RES, RES), np.float32); rou = np.full((RES, RES), 0.72, np.float32)
    for pid, (mv, rv) in (metal or {}).items():
        met[part == pid] = mv; rou[part == pid] = rv
    rou -= 0.15 * np.clip(cv, 0, 1); rou[glow] = 0.5; met[glow] = 0
    def save(name, a):
        a = np.clip(a, 0, 1)
        if a.ndim == 2:
            a = np.repeat(a[:, :, None], 3, -1)
        im = bpy.data.images.new(name, RES, RES, alpha=False); im.colorspace_settings.name = 'Non-Color'
        im.pixels = np.concatenate([a, np.ones((RES, RES, 1), np.float32)], -1).ravel().tolist()
        im.filepath_raw = os.path.join(out, name + '.png'); im.file_format = 'PNG'; im.save()
    # the painted colours are display values: gamma-encode the linear emission bake back to sRGB bytes
    srgb = np.where(col <= 0.0031308, 12.92 * col, 1.055 * np.power(np.clip(col, 0, 1), 1 / 2.4) - 0.055)
    save(tag_name + '_color', srgb); save(tag_name + '_normal', A['normal'])
    save(tag_name + '_metalness', met); save(tag_name + '_roughness', rou)
    save(tag_name + '_emissive_mask', glow & used)
    print('MAPS', tag_name, 'glow %.2f %%' % (100 * (glow & used).sum() / max(1, used.sum())))
    return lm


def skin_to(low, arm):
    bpy.ops.object.select_all(action='DESELECT'); low.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    empty = [v.index for v in low.data.vertices if not v.groups]
    print('SKIN', low.name, 'unweighted verts', len(empty))


def export_rig(arm, low, path, color_png):
    img = bpy.data.images.load(color_png); img.pack()
    m = bpy.data.materials.new('M_' + low.name); m.use_nodes = True
    t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img
    m.node_tree.links.new(t.outputs['Color'], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    low.data.materials.clear(); low.data.materials.append(m)
    bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); low.select_set(True)
    bpy.context.view_layer.objects.active = arm
    old = os.getcwd(); os.chdir(os.path.dirname(path))
    try:
        bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH', 'ARMATURE'}, global_scale=1.0,
                                 apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                                 bake_space_transform=False, mesh_smooth_type='FACE', use_mesh_modifiers=True,
                                 add_leaf_bones=False, primary_bone_axis='Y', secondary_bone_axis='X',
                                 armature_nodetype='NULL', bake_anim=False, path_mode='COPY', embed_textures=True)
    finally:
        os.chdir(old)

"""Tank armour set "ClaudeV2" (ARI 12-05; DANA docs/concept/tank-visual-v2.md section 6, QUINN's BEFORE take).
blender -b --factory-startup -P claude_v2.py -- <armor_claude dir (4k rebake)> <out dir>
A retint of the 4k Claude set on its own palette UVs (same pieces, pivots, mounts), to the Benchmark A pattern:
  * new palette, glow at cell 0 with dark cells next to it, every face snapped to one cell centre (no bleed);
  * shells true void black #141018 (BEFORE: grey-lavender plastic), the purple bands a darker mid purple #3A2266,
    the flat violet chest panel deep purple #221838 (BEFORE: a big flat mid-light panel);
  * thin glow lines #C06BFF only where the old cyan trims were, and only on the Chest, Forearms and Legs (Thigh / Knee /
    Shin); the Shoulder domes, sleeves, Back, Hip and Boots get gunmetal instead (DANA 6.2: shoulders plain);
  * shoulder domes and sleeves plain: their purple bands become shell / gunmetal (the BEFORE domes dominated, T1.2);
  * one small cyan #4DE8FF core rune on the chest; 3 small solid red #B0122A runes (chest + each forearm), outside the
    glow, with at least one shell face between them and any glow face;
  * Forearms x1.15 in width and depth, length kept (the anchor, 6.6).
Writes Set_ClaudeV2_<Region>.fbx (export_armor.py's REV D3 settings), Set_ClaudeV2_palette.png,
Set_ClaudeV2_emissive_mask.png, Set_ClaudeV2_mounts.json and backface-culled check renders."""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

src, out = sys.argv[-2:]
os.makedirs(out, exist_ok=True)
OLD_N = 5            # old palette: 0 dark, 1 purple, 2 violet, 3 cyan trim, 4 grey
PAL = [('glow', '#C06BFF'), ('shell', '#141018'), ('steel', '#26232E'), ('mid', '#3A2266'), ('red', '#B0122A'),
       ('deep', '#221838'), ('cyan', '#4DE8FF')] + ([('gold', '#26232E')] if os.environ.get('GOLD_CELL') == '1' else [])
# GOLD_CELL=1 (prepared, NOT the uploaded layout): an 8th cell for thin gold lines; changes every piece's UVs -> a full
# mesh re-upload. Default (unset) = the uploaded 7-cell layout.
# 'gold' (cell 7): gunmetal in this palette, #B8862E only in Set_ClaudeV2_palette_gold.png (Legendary). DANA/MAX 12-05:
# no separate gold meshes; thin edge lines on the forearm rims and the chest-plate edge only (+ the helmet band)
C = {n: i for i, (n, _) in enumerate(PAL)}
N = len(PAL)
GLOW_CELLS = (C['glow'], C['cyan'])
SEAM_PIECES = ('Chest', 'Forearm', 'Thigh', 'Knee', 'Shin')
PLAIN_PIECES = ('Shoulder', 'ShoulderCap')
REGIONS = ['Back', 'Boot', 'Chest', 'Forearm', 'Hip', 'Knee', 'Shin', 'Shoulder', 'ShoulderCap', 'Thigh']


def piece_kind(name):
    base = name.replace('Set_Claude_', '').split('_')[0]
    return base


def remap(kind, old):
    if kind in PLAIN_PIECES:
        return {0: C['shell'], 1: C['shell'], 2: C['steel'], 3: C['steel'], 4: C['steel']}[old]
    glow = C['glow'] if kind in SEAM_PIECES else C['steel']
    return {0: C['shell'], 1: C['mid'], 2: C['deep'], 3: glow, 4: C['steel']}[old]


def cell_of(u, n):
    return min(n - 1, max(0, int(u * n)))


def uv_at(c):
    return ((c * 8 + 4) / (8 * N), 0.5)


def grow(bm, seed, cell, want, lay, forbid_near=GLOW_CELLS):
    """a small cluster of `cell`-coloured faces around seed, none touching a glow face (a shell gap stays)"""
    def ok(f):
        if f[lay] != C['shell']:
            return False
        return all(g[lay] not in forbid_near for e in f.edges for g in e.link_faces)
    if not ok(seed):
        return []
    got, front = [seed], [seed]
    while front and len(got) < want:
        f = front.pop(0)
        for e in f.edges:
            for g in e.link_faces:
                if g not in got and ok(g) and len(got) < want:
                    got.append(g); front.append(g)
    for f in got:
        f[lay] = cell
    return got


def best_face(bm, lay, score):
    cands = [f for f in bm.faces if f[lay] == C['shell']]
    return max(cands, key=score) if cands else None


bpy.ops.wm.read_homefile(use_empty=True)
report = {}; objs_by_region = {}; GOLD = {}
GOLD_H, GOLD_L = 0.10, 0.10          # gold line: strip height under / length over (studs)
for reg in REGIONS:
    path = os.path.join(src, 'Set_Claude_%s.fbx' % reg)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, axis_forward='Z', axis_up='Y')
    new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    objs_by_region[reg] = new
    for ob in new:
        kind = piece_kind(ob.name)
        me = ob.data; bm = bmesh.new(); bm.from_mesh(me)
        uvl = bm.loops.layers.uv.active; lay = bm.faces.layers.int.new('cell')
        for f in bm.faces:
            u = sum(l[uvl].uv.x for l in f.loops) / len(f.loops)
            f[lay] = remap(kind, cell_of(u, OLD_N))
        M = ob.matrix_world; R3 = M.to_3x3()
        # wearer-left is -X in Roblox = +X here (export_armor.py to_roblox = (-x, z, y)); BOB 12-05 caught the sign
        side = 1 if ob.name.endswith('_L') else -1
        runes = []
        if kind == 'Forearm':
            # one red rune on the outer face, mid-length
            zs = [(M @ v.co).z for v in bm.verts]; zmid = (max(zs) + min(zs)) / 2; zr = max(zs) - min(zs)
            f0 = best_face(bm, lay, lambda f: (R3 @ f.normal).normalized().x * side - abs((M @ f.calc_center_median()).z - zmid) / zr)
            if f0:
                runes.append(('red', len(grow(bm, f0, C['red'], 5, lay))))
        if kind == 'Chest':
            vs = [M @ v.co for v in bm.verts]
            ztop = max(v.z for v in vs); zbot = min(v.z for v in vs); H = ztop - zbot
            # front is Roblox -Z = Blender -Y after the axis conversion (forward Z, up Y): checked on the renders
            def front(f):
                return -(R3 @ f.normal).normalized().y
            f0 = best_face(bm, lay, lambda f: front(f) - 3 * abs((M @ f.calc_center_median()).x) - 2 * abs((M @ f.calc_center_median()).z - (zbot + 0.62 * H)) / H)
            if f0:
                runes.append(('cyan', len(grow(bm, f0, C['cyan'], 4, lay, forbid_near=(C['glow'], C['red'])))))
            f1 = best_face(bm, lay, lambda f: front(f) - 3 * abs((M @ f.calc_center_median()).x + 0.35) - 2 * abs((M @ f.calc_center_median()).z - (zbot + 0.45 * H)) / H)
            if f1:
                runes.append(('red', len(grow(bm, f1, C['red'], 4, lay))))
        if 'gold' in C and kind in ('Forearm', 'Chest'):
            # gold = thin edge lines only (MAX/DANA 12-05): long narrow gunmetal faces (strip height < GOLD_H, length >
            # GOLD_L) facing out (forearms: away from the body, chest: front). The rebake's jagged rim triangles are
            # never picked (v2 test: boundary faces made sawtooth teeth)
            def thin(f):
                L = max(e.calc_length() for e in f.edges)
                return L > GOLD_L and 2 * f.calc_area() / max(L, 1e-6) < GOLD_H
            def facing(f):
                n = (R3 @ f.normal).normalized()
                return n.x * side > 0.4 if kind == 'Forearm' else -n.y > 0.4
            for f in [f for f in bm.faces if f[lay] == C['steel'] and thin(f) and facing(f)]:
                f[lay] = C['gold']
        for f in bm.faces:
            for l in f.loops:
                l[uvl].uv = uv_at(f[lay])
        cnt = {}
        for f in bm.faces:
            cnt[PAL[f[lay]][0]] = cnt.get(PAL[f[lay]][0], 0) + 1
        bm.faces.layers.int.remove(lay)
        if kind == 'Forearm':
            # x1.15 across (Roblox X and Z = Blender X and Y), length kept, about the joint (the object origin)
            o = M.translation.copy()
            for v in bm.verts:
                w = M @ v.co; d = w - o
                w = o + Vector((d.x * 1.15, d.y * 1.15, d.z))
                v.co = M.inverted() @ w
        bm.to_mesh(me); bm.free(); me.update()
        ob.name = ob.name.replace('Set_Claude_', 'Set_ClaudeV2_'); me.name = ob.name
        report[ob.name] = dict(tris=sum(len(p.vertices) - 2 for p in me.polygons), cells=cnt, runes=runes)
        print(ob.name, report[ob.name])

# palette + emissive mask
W, Hh = 8 * N, 8
def srgb(hx):
    return [int(hx[i:i + 2], 16) / 255 for i in (1, 3, 5)]
img = bpy.data.images.new('Set_ClaudeV2_palette', W, Hh, alpha=False); px = []
for y in range(Hh):
    for _, hx in PAL:
        px += (srgb(hx) + [1.0]) * 8
img.pixels = px; img.filepath_raw = os.path.join(out, 'Set_ClaudeV2_palette.png'); img.file_format = 'PNG'; img.save()
mk = bpy.data.images.new('Set_ClaudeV2_emissive_mask', W, Hh, alpha=False); mp = []
for y in range(Hh):
    for i, _ in enumerate(PAL):
        mp += ([1.0, 1.0, 1.0, 1.0] if i in GLOW_CELLS else [0.0, 0.0, 0.0, 1.0]) * 8
mk.pixels = mp; mk.filepath_raw = os.path.join(out, 'Set_ClaudeV2_emissive_mask.png'); mk.file_format = 'PNG'; mk.save()
mat = bpy.data.materials.new('Set_ClaudeV2'); mat.use_nodes = True
tex = mat.node_tree.nodes.new('ShaderNodeTexImage'); tex.image = img; tex.interpolation = 'Closest'
mat.node_tree.links.new(tex.outputs['Color'], mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])

# export (export_armor.py REV D3 settings), one FBX per region (+ one per region for its Legendary gold trims)
jobs = [('Set_ClaudeV2_%s.fbx' % r, o) for r, o in objs_by_region.items()] + [('Set_ClaudeV2_%s_Gold.fbx' % r, o) for r, o in GOLD.items()]
for fname, objs in jobs:
    for ob in objs:
        ob.data.materials.clear(); ob.data.materials.append(mat)
    for o in bpy.data.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[0]
    old = os.getcwd(); os.chdir(out)
    try:
        bpy.ops.export_scene.fbx(filepath=os.path.join(out, fname), use_selection=True,
                                 object_types={'MESH'}, global_scale=1.0, apply_unit_scale=True,
                                 apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                                 bake_space_transform=False, mesh_smooth_type='OFF', use_mesh_modifiers=False,
                                 add_leaf_bones=False, bake_anim=False, path_mode='STRIP', embed_textures=False)
    finally:
        os.chdir(old)

# mounts: the Claude mounts with the new names, files and tris (pivots unchanged: same objects, same origins)
m = json.load(open(os.path.join(src, 'Set_Claude_mounts.json')))
m['set'] = 'ClaudeV2'
m['version'] = ('ClaudeV2 (ARI 12-05, Tank Benchmark A): retint of the 4k Claude set on new palette cells, glow lines on '
                'Chest/Forearms/Legs only, plain shoulders, 1 cyan + 3 red runes, Forearms x1.15 across; same pivots')
m['texture'] = ('Set_ClaudeV2_palette.png (ColorMap) + Set_ClaudeV2_emissive_mask.png (EmissiveMaskContent): glow = cells 0 '
                '(#C06BFF lines) and 6 (#4DE8FF core rune); red cell 4 is solid, never in the mask. One SurfaceAppearance '
                'for every piece (metal 0.7 / rough 0.4 on the shells via the Surfaces template), no Neon')
for k, p in m['pieces'].items():
    p['object'] = p['object'].replace('Set_Claude_', 'Set_ClaudeV2_')
    p['file'] = p['file'].replace('Set_Claude_', 'Set_ClaudeV2_')
    if p['object'] in report:
        p['tris'] = report[p['object']]['tris']
        p['runes'] = report[p['object']]['runes']
    if k.startswith('Forearm'):
        p['scale_note'] = 'x1.15 in X and Z (Roblox), length kept, about the joint'
for k, p in list(m['pieces'].items()):
    g = p['object'] + '_Gold'
    if g in report:
        m['pieces'][k + '_Gold'] = dict(p, object=g, file=p['file'].replace('.fbx', '_Gold.fbx'), tris=report[g]['tris'],
                                        runes=[], grade='Legendary only (gold trims over the piece; surface ClaudeV2_Full)')
m['tris_total'] = sum(r['tris'] for k, r in report.items() if not k.endswith('_Gold'))
m['tris_gold'] = sum(r['tris'] for k, r in report.items() if k.endswith('_Gold'))
json.dump(m, open(os.path.join(out, 'Set_ClaudeV2_mounts.json'), 'w'), indent=1)
print('TRIS total', m['tris_total'])

# backface-culled check renders (front and back), all pieces at their rig-space places
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'TEXTURE'; sc.display.shading.show_backface_culling = True
sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 800, 900
sc.world = bpy.data.worlds.new('w'); sc.world.color = (0.35, 0.37, 0.4)          # grey: holes / culled faces show
for o in bpy.data.objects:
    o.hide_render = o.type != 'MESH'
cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cd.ortho_scale = 7.0; cam = bpy.data.objects.new('c', cd)
sc.collection.objects.link(cam); sc.camera = cam
for tag, d in (('front', Vector((0, -1, 0))), ('back', Vector((0, 1, 0)))):
    cam.location = Vector((0, 0, 0.3)) + d * 30
    cam.rotation_euler = (Vector((0, 0, 0.3)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out, 'check_%s.png' % tag); bpy.ops.render.render(write_still=True)
print('done')

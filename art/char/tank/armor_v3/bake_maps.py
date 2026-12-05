"""Bake + paint the Tank armour maps (ARI 12-05, the studio pipeline MAX approved; exec'd by build_tank_armor.py after
build_set(), with PIECES / PALETTE / CELL / OUT in scope).
1. every low piece gets one shared UV atlas ('Atlas', packed across the whole set, 1024 px);
2. a high-poly copy per piece: hard edges bevelled (3 segments) and subdivided, so the low mesh stays cheap and the
   bevels / soft highlights come back as the baked normal map;
3. Cycles bakes high -> low: tangent normal (OpenGL, Roblox), AO (the body included: contact shadows), curvature
   (pointiness), material IDs (the palette cells);
4. the maps are painted from them: ColorMap = cell colour x AO, convex edges lifted (worn metal highlight), crevices
   darkened, glow cells left flat and bright; Metalness / Roughness per cell (edges a little smoother); emissive masks
   (Seams = #C06BFF lines, Full = lines + the cyan rune); the Legendary ColorMap (bronze shell, gold rims)."""
import bmesh
import numpy as np

RES = 1024
LOWS = {n: d['obj'] for n, d in PIECES.items()}
HEX = {'glow': '#C06BFF', 'shell': '#141018', 'steel': '#5B5868', 'mid': '#3A2266', 'red': '#B0122A',
       'deep': '#221838', 'cyan': '#4DE8FF', 'gold': '#5B5868'}
GOLD_HEX = dict(HEX, shell='#2A2014', gold='#B8862E')
ORDER = [n for n, _ in PALETTE]
METAL = {'glow': 0.0, 'shell': 0.75, 'steel': 0.9, 'mid': 0.1, 'red': 0.2, 'deep': 0.3, 'cyan': 0.0, 'gold': 0.9}
ROUGH = {'glow': 0.5, 'shell': 0.42, 'steel': 0.3, 'mid': 0.8, 'red': 0.5, 'deep': 0.6, 'cyan': 0.5, 'gold': 0.3}


def rgb(hx):
    return np.array([int(hx[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)


# ---- 1. atlas UVs (the palette-cell UVs stay as 'Cells' for the ID bake)
for ob in LOWS.values():
    ob.data.uv_layers[0].name = 'Cells'
    at = ob.data.uv_layers.new(name='Atlas'); ob.data.uv_layers.active = at
bpy.ops.object.select_all(action='DESELECT')
for ob in LOWS.values():
    ob.select_set(True)
bpy.context.view_layer.objects.active = next(iter(LOWS.values()))
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004, scale_to_bounds=False, correct_aspect=True)
bpy.ops.uv.select_all(action='SELECT')
bpy.ops.uv.pack_islands(udim_source='CLOSEST_UDIM', rotate=True, rotate_method='ANY', scale=True, merge_overlap=False,
                        margin_method='FRACTION', margin=0.004, shape_method='CONCAVE')
bpy.ops.object.mode_set(mode='OBJECT')

# ---- 2. high-poly copies
HIGHS = {}
for n, ob in LOWS.items():
    h = ob.copy(); h.data = ob.data.copy(); h.name = 'HI_' + n; bpy.context.scene.collection.objects.link(h)
    h.parent = None; h.matrix_world = ob.matrix_world.copy()
    bm = bmesh.new(); bm.from_mesh(h.data)
    edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(30)]
    bmesh.ops.bevel(bm, geom=edges, offset=0.025, segments=3, affect='EDGES', profile=0.5, clamp_overlap=True)
    bm.to_mesh(h.data); bm.free()
    h.data.uv_layers.active = h.data.uv_layers['Cells']
    ca = h.data.color_attributes.new('cellcol', 'FLOAT_COLOR', 'CORNER'); cu = h.data.uv_layers['Cells'].data
    for poly in h.data.polygons:
        u = sum(cu[li].uv.x for li in poly.loop_indices) / poly.loop_total
        col = list(rgb(HEX[ORDER[min(len(ORDER) - 1, int(u * len(ORDER)))]])) + [1.0]
        for li in poly.loop_indices:
            ca.data[li].color = col
    m = h.modifiers.new('sub', 'SUBSURF'); m.subdivision_type = 'SIMPLE'; m.levels = m.render_levels = 2
    HIGHS[n] = h

# ---- 3. materials + bakes
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'
bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = 0.04; bk.max_ray_distance = 0.12
bk.margin = 4; bk.use_clear = False
pal_img = bpy.data.images.new('pal_ids', 8 * len(PALETTE), 8, alpha=False); px = []
for y in range(8):
    for n in ORDER:
        px += (list(rgb(HEX[n])) + [1.0]) * 8
pal_img.pixels = px; pal_img.colorspace_settings.name = 'Non-Color'


def img(name, fill):
    i = bpy.data.images.new(name, RES, RES, alpha=False, float_buffer=True)
    i.colorspace_settings.name = 'Non-Color'; i.pixels = list(fill) * (RES * RES); return i


TARGETS = {'normal': img('t_normal', (0.5, 0.5, 1.0, 1.0)), 'ao': img('t_ao', (1, 1, 1, 1)),
           'curv': img('t_curv', (0.5, 0.5, 0.5, 1.0)), 'id': img('t_id', (0, 0, 0, 1))}


def high_mat(kind):
    m = bpy.data.materials.new('hi_' + kind); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission')
    nt.links.new(em.outputs[0], out.inputs[0])
    if kind == 'id':
        ca = nt.nodes.new('ShaderNodeVertexColor'); ca.layer_name = 'cellcol'
        nt.links.new(ca.outputs['Color'], em.inputs[0])
    elif kind == 'curv':
        g = nt.nodes.new('ShaderNodeNewGeometry'); cr = nt.nodes.new('ShaderNodeValToRGB')
        cr.color_ramp.elements[0].position = 0.44; cr.color_ramp.elements[1].position = 0.56
        nt.links.new(g.outputs['Pointiness'], cr.inputs[0]); nt.links.new(cr.outputs[0], em.inputs[0])
    else:
        bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); nt.links.new(bs.outputs[0], out.inputs[0])
    return m


def low_mat(target):
    m = bpy.data.materials.new('lo_' + target.name); m.use_nodes = True; nt = m.node_tree
    uv = nt.nodes.new('ShaderNodeUVMap'); uv.uv_map = 'Atlas'
    tx = nt.nodes.new('ShaderNodeTexImage'); tx.image = target; nt.links.new(uv.outputs[0], tx.inputs[0])
    nt.nodes.active = tx
    return m


HM = {k: high_mat(k) for k in ('id', 'curv', 'plain')}
for kind, btype, samples in (('normal', 'NORMAL', 1), ('id', 'EMIT', 1), ('curv', 'EMIT', 4), ('ao', 'AO', 32)):
    sc.cycles.samples = samples
    for lo in LOWS.values():
        lo.visible_diffuse = lo.visible_shadow = lo.visible_glossy = lo.visible_transmission = True
    lm = low_mat(TARGETS[kind])
    for n, lo in LOWS.items():
        hi = HIGHS[n]
        hi.data.materials.clear(); hi.data.materials.append(HM['id' if kind == 'id' else 'curv' if kind == 'curv' else 'plain'])
        for other in HIGHS.values():
            other.hide_render = (kind == 'ao')
        lo.data.materials.clear(); lo.data.materials.append(lm)
        bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); lo.select_set(True)
        bpy.context.view_layer.objects.active = lo
        if btype == 'NORMAL':
            bk.normal_space = 'TANGENT'
        if kind == 'ao':
            # AO from the low piece itself (+ the body and the other pieces): selected-to-active AO came out black
            bk.use_selected_to_active = False; hi.select_set(False)
            lo.visible_diffuse = lo.visible_shadow = lo.visible_glossy = lo.visible_transmission = True
            hi.hide_render = True
        bpy.ops.object.bake(type=btype)
        bk.use_selected_to_active = True; hi.hide_render = False
    print('baked', kind)

# ---- 4. paint the maps
def arr(i):
    return np.array(i.pixels[:], np.float32).reshape(RES, RES, 4)[:, :, :3]


N_, AO, CV, ID = arr(TARGETS['normal']), arr(TARGETS['ao'])[:, :, 0], arr(TARGETS['curv'])[:, :, 0], arr(TARGETS['id'])
cols = np.stack([rgb(HEX[n]) for n in ORDER])
lab = np.argmin(((ID[:, :, None, :] - cols[None, None]) ** 2).sum(-1), -1)          # nearest palette cell per pixel
used = ID.sum(-1) > 0.02
cvn = np.clip((CV - 0.5) * 2.0, -1, 1)                                                  # -1 crevice .. +1 sharp edge


def paint(hexmap):
    base = np.stack([rgb(hexmap[n]) for n in ORDER])[lab]
    glowish = np.isin(lab, [ORDER.index('glow'), ORDER.index('cyan')])
    ao = np.clip(0.45 + 0.55 * AO, 0, 1)[:, :, None]
    edge = np.clip(cvn, 0, 1)[:, :, None]; crev = np.clip(-cvn, 0, 1)[:, :, None]
    lift = np.array([0.32, 0.31, 0.36], np.float32)                                     # worn-metal highlight
    out = base * ao * (1 - 0.35 * crev) + edge * 0.55 * (lift - base * 0.4)
    out[glowish] = base[glowish]
    out[~used] = 0
    return np.clip(out, 0, 1)


def save(name, a3, srgb=True):
    a3 = np.clip(a3, 0, 1)
    if a3.ndim == 2:
        a3 = np.repeat(a3[:, :, None], 3, -1)
    im = bpy.data.images.new(name, RES, RES, alpha=False)
    im.colorspace_settings.name = 'sRGB' if srgb else 'Non-Color'
    im.pixels = np.concatenate([a3, np.ones((RES, RES, 1), np.float32)], -1).ravel().tolist()
    im.filepath_raw = os.path.join(OUT, name + '.png'); im.file_format = 'PNG'; im.save()


# the painted colours are display (sRGB) values: write them through a Non-Color image so the bytes are kept as is
save('Set_ClaudeV3_color', paint(HEX), srgb=False)
save('Set_ClaudeV3_color_gold', paint(GOLD_HEX), srgb=False)
save('Set_ClaudeV3_normal', N_, srgb=False)
met = np.array([METAL[n] for n in ORDER], np.float32)[lab]; rou = np.array([ROUGH[n] for n in ORDER], np.float32)[lab]
rou = rou - 0.12 * np.clip(cvn, 0, 1)
met[~used] = 0; rou[~used] = 1
save('Set_ClaudeV3_metalness', met, srgb=False); save('Set_ClaudeV3_roughness', rou, srgb=False)
save('Set_ClaudeV3_mask_seams', (lab == ORDER.index('glow')) & used, srgb=False)
save('Set_ClaudeV3_mask_full', np.isin(lab, [ORDER.index('glow'), ORDER.index('cyan')]) & used, srgb=False)
save('Set_ClaudeV3_ao_debug', AO, srgb=False); save('Set_ClaudeV3_curv_debug', CV, srgb=False)
print('MAPS', 'glow %.2f %%' % (100 * (np.isin(lab, [0, 6]) & used).sum() / max(1, used.sum())))

# ---- 5. game meshes: the atlas is their only UV map; the high copies go
for n, lo in LOWS.items():
    lo.data.uv_layers.remove(lo.data.uv_layers['Cells'])
    lo.data.materials.clear(); lo.data.materials.append(palette_material())
for h in HIGHS.values():
    bpy.data.objects.remove(h, do_unlink=True)

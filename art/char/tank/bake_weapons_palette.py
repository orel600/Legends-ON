# Tank weapons + chain with their colours carried by ONE small texture (Roblox: one texture per MeshPart; flat
# untextured materials import as grey). Palette atlas: each face's UVs point at the centre of its colour swatch,
# so the faceted black/purple checker and the iron survive exactly, with a single material per mesh.
# Run in an EMPTY, UNSAVED Blender session (keeps the FBX NativeFile field empty), from the repo root paths below.
# Output: assets/char/tank/char_tank_weapons_baked_v2.fbx (TankWeaponL, TankWeaponR, TankChain, same back-carry
# positions as char_tank_static.fbx) + char_tank_weapons_palette.png. Then run fbx_strip_paths.py on the FBX.
import os
import bpy

ROOT = os.environ.get('ARI_REPO', r'C:\Orel claude\roblox-game-ari-tank-baked')
SRC = os.path.join(ROOT, 'art', 'char', 'tank', 'char_tank_static.blend')
OUT = os.path.join(ROOT, 'assets', 'char', 'tank')
SIZE = 256
# swatches (linear RGB, same values as the flat materials M_TankIron / M_TankBlack / M_TankPurple), as quadrants
SWATCH = {'M_TankIron': ((0.045, 0.045, 0.05), (0.25, 0.75)),
          'M_TankBlack': ((0.018, 0.017, 0.022), (0.75, 0.75)),
          'M_TankPurple': ((0.20, 0.12, 0.44), (0.25, 0.25))}
NAMES = ('TankWeaponL', 'TankWeaponR', 'TankChain')


def palette_image():
    img = bpy.data.images.new('char_tank_weapons_palette', SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = 'sRGB'
    px = [0.0] * (SIZE * SIZE * 4)
    for (rgb, (u, v)) in SWATCH.values():
        srgb = [(c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055) for c in rgb]   # stored as sRGB
        for y in range(int((v - 0.25) * SIZE), int((v + 0.25) * SIZE)):
            for x in range(int((u - 0.25) * SIZE), int((u + 0.25) * SIZE)):
                i = (y * SIZE + x) * 4; px[i:i + 4] = (*srgb, 1.0)
    img.pixels = px
    path = os.path.join(OUT, 'char_tank_weapons_palette.png')
    img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    img.pack(); img.filepath = 'char_tank_weapons_palette.png'
    return img


def palette_material(img):
    m = bpy.data.materials.new('M_TankWeaponsPalette'); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; t.interpolation = 'Closest'
    nt.links.new(t.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.6; b.inputs['Metallic'].default_value = 0.3
    return m


def run():
    with bpy.data.libraries.load(SRC, link=False) as (src, dst):
        dst.objects = list(NAMES)
    img = palette_image(); pm = palette_material(img)
    objs = []
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
        assert o.parent is None, o.name          # static file: weapons/chain are unparented, at their back-carry place
        o.data = o.data.copy(); me = o.data
        uv = me.uv_layers.get('PaletteUV') or me.uv_layers.new(name='PaletteUV')
        me.uv_layers.active = uv
        for p in me.polygons:
            mname = me.materials[p.material_index].name.split('.')[0] if me.materials else 'M_TankIron'
            u, v = SWATCH.get(mname, SWATCH['M_TankIron'])[1]
            for li in p.loop_indices:
                uv.data[li].uv = (u, v)
            p.material_index = 0
        for name in [l.name for l in me.uv_layers if l.name != 'PaletteUV']:
            me.uv_layers.remove(me.uv_layers[name])
        me.materials.clear(); me.materials.append(pm)
        objs.append(o)
    win = bpy.context.window_manager.windows[0]
    for x in bpy.context.view_layer.objects:
        x.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    old = os.getcwd(); os.chdir('C:\\')
    try:
        with bpy.context.temp_override(window=win, selected_objects=objs, active_object=objs[0]):
            bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, 'char_tank_weapons_baked_v2.fbx'), use_selection=True,
                                     object_types={'MESH'}, global_scale=1.0, apply_unit_scale=True,
                                     apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                                     bake_space_transform=True, mesh_smooth_type='FACE', use_mesh_modifiers=True,
                                     add_leaf_bones=False, bake_anim=False, path_mode='COPY', embed_textures=True)
    finally:
        os.chdir(old)
    return {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs}


if __name__ in ('__main__', 'bake'):
    RESULT = run()

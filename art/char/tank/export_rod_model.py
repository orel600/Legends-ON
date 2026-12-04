# The approved Tank rod (Orel 16.11, tank_static_proof.png) as ONE mesh for ReplicatedStorage.Assets.Tank.Rod
# (ARI 3.12.2026). In game the placeholder ball is solid purple; the approved ball is a black/purple CHECKER.
# Geometry: build_tank_weapons.weapon_mesh, unchanged (292 tris). Colours: the 256 px palette atlas of
# bake_weapons_palette.py (assets/char/tank/char_tank_weapons_palette.png): each face's UVs point at its swatch, so the
# faceted checker and the iron survive with one texture.
# Orientation for KitVisuals: rod along +X, grip ring at -X, ball at +X, origin = the middle of the 5.3-stud rod
# (tip to grip end). Units: studs (FBX scale only matters for the raw mesh; the MeshPart's Size sets the real size).
# Run: blender -b --factory-startup -P art/char/tank/export_rod_model.py -- <repo>
# Output: assets/char/tank/char_tank_rod.fbx + prints the mesh bounds (studs) for make_rod_rbxmx.py.
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

REPO = sys.argv[sys.argv.index('--') + 1]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
ns = {'__name__': 'tank_weapons'}
exec(open(os.path.join(REPO, 'art/char/tank/build_tank_weapons.py'), encoding='utf-8').read().replace('N_LINKS = build()', ''), ns)
ST, LEN, GRIP_LEN = ns['ST'], ns['LEN'], ns['GRIP_LEN']
me = ns['weapon_mesh']('TankRod')               # metres, +Z = ball end, origin = grip centre

# metres -> studs, +Z -> +X, origin -> the rod's middle (tip at +LEN/2, grip end at -LEN/2)
z_mid = (LEN - GRIP_LEN / 2 - LEN / 2) * ST      # the middle of tip .. grip end, measured from the grip centre
T = Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Scale(1 / ST, 4) @ Matrix.Translation((0, 0, -z_mid))
me.transform(T)

SWATCH = {'M_TankIron': (0.25, 0.75), 'M_TankBlack': (0.75, 0.75), 'M_TankPurple': (0.25, 0.25)}
uv = me.uv_layers.new(name='PaletteUV'); me.uv_layers.active = uv
for p in me.polygons:
    u, v = SWATCH[me.materials[p.material_index].name.split('.')[0]]
    for li in p.loop_indices:
        uv.data[li].uv = (u, v)
    p.material_index = 0
img = bpy.data.images.load(os.path.join(REPO, 'assets/char/tank/char_tank_weapons_palette.png'))
pm = bpy.data.materials.new('M_TankRodPalette'); pm.use_nodes = True
t = pm.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img; t.interpolation = 'Closest'
pm.node_tree.links.new(t.outputs['Color'], pm.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
me.materials.clear(); me.materials.append(pm)
ob = bpy.data.objects.new('TankRod', me); bpy.context.scene.collection.objects.link(ob)

xs = [v.co for v in me.vertices]
mn = [min(v[i] for v in xs) for i in range(3)]; mx = [max(v[i] for v in xs) for i in range(3)]
# Roblox axes after export (axis_up Y, axis_forward Z): X = X, Y = Blender Z, Z = -Blender Y
bounds = dict(size=[mx[0] - mn[0], mx[2] - mn[2], mx[1] - mn[1]],
              centre=[(mx[0] + mn[0]) / 2, (mx[2] + mn[2]) / 2, -(mx[1] + mn[1]) / 2],
              grip_centre_x=-(LEN / 2 - GRIP_LEN / 2), ball_centre_x=LEN / 2 - ns['TIP_OUT'] - ns['BALL'] / 2,
              tris=sum(len(p.vertices) - 2 for p in me.polygons))
for x in bpy.context.scene.objects:
    x.select_set(False)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
out = os.path.join(REPO, 'assets/char/tank/char_tank_rod.fbx')
old = os.getcwd(); os.chdir('C:\\')
try:
    bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                             bake_space_transform=True, mesh_smooth_type='FACE', add_leaf_bones=False, bake_anim=False,
                             path_mode='COPY', embed_textures=True)
finally:
    os.chdir(old)
json.dump({k: ([round(x, 4) for x in v] if isinstance(v, list) else (round(v, 4) if isinstance(v, float) else v))
           for k, v in bounds.items()},
          open(os.path.join(REPO, 'assets/char/tank/char_tank_rod_bounds.json'), 'w', encoding='utf-8'), indent=1)
print('ROD ' + json.dumps(bounds))

# Driver for art/char/warrior/rig_r15.py (run inside Blender via the MCP, unsaved session):
#   ROOT = <worktree>; ROLE = 'assassin'; exec(open(<this file>).read())  ->  result dict
# build -> panel rebind -> stretch report -> test-pose renders (art/char/<role>/renders/rig/, untracked) ->
# Roblox space + _Att -> pack texture -> export assets/char/<role>/char_<role>_rig.fbx -> re-import check -> quit.
# Afterwards (shell): python art/char/tank/fbx_strip_paths.py <fbx>, then build the poses sheet.
import importlib.util
import math
import os
import bpy
from mathutils import Vector

R = ROOT; role = ROLE  # noqa: F821  (set by the caller)
O = os.path.join(R, 'art', 'char', role, 'renders', 'rig'); os.makedirs(O, exist_ok=True)
sp = importlib.util.spec_from_file_location('rig', os.path.join(R, 'art', 'char', 'warrior', 'rig_r15.py'))
rg = importlib.util.module_from_spec(sp); sp.loader.exec_module(rg)
body, rig, info = rg.build(role, R)
info['panel_verts_rebound'] = rg.fix_panels(role, body, rig)


def stretch_report(poses=('arms_up', 'stride', 'windup'), ratio=2.5, max_rest_len=0.08):
    """faces with an edge that stretches > ratio in a pose (short at rest): the auto-weight failure signal"""
    me = body.data; rest = [v.co.copy() for v in me.vertices]; out = {}
    for p in poses:
        rg.pose(rig, p)
        dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg); em = ev.to_mesh()
        posed = [v.co.copy() for v in em.vertices]; ev.to_mesh_clear(); bad = []
        for f in me.polygons:
            vs = list(f.vertices)
            for i in range(len(vs)):
                a, b = vs[i], vs[(i + 1) % len(vs)]
                l0 = (rest[a] - rest[b]).length
                if l0 < max_rest_len and (posed[a] - posed[b]).length > ratio * max(l0, 0.004):
                    bad.append(f.center.copy()); break
        out[p] = (len(bad), [tuple(round(c, 2) for c in v) for v in bad[:: max(1, len(bad) // 8)]][:8])
    rg.pose(rig, 'rest')
    return out


info['stretch'] = stretch_report()
H = max(v.co.z for v in body.data.vertices)
rig.hide_render = True
sc = bpy.context.scene
w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.85, 0.85, 0.88, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.8
sun = bpy.data.objects.new('Sun', bpy.data.lights.new('Sun', 'SUN')); sc.collection.objects.link(sun)
sun.data.energy = 3.0; sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
r = sc.render; r.engine = 'BLENDER_EEVEE'; sc.view_settings.view_transform = 'Standard'
r.resolution_x, r.resolution_y = 500, 620; sc.eevee.taa_render_samples = 24
r.image_settings.media_type = 'IMAGE'; r.image_settings.file_format = 'PNG'
k = H / 1.54; c = Vector((0, 0, 0.85 * k))
for p in ('rest', 'arms_up', 'stride', 'windup'):
    rg.pose(rig, p)
    for n, d in (('front', Vector((0, -4.2, 0.3))), ('q34', Vector((2.8, -3.0, 0.9))), ('side', Vector((4.2, 0, 0.3)))):
        cam.location = c + d * k; cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = 50
        r.filepath = os.path.join(O, f'{p}_{n}.png'); bpy.ops.render.render(write_still=True)
for p, t, d in (('arms_up', Vector((0, 0, 1.15)), Vector((0.3, -1.6, 0.2))), ('windup', Vector((-0.2, 0, 1.2)), Vector((0.4, -1.4, 0.3)))):
    rg.pose(rig, p); t = t * k; cam.location = t + d * k
    cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = 50
    r.filepath = os.path.join(O, f'{p}_close.png'); bpy.ops.render.render(write_still=True)
rg.pose(rig, 'rest')
for nm in ('Sun', 'Cam'):
    bpy.data.objects.remove(bpy.data.objects[nm])
M = rg.to_roblox_space(body, rig); atts = rg.add_attachments(rig, M, role)
for i in {n.image for m in body.data.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}:
    if not i.packed_file:
        i.pack()
    i.filepath = 'x' * 200; i.filepath = f'char_{role}_color.png'
    for pf in i.packed_files:
        pf.filepath = i.filepath
bname = role.capitalize() + 'Body'; body.name = bname; rig.name = 'R15Rig'
out = os.path.join(R, 'assets', 'char', role, f'char_{role}_rig.fbx')
rg.export(body, rig, out, extra=[bpy.data.objects[a] for a in atts])
bpy.ops.wm.read_homefile(use_empty=True)
with bpy.context.temp_override(window=bpy.context.window_manager.windows[0]):
    bpy.ops.import_scene.fbx(filepath=out, axis_forward='Z', axis_up='Y')
a = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; b = bpy.data.objects[bname]
ws = [b.matrix_world @ v.co for v in b.data.vertices]
chk = {'nbones': len(a.data.bones), 'natt': sum(1 for o in bpy.data.objects if '_Att' in o.name), 'faces': len(b.data.polygons),
       'tris': sum(len(p.vertices) - 2 for p in b.data.polygons), 'max_infl': max(len(v.groups) for v in b.data.vertices),
       'mesh_z': (round(min(v.z for v in ws), 3), round(max(v.z for v in ws), 3)),
       'front_y_mean_nose': round(max(ws, key=lambda v: v.z).y, 3),
       # facing check: toes point forward; Roblox front = file -Z = Blender -Y after this import, so this must be < 0
       'feet_band_mean_y': round(sum(v.y for v in ws if v.z < min(w.z for w in ws) + 0.25) / max(1, sum(1 for v in ws if v.z < min(w.z for w in ws) + 0.25)), 3),
       'img': [(i.name, tuple(i.size), i.packed_file is not None) for i in bpy.data.images]}
bpy.ops.wm.read_homefile(use_empty=True)


def _q():
    bpy.ops.wm.quit_blender(); return None


if globals().get('QUIT', True):
    bpy.app.timers.register(_q, first_interval=1.0)
result = {'info': {k2: info[k2] for k2 in info if k2 != 'bones'}, 'chk': chk}

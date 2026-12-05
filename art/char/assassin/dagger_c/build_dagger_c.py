"""Assassin Dagger C "Reaper hook" as a game mesh, 1:1 with the sample (ARI 5.12; MAX: the picked dagger had no model).
blender -b --factory-startup -P build_dagger_c.py -- <out_dir>
Geometry = art/vfx/class-preview-3d/dagger.js buildDagger(variant 'C') point for point: the same plate outlines,
depths and bevels, the 6-sided grip with 6 wraps, the pommel spike, the finger ring, the guard, the hooked blade,
its glow edge (thicker than the blade, so it shows on both faces), the inner spike, 4 back teeth and the glow line.
Frame (as the sample, in studs): grip at the origin, blade along +Y (tip ~2.0), cutting edge toward +X, thickness Z.
Built in Blender as (x, -z, y) so the FBX export (-Z forward, Y up) lands in that frame. Dagger_R as authored,
Dagger_L mirrored (the sample's mirror for the left hand), normals recalculated so neither is inside out.
Palette (Assassin crimson set): black core, steel trim, crimson glow (the emissive mask cell)."""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index('--') + 1]
os.makedirs(out, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
PALETTE = [('core', (0.012, 0.010, 0.016)), ('trim', (0.34, 0.36, 0.42)), ('glow', (1.0, 0.010, 0.027))]   # linear
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}


def B(x, y, z):                     # sample frame (Y up, edge +X, thickness Z) -> Blender
    return Vector((x, -z, y))


class Mesh:
    def __init__(self):
        self.bm = bmesh.new(); self.cells = []

    def plate(self, pts, depth, cell, bevel=0.012, z=0.0, mir=1):
        # explicit winding, no normal recalculation: recalc_face_normals guessed wrong on the thin concave plates and
        # flipped the glow edge's caps, which then vanished under backface culling. The outline is made CCW (the
        # mirror flips it), so the caps face +-Z and every side quad faces out.
        bm = self.bm
        pts = [(x * mir, y) for x, y in pts]
        if sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts))) < 0:
            pts = pts[::-1]
        lo = [bm.verts.new(B(x, y, z - depth / 2)) for x, y in pts]
        hi = [bm.verts.new(B(x, y, z + depth / 2)) for x, y in pts]
        new = [bm.faces.new(lo[::-1]), bm.faces.new(hi)]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            new.append(bm.faces.new((lo[i], lo[j], hi[j], hi[i])))
        if bevel > 0:
            edges = list({e for f in new for e in f.edges})
            res = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect='EDGES', clamp_overlap=True)
            new = list({f for f in new if f.is_valid} | set(res['faces']))
        for f in new:
            f[self.layer()] = CELL[cell]

    def layer(self):
        return self.bm.faces.layers.int.get('cell') or self.bm.faces.layers.int.new('cell')

    def add_prim(self, kind, cell, **kw):
        tmp = bmesh.new()
        if kind == 'cyl':
            bmesh.ops.create_cone(tmp, cap_ends=True, segments=kw['seg'], radius1=kw['r2'], radius2=kw['r1'], depth=kw['h'])
        elif kind == 'cone':
            bmesh.ops.create_cone(tmp, cap_ends=True, segments=kw['seg'], radius1=kw['r'], radius2=0.0, depth=kw['h'])
        elif kind == 'torus':
            R, r, rs, ts = kw['R'], kw['r'], kw['rs'], kw['ts']; rings = []
            for i in range(rs):
                a = 2 * math.pi * i / rs
                rings.append([tmp.verts.new(Vector(((R + r * math.cos(2 * math.pi * j / ts)) * math.cos(a),
                                                     (R + r * math.cos(2 * math.pi * j / ts)) * math.sin(a),
                                                     r * math.sin(2 * math.pi * j / ts)))) for j in range(ts)])
            for i in range(rs):
                for j in range(ts):
                    tmp.faces.new((rings[i][j], rings[(i + 1) % rs][j], rings[(i + 1) % rs][(j + 1) % ts], rings[i][(j + 1) % ts]))
            bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        bmesh.ops.transform(tmp, matrix=kw['mat'], verts=tmp.verts)
        me = bpy.data.meshes.new('t'); tmp.to_mesh(me); tmp.free()
        n0 = len(self.bm.faces); self.bm.from_mesh(me); bpy.data.meshes.remove(me)
        self.bm.faces.ensure_lookup_table()
        for f in self.bm.faces[n0:]:
            f[self.layer()] = CELL[cell]


def build(mir):
    from mathutils import Matrix
    m = Mesh(); L = m.layer()
    Ry = lambda y: Matrix.Translation(B(0, y, 0))
    # grip: the sample's CylinderGeometry(r, r*1.08, h, 6) along +Y (Blender Z), 6 torus wraps
    m.add_prim('cyl', 'core', seg=6, r1=0.08, r2=0.08 * 1.08, h=0.52, mat=Ry(-0.24))
    for i in range(6):
        y = -0.5 + (i + 0.5) * 0.52 / 6
        m.add_prim('torus', 'trim', R=0.08 * 1.05, r=0.08 * 0.28, rs=8, ts=4, mat=Ry(y))
    m.add_prim('cone', 'trim', seg=5, r=0.10, h=0.30, mat=Ry(-0.66) @ Matrix.Rotation(math.pi, 4, 'X'))       # pommel spike
    m.add_prim('torus', 'trim', R=0.13, r=0.04, rs=10, ts=5, mat=Ry(-0.42) @ Matrix.Rotation(math.pi / 2, 4, 'Y'))  # finger ring
    m.plate([[-.3, -.02], [.34, -.02], [.42, .1], [-.36, .1]], .15, 'trim', 0, mir=mir)
    hook = [[-.14, .08], [.16, .08], [.24, .6], [.36, 1.1], [.6, 1.55], [.92, 1.82], [1.1, 1.75], [.86, 1.98], [.52, 1.98],
            [.22, 1.75], [.02, 1.3], [-.1, .7]]
    m.plate(hook, .07, 'core', .015, mir=mir)
    m.plate([[.16, .08], [.24, .6], [.36, 1.1], [.6, 1.55], [.92, 1.82], [1.1, 1.75], [.92, 1.72], [.58, 1.45], [.29, 1.08],
             [.17, .6], [.08, .1]], .085, 'glow', 0, mir=mir)   # (the sample's .008 bevel ate this thin band's caps)
    m.plate([[-.1, .7], [-.34, .95], [-.06, .98]], .07, 'trim', 0, mir=mir)
    for i in range(4):
        y, x = 1.15 + i * .15, .02 + i * .1
        m.plate([[x, y], [x - .12, y + .13], [x + .05, y + .1]], .06, 'trim', 0, mir=mir)
    m.plate([[-.02, .3], [.04, .3], [.3, 1.4], [.24, 1.42]], .09, 'glow', 0, mir=mir)
    bmesh.ops.triangulate(m.bm, faces=m.bm.faces)
    me = bpy.data.meshes.new('Dagger'); uv_cells = [f[L] for f in m.bm.faces]
    m.bm.to_mesh(me); m.bm.free()
    uv = me.uv_layers.new(name='UVMap').data
    for poly, c in zip(me.polygons, uv_cells):
        for li in poly.loop_indices:
            uv[li].uv = ((c * 8 + 4) / (8 * len(PALETTE)), 0.5)
    return me


def palette():
    W, H = 8 * len(PALETTE), 8
    img = bpy.data.images.new('Dagger_C_palette', W, H, alpha=False); px = []
    s = lambda c: 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    for y in range(H):
        for _, col in PALETTE:
            px += [s(col[0]), s(col[1]), s(col[2]), 1.0] * 8
    img.pixels = px; img.filepath_raw = os.path.join(out, 'Dagger_C_palette.png'); img.file_format = 'PNG'; img.save()
    m = bpy.data.materials.new('Dagger_C'); m.use_nodes = True; nt = m.node_tree
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img; tex.interpolation = 'Closest'
    nt.links.new(tex.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
    mk = bpy.data.images.new('Dagger_C_emissive_mask', W, H, alpha=False); mp = []
    for y in range(H):
        for n, _ in PALETTE:
            mp += ([1.0, 1.0, 1.0, 1.0] if n == 'glow' else [0.0, 0.0, 0.0, 1.0]) * 8
    mk.pixels = mp; mk.filepath_raw = os.path.join(out, 'Dagger_C_emissive_mask.png'); mk.file_format = 'PNG'; mk.save()
    return m


mat = palette(); objs = []
for name, mir in (('Dagger_C_R', 1), ('Dagger_C_L', -1)):
    me = build(mir); me.materials.append(mat)
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); objs.append(ob)
    ob.location.x = 0.0
tris = {o.name: len(o.data.polygons) for o in objs}
for o in objs:
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, o.name + '.fbx'), use_selection=True, object_types={'MESH'},
                             axis_forward='-Z', axis_up='Y', apply_unit_scale=True, global_scale=1.0, path_mode='STRIP',
                             # MAX 5.12: without this Roblox imported the daggers 100x (146 x 279 studs); same as the armour
                             apply_scale_options='FBX_SCALE_UNITS', mesh_smooth_type='OFF', add_leaf_bones=False,
                             bake_anim=False)
# backface-culled check renders, both faces of each dagger
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'TEXTURE'; sc.display.shading.show_backface_culling = True
sc.render.resolution_x = 1000; sc.render.resolution_y = 600; sc.view_settings.view_transform = 'Standard'
objs[1].location.x = -1.6
camd = bpy.data.cameras.new('c'); camd.type = 'ORTHO'; camd.ortho_scale = 5.6; cam = bpy.data.objects.new('c', camd)
sc.collection.objects.link(cam); sc.camera = cam
for tag, loc in (('front', Vector((-0.3, -8, 0.6))), ('back', Vector((-0.3, 8, 0.6)))):
    cam.location = loc; cam.rotation_euler = (Vector((-0.3, 0, 0.6)) - loc).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(out, 'check_%s.png' % tag); bpy.ops.render.render(write_still=True)
print('TRIS', tris)

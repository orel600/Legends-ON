# Shared kit for hand-built faceted low-poly creatures (style: docs/concept/art-style.md).
# Parts are added into one bmesh with a colour key per face. finish() fits the mesh to its WaveConfig BodySize,
# puts the origin at the feet (or the body centre for flyers), front = Blender -Y (exports to Roblox -Z with the
# FBX settings below), shades flat and carries the colours through ONE palette texture (each face's UVs point at
# its colour swatch). export() writes a path-clean FBX with the texture embedded, from an UNSAVED session.
import math
import os
import bmesh
import bpy
from mathutils import Matrix, Vector

ST = 0.28                                   # metres per stud


class Kit:
    def __init__(self, name, palette):
        self.name = name; self.bm = bmesh.new(); self.palette = palette      # {key: (r, g, b) linear}
        self.keys = list(palette)

    def _add(self, geom_fn, key, matrix):
        tmp = bmesh.new(); geom_fn(tmp)
        bmesh.ops.transform(tmp, matrix=matrix, verts=tmp.verts)
        idx = self.keys.index(key)
        for f in tmp.faces:
            f.material_index = idx
        me = bpy.data.meshes.new('tmp'); tmp.to_mesh(me); tmp.free(); self.bm.from_mesh(me); bpy.data.meshes.remove(me)

    @staticmethod
    def place(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
        return Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ \
            Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*scale, 1))

    def blob(self, key, loc, radii, rot=(0, 0, 0), sub=1):
        self._add(lambda b: bmesh.ops.create_icosphere(b, subdivisions=sub, radius=1.0), key, self.place(loc, rot, radii))

    def cone(self, key, base, tip, r0, r1=0.0, sides=5, twist=0.0):
        base, tip = Vector(base), Vector(tip); d = tip - base
        m = Matrix.Translation(base) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4() @ \
            Matrix.Rotation(twist, 4, 'Z')
        L = d.length
        self._add(lambda b: bmesh.ops.create_cone(b, cap_ends=True, cap_tris=True, segments=sides, radius1=r0,
                                                  radius2=max(r1, 0.0), depth=L,
                                                  matrix=Matrix.Translation((0, 0, L / 2))), key, m)

    def box(self, key, loc, size, rot=(0, 0, 0)):
        self._add(lambda b: bmesh.ops.create_cube(b, size=1.0), key, self.place(loc, rot, size))

    def limb(self, key, pts, r0, r1, sides=5):
        for i in range(len(pts) - 1):
            t0, t1 = i / (len(pts) - 1), (i + 1) / (len(pts) - 1)
            self.cone(key, pts[i], pts[i + 1], r0 + (r1 - r0) * t0, r0 + (r1 - r0) * t1, sides)

    # ------------------------------------------------------------------ finish + export
    def finish(self, body_size_studs, origin='feet'):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
        size = Vector((max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)))
        # BodySize is (X width, Y height, Z length) in Roblox -> Blender (x, z, y)
        if body_size_studs is None:                       # weapons: built in studs, origin given in build units
            s = ST; cx, cy, cz = origin
        else:
            bw, bh, bl = body_size_studs
            target = Vector((bw * ST, bl * ST, bh * ST))
            s = min(target.x / size.x, target.y / size.y, target.z / size.z)      # uniform, fits inside BodySize
            cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
            cz = min(zs) if origin == 'feet' else (max(zs) + min(zs)) / 2
        bmesh.ops.transform(bm, matrix=Matrix.Scale(s, 4) @ Matrix.Translation((-cx, -cy, -cz)), verts=bm.verts)
        me = bpy.data.meshes.new(self.name); bm.to_mesh(me); bm.free()
        # palette texture + UVs
        n = len(self.keys); grid = math.ceil(math.sqrt(n)); SIZE = 64 * grid
        img = bpy.data.images.new(self.name + '_palette', SIZE, SIZE, alpha=False)
        px = [0.0] * (SIZE * SIZE * 4); cell = SIZE // grid
        centre = {}
        for i, k in enumerate(self.keys):
            gx, gy = i % grid, i // grid
            srgb = [(c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055) for c in self.palette[k]]
            for y in range(gy * cell, (gy + 1) * cell):
                for x in range(gx * cell, (gx + 1) * cell):
                    j = (y * SIZE + x) * 4; px[j:j + 4] = (*srgb, 1.0)
            centre[i] = ((gx + 0.5) / grid, (gy + 0.5) / grid)
        img.pixels = px
        for old in [l.name for l in me.uv_layers]:          # e.g. a Tripo UVMap: the palette must be the only UV set
            me.uv_layers.remove(me.uv_layers[old])
        uv = me.uv_layers.new(name='PaletteUV')
        for p in me.polygons:
            u, v = centre[p.material_index]
            for li in p.loop_indices:
                uv.data[li].uv = (u, v)
            p.material_index = 0; p.use_smooth = False
        m = bpy.data.materials.new('M_' + self.name); m.use_nodes = True
        t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = img; t.interpolation = 'Closest'
        b = m.node_tree.nodes['Principled BSDF']; m.node_tree.links.new(t.outputs['Color'], b.inputs['Base Color'])
        b.inputs['Roughness'].default_value = 0.7
        me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me); bpy.context.scene.collection.objects.link(ob)
        self.obj, self.img = ob, img
        return ob, {'scale': round(s, 4), 'tris': sum(len(p.vertices) - 2 for p in me.polygons),
                    'size_studs': tuple(round(v / ST, 2) for v in ob.dimensions)}


def export_fbx(objs, path, img):
    """FBX with the palette embedded; call from an unsaved session (empty NativeFile)."""
    img.filepath_raw = os.path.splitext(path)[0] + '_palette.png'; img.file_format = 'PNG'; img.save()
    img.pack(); img.filepath = os.path.basename(img.filepath_raw)
    for ipf in img.packed_files:                 # the packed copy keeps its source path: make it a bare name
        ipf.filepath = img.filepath
    win = bpy.context.window_manager.windows[0]
    bpy.context.view_layer.update()
    for x in bpy.context.scene.objects:
        x.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    old = os.getcwd(); os.chdir('C:\\')
    try:
        with bpy.context.temp_override(window=win, selected_objects=objs, active_object=objs[0]):
            bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                                     apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                                     axis_up='Y', bake_space_transform=True, mesh_smooth_type='FACE',
                                     use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
                                     path_mode='COPY', embed_textures=True)
    finally:
        os.chdir(old)

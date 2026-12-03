"""ARI (2.12.2026, MAX approved): rebake the Tank's Claude armour set (REV D5, ~13.9k tris) to ~4k tris.
Imports the 10 game FBX (rig space, origins at joints), renders silhouettes (8 yaws) + textured front / 3/4 BEFORE,
decimates each piece (collapse, ratio per piece from a floor-aware share of the target), renders AFTER with the same
cameras, exports the reduced pieces with the same FBX settings as export_armor.py (REV D3) to out/export.
args: src (folder with Set_Claude_*.fbx + palette), out, target, [floor] (min tris kept per piece)"""
import bpy
import traceback

G = {"bpy": bpy, "args": args, "__name__": "claude_rebake"}
BODY = r'''
import glob, math, os
from mathutils import Vector
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
SRC, OUT, TARGET = args["src"], args["out"], int(args["target"]); FLOOR = int(args.get("floor", 60))
REGIONS = ["Back", "Boot", "Chest", "Forearm", "Hip", "Knee", "Shin", "Shoulder", "ShoulderCap", "Thigh"]
os.makedirs(OUT + "/export", exist_ok=True)
reset()
files = {}
for r in REGIONS:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, "Set_Claude_%s.fbx" % r))
    files[r] = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
objs = [o for v in files.values() for o in v]
img = bpy.data.images.load(os.path.join(SRC, "Set_Claude_palette.png"))
for o in objs:                                    # point every material at the palette (FBX path was stripped)
    for sl in o.material_slots:
        m = sl.material
        if m and m.use_nodes:
            for nd in m.node_tree.nodes:
                if nd.type == "TEX_IMAGE":
                    nd.image = img; nd.interpolation = "Closest"
lo, hi = world_bbox(objs); size = hi - lo
piv = bpy.data.objects.new("Pivot", None); bpy.context.scene.collection.objects.link(piv)
piv.location = ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0); bpy.context.view_layer.update()
keep = {o.name: (o.parent, o.matrix_world.copy()) for o in objs}
for o in objs:
    if o.parent is None:
        mw = o.matrix_world.copy(); o.parent = piv; o.matrix_world = mw
span = max((size.x ** 2 + size.y ** 2) ** 0.5, size.z) * 1.1
cam = {"cx": piv.location.x, "cz": (lo.z + hi.z) / 2, "y": piv.location.y - span * 10, "scale": span}
ANG = (0, 45, 90, 135, 180, 225, 270, 315)
def shoot(kind):
    sc = bpy.context.scene
    for deg in ANG:
        piv.rotation_euler = (0, 0, math.radians(deg)); bpy.context.view_layer.update()
        silhouette_render(cam, OUT + "/claude_%s_sil_%03d.png" % (kind, deg))
    sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.background_color = (0.18, 0.2, 0.24)
    for name, deg in (("front", 0), ("34", -35), ("back", 180)):
        piv.rotation_euler = (0, 0, math.radians(deg)); bpy.context.view_layer.update()
        sc.render.filepath = OUT + "/claude_%s_tex_%s.png" % (kind, name); bpy.ops.render.render(write_still=True)
    piv.rotation_euler = (0, 0, 0); bpy.context.view_layer.update()
per_before = {o.name: tri_count([o]) for o in objs}
total_before = sum(per_before.values())
shoot("ref")
# step 0: weld the triangle soup (the D3 export splits vertices at every normal/UV seam; collapse needs connectivity)
import bmesh
welded = {}
for o in objs:
    bm = bmesh.new(); bm.from_mesh(o.data); n0 = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=float(args.get("weld", 0.0005)))
    welded[o.name] = (n0, len(bm.verts)); bm.to_mesh(o.data); bm.free(); o.data.update()
# step 1: planar dissolve (removes coplanar / near-flat subdivisions; keeps UV = palette cell boundaries)
PLANAR = float(args.get("planar_deg", 0))
if PLANAR > 0:
    for o in objs:
        mod = o.modifiers.new("Planar", "DECIMATE"); mod.decimate_type = "DISSOLVE"
        mod.angle_limit = math.radians(PLANAR); mod.delimit = {"UV", "SEAM", "SHARP"}
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=mod.name)
per_planar = {o.name: tri_count([o]) for o in objs}
per_before_c = dict(per_before); per_before = per_planar
# protect the small loose parts (trims, glow strips, panels) with a vertex group so the collapse spends its cuts on
# the big shells; PROTECT_DIAG = bbox diagonal (studs) under which a loose part counts as detail
import bmesh
PROTECT_DIAG = float(args.get("protect_diag", 0))
protected = {}
if PROTECT_DIAG > 0:
    for o in objs:
        bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); seen = set(); keepv = set()
        for v0 in bm.verts:
            if v0.index in seen:
                continue
            stack = [v0]; isl = []
            seen.add(v0.index)
            while stack:
                v = stack.pop(); isl.append(v)
                for e in v.link_edges:
                    w = e.other_vert(v)
                    if w.index not in seen:
                        seen.add(w.index); stack.append(w)
            lo_ = Vector((min(v.co.x for v in isl), min(v.co.y for v in isl), min(v.co.z for v in isl)))
            hi_ = Vector((max(v.co.x for v in isl), max(v.co.y for v in isl), max(v.co.z for v in isl)))
            ext = sorted([hi_.x - lo_.x, hi_.y - lo_.y, hi_.z - lo_.z])
            if ext[0] < PROTECT_DIAG:          # thin in one direction = a strip / trim / panel
                keepv.update(v.index for v in isl)
        bm.free()
        vg = o.vertex_groups.new(name="keep"); vg.add(list(keepv), 1.0, "REPLACE")
        protected[o.name] = len(keepv)
# ratio: every piece keeps at least FLOOR tris; the rest of the target is shared in proportion to size
spare = TARGET - FLOOR * len(objs); big = sum(max(t - FLOOR, 0) for t in per_before.values())
for o in objs:
    t = per_before[o.name]; want = FLOOR + max(t - FLOOR, 0) * spare / max(big, 1)
    ratio = min(1.0, want / max(t, 1))
    if ratio < 0.999:
        mod = o.modifiers.new("Rebake", "DECIMATE"); mod.decimate_type = "COLLAPSE"; mod.ratio = ratio
        mod.use_collapse_triangulate = True
        if "keep" in o.vertex_groups:
            mod.vertex_group = "keep"; mod.invert_vertex_group = True; mod.vertex_group_factor = 50.0
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    me = o.data
    if me.has_custom_normals:
        me.free_normals_split() if hasattr(me, "free_normals_split") else None
    try:
        bpy.ops.mesh.customdata_custom_splitnormals_clear() if False else None
    except Exception:
        pass
    me.shade_smooth()
    if hasattr(me, "set_sharp_from_angle"):
        me.set_sharp_from_angle(angle=math.radians(48))
per_after = {o.name: tri_count([o]) for o in objs}
shoot("cand")
for o in objs:                                     # back to the import placement for the export
    par, mw = keep[o.name]; o.parent = par; o.matrix_world = mw
win = bpy.context.window_manager.windows[0] if bpy.context.window_manager.windows else None
out_files = []
for r, group in files.items():
    for o in bpy.context.scene.objects:
        o.select_set(o in group)
    path = os.path.join(OUT, "export", "Set_Claude_%s.fbx" % r); old = os.getcwd(); os.chdir("C:\\")
    try:
        kw = dict(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=1.0, apply_unit_scale=True,
                  apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y", bake_space_transform=False,
                  mesh_smooth_type="OFF", use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False,
                  path_mode="STRIP", embed_textures=False)
        if win:
            with bpy.context.temp_override(window=win, selected_objects=group, active_object=group[0]):
                bpy.ops.export_scene.fbx(**kw)
        else:
            bpy.ops.export_scene.fbx(**kw)
    finally:
        os.chdir(old)
    out_files.append(os.path.basename(path))
RESULT = {"welded": welded, "protected_verts": protected, "tris_before": total_before, "tris_after_planar": sum(per_planar.values()), "per_planar": per_planar, "tris_after": sum(per_after.values()), "per_before": per_before,
          "per_after": per_after, "objects": {r: [o.name for o in g] for r, g in files.items()},
          "pivots": {o.name: [round(v, 4) for v in o.matrix_world.translation] for o in objs}, "files": out_files}
'''
try:
    exec(BODY, G)
    __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}

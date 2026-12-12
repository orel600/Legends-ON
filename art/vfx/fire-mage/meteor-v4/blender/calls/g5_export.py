# --- game-ready.md section 0 helpers ---
from contextlib import contextmanager

def ov(obj):   # override for operators that accept one (quadriflow, modifier_apply, multires_subdivide)
    return dict(object=obj, active_object=obj, selected_objects=[obj], selected_editable_objects=[obj])

@contextmanager
def selected(objs, active, edit=False):
    """Really select objs and make `active` active inside a 3D viewport context. mode_set, edit-mode UV
    operators and use_selection exports read the view layer, not temp_override (5.2). Restores everything."""
    vl = C.view_layer; old_active = vl.objects.active; old_sel = [o for o in vl.objects if o.select_get()]
    win, area = next((w, a) for w in C.window_manager.windows for a in w.screen.areas if a.type == 'VIEW_3D')
    ctx = dict(window=win, screen=win.screen, area=area, region=next(r for r in area.regions if r.type == 'WINDOW'))
    for o in vl.objects: o.select_set(o in objs)
    vl.objects.active = active
    try:
        with C.temp_override(**ctx):
            if edit: bpy.ops.object.mode_set(mode='EDIT')
            yield
    finally:
        with C.temp_override(**ctx):
            if active.mode != 'OBJECT': bpy.ops.object.mode_set(mode='OBJECT')
        for o in vl.objects: o.select_set(o in old_sel)      # also drops objects an operator added
        vl.objects.active = old_active

# Wave 5 game-ready (game-ready.md Route A, decimate fallback): shell low <= 4k tris, smooth, UV'd; core low for Neon.
# Export the shell + core for Roblox (FBX, triangulated, transforms baked, centred on the origin).
import os
OUT = r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor-v4\export"
os.makedirs(OUT, exist_ok=True)
sh, co = D.objects["FM_MeteorV4_Shell"], D.objects["FM_MeteorV4_Core"]
lo, hi_, _ = bounds([sh]); c = (lo + hi_) / 2
exp = []
for o in (sh, co):
    d = o.copy(); d.data = o.data.copy(); d.name = o.name + "_exp"; D.collections["06 - Game"].objects.link(d)
    d.data.transform(Matrix.Translation(-c) @ d.matrix_world); d.matrix_world = Matrix.Identity(4); exp.append(d)
with selected(exp, exp[0]):
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "FM_MeteorV4.fbx"), use_selection=True, object_types={'MESH'},
        apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', use_mesh_modifiers=True,
        mesh_smooth_type='FACE', use_tspace=True, use_triangles=True, add_leaf_bones=False, bake_anim=False, path_mode='STRIP')
for d in exp:
    me = d.data; D.objects.remove(d); D.meshes.remove(me)
bpy.ops.wm.save_mainfile()
print("exported", os.listdir(OUT), "centre", tuple(round(x, 3) for x in c), "size", tuple(round(x, 3) for x in bounds([sh])[2]))

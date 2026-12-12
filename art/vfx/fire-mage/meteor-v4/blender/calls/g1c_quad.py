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
# Retopo round 2 (game-ready.md Route A): Quadriflow quads instead of a collapse-decimate (which UV-unwrapped into
# ~560 slivers). Rock is NOT symmetric: no mirror. Then shrinkwrap back to the high, triangulate for the count.
col = collection("06 - Game")
hi = D.objects["Meteor_Hi"]
old = D.objects.get("FM_MeteorV4_Shell")
if old:
    prev = D.objects.get("FM_MeteorV4_Shell_dec")
    if prev: D.objects.remove(prev)
    old.name = "FM_MeteorV4_Shell_dec"; old.hide_set(True); old.hide_render = True
# round 3: wrap onto a smoothed proxy of the high, not the high itself: snapping into the 8 cm fissures folded faces
px = D.objects.get("Meteor_Hi_smooth")
if px: D.objects.remove(px)
px = hi.copy(); px.data = hi.data.copy(); px.name = px.data.name = "Meteor_Hi_smooth"; px.modifiers.clear(); col.objects.link(px)
sm = px.modifiers.new("S", "SMOOTH"); sm.factor = 1.0; sm.iterations = 25; apply_modifiers(px); px.hide_set(True); px.hide_render = True
o = hi.copy(); o.data = hi.data.copy(); o.name = o.data.name = "FM_MeteorV4_Shell"; o.modifiers.clear(); col.objects.link(o)
for a in [a.name for a in o.data.attributes if a.name in ("crack", "near", "bleed")]:
    o.data.attributes.remove(o.data.attributes[a])
o.hide_set(False); o.hide_render = False
pre = o.modifiers.new("Pre", "DECIMATE"); pre.ratio = 0.15; apply_modifiers(o)      # quadriflow is slow on 145k
with C.temp_override(**ov(o)):
    r = bpy.ops.object.quadriflow_remesh(mode='FACES', target_faces=1900, use_mesh_symmetry=False, seed=0)
print("quadriflow", r)
sw = o.modifiers.new("Fit", "SHRINKWRAP"); sw.target = px; sw.wrap_method = 'NEAREST_SURFACEPOINT'
apply_modifiers(o)
lp = o.modifiers.new("Relax", "LAPLACIANSMOOTH"); lp.iterations = 3; lp.lambda_factor = 0.4; apply_modifiers(o)
o.data.shade_smooth()
with selected([o], o, edit=True):
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.mesh.quads_convert_to_tris(quad_method='BEAUTY', ngon_method='BEAUTY')
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.0, area_weight=1.0, scale_to_bounds=False)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=8 / 1024)
hi.hide_set(True)
c0 = Vector((0, 0, 1.10)); print("tris", len(o.data.polygons), "inverted", sum(1 for p in o.data.polygons if p.normal.dot(p.center - c0) < 0))

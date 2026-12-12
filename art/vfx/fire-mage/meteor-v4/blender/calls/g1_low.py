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
col = collection("06 - Game")
hi = D.objects["Meteor_Hi"]
for nm in ("FM_MeteorV4_Shell", "FM_MeteorV4_Core"):
    o = D.objects.get(nm)
    if o: D.objects.remove(o)
def dup(name):
    o = hi.copy(); o.data = hi.data.copy(); o.name = o.data.name = name; o.modifiers.clear(); col.objects.link(o)
    for a in [a.name for a in o.data.attributes if a.name in ("crack", "near", "bleed")]:
        o.data.attributes.remove(o.data.attributes[a])
    return o
shell = dup("FM_MeteorV4_Shell")
tris = sum(len(p.vertices) - 2 for p in shell.data.polygons)
d = shell.modifiers.new("Dec", "DECIMATE"); d.decimate_type = 'COLLAPSE'; d.ratio = 3850 / tris; d.use_collapse_triangulate = True
apply_modifiers(shell)
shell.data.shade_smooth()
core = dup("FM_MeteorV4_Core")
d = core.modifiers.new("Dec", "DECIMATE"); d.decimate_type = 'COLLAPSE'; d.ratio = 700 / tris; d.use_collapse_triangulate = True
apply_modifiers(core)
bm = bmesh.new(); bm.from_mesh(core.data); bm.normal_update()
for v in bm.verts: v.co -= v.normal * 0.055          # core sits at the fissure floor: visible only through the cut cracks
bm.to_mesh(core.data); bm.free(); core.data.shade_smooth()
core.data.materials.clear(); core.data.materials.append(material("MagmaCore", color=(1.0, 0.45, 0.08), emission=(1.0, 0.45, 0.08)))
# UVs: smart project (bake-only maps, game-ready.md section 3), 1024 / 8 px
with selected([shell], shell, edit=True):
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, scale_to_bounds=False)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=8 / 1024)
hi.hide_set(True)
print("shell tris", sum(len(p.vertices) - 2 for p in shell.data.polygons), "core tris", sum(len(p.vertices) - 2 for p in core.data.polygons))

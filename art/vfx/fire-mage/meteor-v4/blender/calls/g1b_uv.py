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
# UV round 2: the first smart project cut the decimated shell into hundreds of slivers (poor texel use, many seams).
# Bigger islands: angle limit 85, then pack. Measured: island count before/after.
sh = D.objects["FM_MeteorV4_Shell"]
with selected([sh], sh, edit=True):
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(85), island_margin=0.0, area_weight=1.0, scale_to_bounds=False)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=8 / 1024)
bm = bmesh.new(); bm.from_mesh(sh.data); uv = bm.loops.layers.uv.active
# count islands by UV-connected faces
seen = set(); islands = 0
for f in bm.faces:
    if f.index in seen: continue
    islands += 1; stack = [f]; seen.add(f.index)
    while stack:
        g = stack.pop()
        for e in g.edges:
            for h in e.link_faces:
                if h.index in seen: continue
                la = [l for l in g.loops if l.edge == e][0]; lb = [l for l in h.loops if l.edge == e][0]
                if (la[uv].uv - lb.link_loop_next[uv].uv).length < 1e-5 and (la.link_loop_next[uv].uv - lb[uv].uv).length < 1e-5:
                    seen.add(h.index); stack.append(h)
bm.free(); print("uv islands", islands)

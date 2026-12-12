# V4 meteor: own file. Save the open V3 file under the new name FIRST (V3 file on disk stays untouched), then clear it.
bpy.ops.wm.save_as_mainfile(filepath=r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor-v4\meteor_v4.blend", copy=False)
sc = D.scenes.new("MeteorV4")
C.window.scene = sc
for s in [s for s in D.scenes if s.name != "MeteorV4"]:
    D.scenes.remove(s)
for o in list(D.objects):
    if not o.users_scene:
        D.objects.remove(o)
for blk in (D.meshes, D.materials, D.images, D.collections):
    for b in list(blk):
        if b.users == 0:
            blk.remove(b)
sc.unit_settings.system = 'METRIC'
for n in ("00 - References", "01 - Landmarks", "03 - Body", "04 - Detail", "05 - Stage", "06 - Game"):
    col = D.collections.new(n); sc.collection.children.link(col)
bpy.ops.wm.save_mainfile()
print(D.filepath, [s.name for s in D.scenes], len(D.objects))

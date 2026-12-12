# new scene for the meteor, saved as its own file (the tsunami file on disk stays untouched)
sc = D.scenes.new("Meteor")
C.window.scene = sc
for s in [s for s in D.scenes if s.name != "Meteor"]:
    D.scenes.remove(s)
sc.unit_settings.system = 'METRIC'
for n in ("01 - Landmarks", "03 - Body", "04 - Detail", "05 - Stage"):
    col = D.collections.new(n); sc.collection.children.link(col)
bpy.ops.wm.save_as_mainfile(filepath=r"C:\Orel claude\creative-work\fire-mage\3d-fx\meteor\meteor.blend")
print(D.filepath, [s.name for s in D.scenes])

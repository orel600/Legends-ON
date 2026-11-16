# W2 serpent: the Tripo job (fa8a0219) returned a plain grey texture (generation defect; no retries allowed).
# Free fix: replace the texture with a palette coloured by geometry, matching the approved concept (c07_serpent):
#   teal body, tan belly (faces pointing down, plus the front of the raised neck), brown rattle (tail-tip lumps).
# Usage: after process_tripo.run(..., export=False) (serpent already cleaned, scaled and facing -Y):
#   k = recolor(ob, creature_kit); obj, info = k.finish(BODY_SIZE, 'feet'); creature_kit.export_fbx([obj], path, k.img)
import bpy
from mathutils import Vector

PAL = {'teal': (0.03, 0.17, 0.19), 'tan': (0.55, 0.42, 0.25), 'brown': (0.10, 0.06, 0.04)}


def classify(me):
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)        # Tripo + decimate: inconsistent face normals
    bm.to_mesh(me); bm.free(); me.update()
    vs = [v.co for v in me.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    size = hi - lo
    keys = []
    for p in me.polygons:
        c = p.center; n = p.normal
        ry, rz = (c.y - lo.y) / size.y, (c.z - lo.z) / size.z
        if ry > 0.80 and rz > 0.25:                       # rattle: raised tail tip at the back
            keys.append('brown')
        elif n.z < -0.35 or (rz > 0.35 and n.y < -0.55):  # underside, or the front of the raised neck
            keys.append('tan')
        else:
            keys.append('teal')
    # smooth the labels: each face takes the majority of itself + its edge neighbours (2 passes)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    for _ in range(2):
        new = []
        for f in bm.faces:
            votes = [keys[f.index]] + [keys[g.index] for e in f.edges for g in e.link_faces if g is not f]
            new.append(max(set(votes), key=votes.count))
        keys = new
    bm.free()
    return keys


def recolor(ob, kitmod):
    keys = classify(ob.data)
    k = kitmod.Kit(ob.name, PAL)
    k.bm.from_mesh(ob.data)
    k.bm.faces.ensure_lookup_table()
    for f, key in zip(k.bm.faces, keys):
        f.material_index = k.keys.index(key)
    bpy.data.objects.remove(ob)
    k.counts = {key: keys.count(key) for key in PAL}
    return k

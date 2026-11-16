# Static tank assembly (run inside char_tank_static.blend). Places the two weapons on the TankBody's shoulders in a
# carry pose and rebuilds the chain between their grip rings. Weapon mesh = TankWeapon (from char_tank_weapons.blend,
# built by build_tank_weapons.py). The body is the Tripo mesh (task 10f15662), normalised to 5.75 studs, feet at the
# origin, facing -Y. The A-pose body has its arms down, so the hands do not hold the grips: the rods rest on the
# shoulder pads, grips in front of the chest, balls behind/above the shoulders (as in the approved reference).
import os
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ST = 0.28
ROD_DIR = Vector((0.33, 0.60, 0.73))     # right weapon, grip -> ball: outward, back, up (left = mirrored in x)
GRIP_X, GRIP_Y = 0.25, -0.28             # grip centres (m), in front of the chest
SAG = 0.9 * ST
HERE = os.path.dirname(bpy.data.filepath)


def run():
    body = bpy.data.objects['TankBody']
    bm = bmesh.new(); bm.from_mesh(body.data); bv = BVHTree.FromBMesh(bm); bm.free()
    ns = {'__name__': 'lib'}
    exec(open(os.path.join(HERE, 'build_tank_weapons.py'), encoding='utf-8').read().replace('N_LINKS = build()', ''), ns)
    wme = bpy.data.meshes['TankWeapon']
    d0 = ROD_DIR.normalized(); out = {}
    for side, sx in (('R', 1), ('L', -1)):
        d = Vector((d0.x * sx, d0.y, d0.z))
        G = Vector((GRIP_X * sx, GRIP_Y, 0))
        # rest the rod on the shoulder pad: find the pad top under the rod and lift the whole weapon onto it
        best = None
        for k in range(40):
            t = 0.1 + k * 0.02
            p = Vector((G.x + d.x * t, G.y + d.y * t, 3.0))
            h = bv.ray_cast(p, Vector((0, 0, -1)))
            if h[0] is not None:
                need = h[0].z + 0.5 * ns['ROD'] * ST + 0.006 - d.z * t      # grip z so the rod clears this point
                best = need if best is None else max(best, need)
        G.z = best
        z = d; x = (Vector((sx, 0, 0)) - z * z.dot(Vector((sx, 0, 0)))).normalized(); y = z.cross(x)
        ob = bpy.data.objects.get(f'TankWeapon{side}') or bpy.data.objects.new(f'TankWeapon{side}', wme)
        if ob.name not in bpy.context.scene.collection.objects:
            bpy.context.scene.collection.objects.link(ob)
        ob.matrix_world = Matrix.Translation(G) @ Matrix((x, y, z)).transposed().to_4x4()
        out[side] = G - d * ((ns['GRIP_LEN'] / 2 + ns['RING_R'] - ns['RING_r'] * 0.5) * ST)
    span = (out['R'] - out['L']).length
    cme, n = ns['chain_mesh']('TankChain', span=span, sag=SAG)
    ch = bpy.data.objects.get('TankChain') or bpy.data.objects.new('TankChain', cme)
    old = ch.data; ch.data = cme
    if old is not cme and old.users == 0:
        bpy.data.meshes.remove(old)
    if ch.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(ch)
    ch.location = (out['R'] + out['L']) / 2
    return {'span_studs': round(span / ST, 2), 'links': n, 'grip_z': round(G.z, 3)}


RESULT = run()

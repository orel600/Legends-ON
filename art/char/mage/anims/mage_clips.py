# Mage basic-attack clips (MAX 2.12.2026): the default "StaffShock" combo, two 90-degree staff SWEEPS at close range.
# Authored on the in-game mage rig (assets/char/mage/char_mage_rig.fbx, armature R15Rig, Blender front -Y, up +Z,
# character right -X). Reuses the warrior pipeline: exec anim_tools.py, warrior_clips.py and export_kfs.py first, then
# this file (it replaces CLIPS and points warrior's blade_to at the staff).
# Format (MAX 2.12): ONE Full clip per attack + WindupEnd / ActiveEnd (clip-local seconds) in splits.json.
# Phase times = BOB's resolved list (src/shared/Kits/Mage.luau over MageKitConfig, pick "StaffShock"):
#   MageCombo1 0.20 / 0.10 / 0.20,  MageCombo2 0.20 / 0.10 / 0.20   (windup / active / recovery; BOB placeholders)
# She is NOT slowed while casting, so the clips are UPPER BODY ONLY: the walk / idle plays under them.
# The Crystal Staff rides the RightHand bone (ModelSwapConfig: Hand RightHand, rigged grip = RightGrip * (90, 0, 0),
# i.e. upright along the hanging arm at rest; CrystalStaffConfig Scale 0.8 = 4.5 studs, -1.68 .. +2.82 from the grip).
# 'blade' (warrior pose model) = the staff's crystal-end direction: the forearm rolls and the wrist bends for it.
import json
import os

from mathutils import Matrix, Vector

STAFF = 'StaffProxy'
# BOB fix/mage-staff-grip @55c77ea: RigGripRotationDegrees (-44.59, -90, 0). QUINN measured the crystal axis at rest
# (test/doorway-kite @cc1cf96): body space (-0.04, +0.79, -0.61) = up and forward -> Blender (x,y,z) = (0.04, -0.61, 0.79).
CRYSTAL_REST = Vector((0.04, -0.61, 0.79)).normalized()
GRIP = Vector((-1.429, -0.143, -0.247))   # RightGrip attachment (RootPart space, Roblox (1.429, -0.247, -0.143))


def staff_proxy():
    """upright staff at the rest grip, parented to the RightHand bone (preview only, not exported)"""
    if STAFF in bpy.data.objects:
        return bpy.data.objects[STAFF]
    import bmesh
    bm = bmesh.new()

    def box(c, s):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r['verts']:
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) + Vector(c)
    box((0, 0, 0.57), (0.16, 0.16, 4.5))          # shaft -1.68 .. +2.82
    box((0, 0, 2.1), (0.5, 0.5, 0.7))             # crystal (CrystalHeight 2.62 * 0.8)
    me = bpy.data.meshes.new(STAFF); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(STAFF, me); bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new('StaffProxyMat'); mat.diffuse_color = (0.45, 0.75, 1.0, 1); me.materials.append(mat)
    a = arm(); pose = snapshot(); reset_pose()
    rest = Matrix.Translation(GRIP) @ Vector((0, 0, 1)).rotation_difference(CRYSTAL_REST).to_matrix().to_4x4()
    ob.parent = a; ob.parent_type = 'BONE'; ob.parent_bone = 'RightHand'; ob.matrix_world = rest
    upd(); apply(pose)
    return ob


def blade_dir():          # warrior_clips' blade term now steers the staff (crystal end)
    upd(); return (bpy.data.objects[STAFF].matrix_world.to_3x3() @ Vector((0, 0, 1))).normalized()


UPPER = ('UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand')

# SECOND PASS (2.12, new grip): the crystal now sits up and forward out of the fist, so the sweeps are FLAT SIDE ARCS
# at chest-to-head height: the crystal swings out to one side, across the front, to the other side; the forearm leads
# and the wrist turns the staff (wmax 70). Upper body only (she keeps walking).

# ------------------------------------------------------------------ Staff Shock 1: forehand sweep, right -> left
SWEEP1 = [
    (0.00, P()),
    (0.20, P(chest=-36, lean=-3, head=18, wmax=70,
             rua=(-0.80, -0.20, -0.56), rla=(-0.75, -0.62, 0.22), blade=(-0.85, 0.30, 0.42),
             lua=(0.45, -0.75, -0.30), lla=(0.10, -0.85, 0.50)), 'lin'),
    (0.25, P(chest=-4, lean=3, head=0, wmax=70,
             rua=(-0.30, -0.85, -0.43), rla=(0.05, -0.98, 0.20), blade=(-0.10, -0.80, 0.59),
             lua=(0.60, -0.40, -0.70), lla=(0.40, -0.40, -0.82)), 'lin'),
    (0.30, P(chest=30, lean=5, head=-16, wmax=70,
             rua=(0.25, -0.88, -0.40), rla=(0.70, -0.70, 0.12), blade=(0.85, -0.25, 0.46),
             lua=(0.55, 0.10, -0.83), lla=(0.40, 0.20, -0.89))),
    (0.38, P(chest=34, lean=4, head=-16, wmax=70,
             rua=(0.30, -0.80, -0.52), rla=(0.78, -0.50, -0.10), blade=(0.80, 0.20, 0.30),
             lua=(0.50, 0.05, -0.86), lla=(0.40, 0.10, -0.91))),
    (0.50, P()),
]

# ------------------------------------------------------------------ Staff Shock 2: backhand sweep, left -> right
SWEEP2 = [
    (0.00, P()),
    (0.20, P(chest=32, lean=-2, head=-14, wmax=70,
             rua=(0.35, -0.80, -0.48), rla=(0.80, -0.30, 0.52), blade=(0.85, 0.25, 0.46),
             lua=(0.50, 0.20, -0.84), lla=(0.30, -0.40, -0.86)), 'lin'),
    (0.25, P(chest=0, lean=3, head=0, wmax=70,
             rua=(-0.10, -0.88, -0.46), rla=(0.0, -0.98, 0.20), blade=(0.10, -0.80, 0.59),
             lua=(0.50, -0.30, -0.81), lla=(0.30, -0.50, -0.81)), 'lin'),
    (0.30, P(chest=-32, lean=5, head=16, wmax=70,
             rua=(-0.75, -0.50, -0.43), rla=(-0.80, -0.55, 0.20), blade=(-0.85, -0.25, 0.46),
             lua=(0.45, -0.70, -0.55), lla=(0.10, -0.85, 0.50))),
    (0.38, P(chest=-34, lean=4, head=16, wmax=70,
             rua=(-0.85, -0.30, -0.43), rla=(-0.85, -0.30, -0.10), blade=(-0.80, 0.20, 0.30),
             lua=(0.45, -0.65, -0.60), lla=(0.15, -0.80, 0.55))),
    (0.50, P()),
]

# name: keys; split = (WindupEnd, ActiveEnd); clip instance name = 'Mage_' + name (BOB's keys).
# Timings FINAL (DANA, docs/concept/kit-timings-final.md): 0.20 / 0.10 / 0.20.
CLIPS = {
    'Combo1': dict(keys=SWEEP1, split=(0.20, 0.30), bones=UPPER),
    'Combo2': dict(keys=SWEEP2, split=(0.20, 0.30), bones=UPPER),
}
for _s in CLIPS.values():   # build_action (warrior_clips) reads 'phases'; markers only, nothing depends on them
    _s['phases'] = None if _s['split'] is None else (_s['split'][0], _s['split'][1], _s['keys'][-1][0])


def export_mage(rest_path, out_dir):
    """one Full clip per action (markers StrikeStart / RecoverStart for authoring only) + splits.json"""
    rest = json.load(open(rest_path, encoding='utf-8')); os.makedirs(out_dir, exist_ok=True); splits = {}
    for name, spec in CLIPS.items():
        arm().animation_data.action = bpy.data.actions[name]
        keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
        n = round(clip_length(name) * FPS); nm = f'Mage_{name}'
        mk = () if spec['split'] is None else ((round(spec['split'][0] * FPS), 'StrikeStart'),
                                               (round(spec['split'][1] * FPS), 'RecoverStart'))
        xml = kfs_xml(nm, rest, range(0, n + 1), 0.0, keyed, loop=bool(spec.get('loop')), markers=mk)
        open(os.path.join(out_dir, nm + '.rbxmx'), 'w', encoding='utf-8').write(xml)
        splits[nm] = dict(Length=round(n / FPS, 4), Loop=bool(spec.get('loop')),
                          UpperBodyOnly=bool(spec.get('bones')))
        if spec['split']:
            splits[nm].update(WindupEnd=spec['split'][0], ActiveEnd=spec['split'][1])
    json.dump(splits, open(os.path.join(out_dir, 'splits.json'), 'w', encoding='utf-8'), indent=1)
    return splits

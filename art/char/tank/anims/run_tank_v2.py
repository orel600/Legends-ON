# Headless runner: builds, exports and proofs the Tank v2 clips (ARI 3.12.2026).
# "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P art/char/tank/anims/run_tank_v2.py -- <repo> <proof_out_dir>
# Output: art/char/tank/anims/kfs_v2/*.rbxmx (+ splits.json), proof strips in <proof_out_dir>, tank_anims_v2.blend.
import json
import os
import sys

import bpy
from mathutils import Vector

REPO, PROOF = sys.argv[sys.argv.index('--') + 1:][:2]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
A = REPO + '/art/char/'
for f in ('warrior/anims/anim_tools.py', 'warrior/anims/warrior_clips.py', 'warrior/anims/export_kfs.py',
          'tank/anims/tank_clips.py', 'tank/anims/tank_clips_v2.py'):
    exec(open(A + f, encoding='utf-8').read())
bpy.ops.import_scene.fbx(filepath=REPO + '/assets/char/tank/char_tank_rig.fbx')
make_rods(REPO)
REST.clear(); measure_rest()
ONLY = os.environ.get('TANK_ONLY', '').split(',') if os.environ.get('TANK_ONLY') else list(CLIPS)
built = {n: build_action(n)['frames'] for n in ONLY}

# ------------------------------------------------------------------ export: phase clips + Full, priorities, Hit markers
OUT = A + 'tank/anims/kfs_v2'
os.makedirs(OUT, exist_ok=True)
rest = json.load(open(A + 'tank/anims/rest_frames_TankRig.json', encoding='utf-8'))
splits, files = {}, []


def write(nm, frames, t0, keyed, loop=False, priority='Action', markers=()):
    p = os.path.join(OUT, nm + '.rbxmx')
    open(p, 'w', encoding='utf-8').write(kfs_xml(nm, rest, frames, t0, keyed, loop=loop, priority=priority, markers=markers))
    files.append(os.path.basename(p))


for name in ONLY:
    spec = CLIPS[name]; arm().animation_data.action = bpy.data.actions[name]
    keyed = [b for b in ANIM_BONES if not spec.get('bones') or b in spec['bones']]
    n = round(clip_length(name) * FPS); pr = spec.get('priority', 'Action')
    swings = [round(t * FPS) for t in spec.get('swings', ())]
    if spec.get('phases'):
        we, se, end = [round(t * FPS) for t in spec['phases']]
        for part, (f0, f1) in (('Windup', (0, we)), ('Strike', (we, se)), ('Recover', (se, end))):
            mk = [(f, 'Hit') for f in swings if f0 <= f < f1]
            if part == 'Strike':
                mk.append((f0, 'Hit'))
            write(f'Tank_{name}_{part}', range(f0, f1 + 1), f0 / FPS, keyed, priority=pr, markers=tuple(mk))
        mk = [(we, 'StrikeStart'), (se, 'RecoverStart'), (we, 'Hit')] + [(f, 'Hit') for f in swings]
        write(f'Tank_{name}_Full', range(0, n + 1), 0.0, keyed, priority=pr, markers=tuple(mk))
        splits[f'Tank_{name}'] = dict(Length=round(n / FPS, 4), WindupEnd=spec['phases'][0],
                                      ActiveEnd=spec['phases'][1], UpperBodyOnly=bool(spec.get('bones')),
                                      HitTimes=sorted([s / FPS for s in swings] + [spec['phases'][0]]))
    else:
        write(f'Tank_{name}', range(0, n + 1), 0.0, keyed, loop=bool(spec.get('loop')), priority=pr)
        splits[f'Tank_{name}'] = dict(Length=round(n / FPS, 4), Loop=bool(spec.get('loop')), Priority=pr,
                                      UpperBodyOnly=bool(spec.get('bones')))
json.dump(splits, open(os.path.join(OUT, 'splits.json'), 'w', encoding='utf-8'), indent=1)
checks = {n: roundtrip_check(rest, n, round(clip_length(n) * FPS * 0.5)) for n in ONLY}

# ------------------------------------------------------------------ proof strips: the approved rods + the chain
cu = bpy.data.curves.get('ChainProof') or bpy.data.curves.new('ChainProof', 'CURVE')
cu.dimensions = '3D'; cu.bevel_depth = 0.07; cu.bevel_resolution = 1
if not cu.splines:
    cu.splines.new('POLY').points.add(15)
ch = bpy.data.objects.get('ChainProof') or bpy.data.objects.new('ChainProof', cu)
if ch.name not in bpy.context.scene.collection.objects:
    bpy.context.scene.collection.objects.link(ch)
cm = bpy.data.materials.new('ChainIron'); cm.diffuse_color = (0.35, 0.35, 0.38, 1); cu.materials.append(cm)


def chain_update():
    a, b = ring_pos('R'), ring_pos('L'); d = (b - a).length
    sag = 0.0 if d >= CHAIN_LEN else ((3 * d * (CHAIN_LEN - d) / 8) ** 0.5)   # parabola of arc length ~CHAIN_LEN
    pts = cu.splines[0].points
    for i, p in enumerate(pts):
        t = i / (len(pts) - 1); q = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t)))
        p.co = (q.x, q.y, q.z, 1)


sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'
sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
sc.display.shading.background_type = 'VIEWPORT'; sc.display.shading.background_color = (0.84, 0.84, 0.86)
sc.render.resolution_x = sc.render.resolution_y = 360
sc.view_settings.view_transform = 'Standard'
camd = bpy.data.cameras.new('StripCam'); camd.lens = 50
c = bpy.data.objects.new('StripCam', camd); sc.collection.objects.link(c); sc.camera = c
target = Vector((0, 0, 2.6))
strips = []
for n in ONLY:
    arm().animation_data.action = bpy.data.actions[n]; paths = []
    times = sorted({k[0] for k in CLIPS[n]['keys']})
    for view, d in (('front', Vector((-0.8, -1.0, 0.25))), ('side', Vector((-1.0, 0.0, 0.12)))):
        c.location = target + d.normalized() * 19.0
        c.rotation_euler = (target - c.location).to_track_quat('-Z', 'Y').to_euler()
        for i, t in enumerate(times):
            sc.frame_set(round(t * FPS)); chain_update()
            sc.render.filepath = PROOF + '/frames/%s_%s_%02d.png' % (n, view, i)
            bpy.ops.render.render(write_still=True); paths.append(sc.render.filepath)
    strips.append(sheet(paths, PROOF + '/strip_%s.png' % n, len(times)))
bpy.ops.wm.save_as_mainfile(filepath=A + 'tank/anims/tank_anims_v2.blend', copy=True)
print('TANKV2 ' + json.dumps(dict(frames=built, roundtrip=checks, files=len(files), strips=strips)))

# Headless runner: builds and exports the Warrior v2 clips (ARI 3.12.2026).
# "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b assets_src/warrior/anims/warrior_anims_v2.blend -P assets_src/warrior/anims/run_v2.py
import os, json, bpy
ROOT = os.path.abspath(os.path.join(os.path.dirname(bpy.data.filepath), '..', '..', '..'))
V1 = os.path.join(ROOT, 'art', 'char', 'warrior', 'anims')
for f in ('anim_tools.py', 'warrior_clips.py', 'export_kfs.py'):
    exec(open(os.path.join(V1, f), encoding='utf-8').read())
exec(open(os.path.join(ROOT, 'assets_src', 'warrior', 'anims', 'warrior_clips_v2.py'), encoding='utf-8').read())

# per-clip priority (export_kfs writes 'Action' unless told otherwise)
_orig_kfs_xml = kfs_xml
def kfs_xml(name, rest, frames, t0, keyed, loop=False, priority='Action', markers=()):
    base = name.replace('Warrior_', '')
    for k, spec in CLIPS.items():
        if base == k or base.startswith(k + '_'):
            priority = spec.get('priority', priority)
    # the phase clips: a "Hit" marker at frame 0 of every *_Strike (Orel's decision 2)
    if name.endswith('_Strike'):
        markers = tuple(markers) + ((frames[0], 'Hit'),)
    return _orig_kfs_xml(name, rest, frames, t0, keyed, loop=loop, priority=priority, markers=markers)

out_dir = os.path.join(ROOT, 'art', 'char', 'warrior', 'anims', 'kfs')
rest = os.path.join(out_dir, 'rest_frames_SwordFighterRig.json')
if os.environ.get('V2_ONLY'):
    V2_NAMES = os.environ['V2_ONLY'].split(',')
report = {}
for n in V2_NAMES:
    report[n] = build_action(n)
files = export_all(rest, out_dir, V2_NAMES)
rj = json.load(open(rest, encoding='utf-8'))
checks = {n: roundtrip_check(rj, n, round(clip_length(n) * FPS * 0.5)) for n in V2_NAMES}
bpy.ops.wm.save_mainfile()
print('V2FILES', json.dumps(files))
print('V2CHECK', json.dumps(checks))

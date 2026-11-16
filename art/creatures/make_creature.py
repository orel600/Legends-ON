# Build + export one hand-built creature in a fresh, UNSAVED Blender session (path-clean FBX), then save its .blend.
# Usage inside Blender (via MCP): exec with CREATURE='w1_nuisance' (module build_<name>.py next to this file),
# ORIGIN='feet'|'centre'. Outputs: assets/creatures/<name>.fbx (+ _palette.png), art/creatures/<name>.blend.
import importlib.util
import os
import bpy

HERE = os.path.dirname(os.path.abspath(__file__)) if '__file__' in globals() else globals()['HERE']
ROOT = os.path.dirname(os.path.dirname(HERE))


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path); mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod); return mod


def run(creature, origin='feet'):
    kitmod = load(os.path.join(HERE, 'creature_kit.py'), 'creature_kit')
    mod = load(os.path.join(HERE, f'build_{creature}.py'), f'build_{creature}')
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    k = mod.build(kitmod.Kit)
    ob, info = k.finish(mod.BODY_SIZE, origin)
    out = os.path.join(ROOT, 'assets', 'creatures'); os.makedirs(out, exist_ok=True)
    kitmod.export_fbx([ob], os.path.join(out, f'{creature}.fbx'), k.img)
    for scr in bpy.data.screens:                     # no user paths in the saved UI state
        for ar in scr.areas:
            for sp in ar.spaces:
                if sp.type == 'FILE_BROWSER' and sp.params:
                    sp.params.directory = b'//' + b'_' * 300; sp.params.directory = b'//'; sp.params.filename = ''
    bpy.context.scene.render.filepath = '//' + '_' * 900; bpy.context.scene.render.filepath = '//renders/'
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, f'{creature}.blend'), compress=True)
    return info

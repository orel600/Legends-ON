# Build + export all role weapons (build_char_weapons.BUILDS) in fresh UNSAVED sessions: one path-clean FBX per
# weapon in assets/char/<role>/ (palette embedded), plus a proof render set. Then run fbx_strip_paths.py.
import importlib.util
import os
import bpy

ROOT = globals().get('ROOT', r'C:\Orel claude\roblox-game-ari-char-weapons')


def load(path, name):
    sp = importlib.util.spec_from_file_location(name, path); m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m); return m


def run(only=None):
    kit = load(os.path.join(ROOT, 'art', 'creatures', 'creature_kit.py'), 'creature_kit')
    rp = load(os.path.join(ROOT, 'art', 'creatures', 'render_proof.py'), 'render_proof')
    bw = load(os.path.join(ROOT, 'art', 'char', 'weapons', 'build_char_weapons.py'), 'build_char_weapons')
    out = {}
    for role, items in bw.BUILDS.items():
        for fname, fn in items:
            if only and fname not in only:
                continue
            bpy.ops.wm.read_homefile(use_empty=True)
            k, pivot = fn(kit.Kit)
            ob, info = k.finish(None, pivot)
            d = os.path.join(ROOT, 'assets', 'char', role); os.makedirs(d, exist_ok=True)
            kit.export_fbx([ob], os.path.join(d, fname + '.fbx'), k.img)
            rp.render(ob, os.path.join(ROOT, 'art', 'char', 'weapons', 'renders'), fname)
            out[fname] = info
    bpy.ops.wm.read_homefile(use_empty=True)
    return out

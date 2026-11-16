# Same-length replacement of absolute folder paths in Blender-exported binary FBX files (texture FileName /
# Filename / Url, which Blender writes as absolute paths of the .fbm folder next to the output even when the
# texture is embedded). Equal length keeps every FBX node offset valid. Export from an UNSAVED session so the
# NativeFile field is empty, then run:  python fbx_strip_paths.py <file.fbx> [...]
# Each file's own absolute folder (both slash styles) is replaced by a same-length run of '_' ending in a slash.
import os
import sys

for f in sys.argv[1:]:
    folder = os.path.dirname(os.path.abspath(f))
    d = open(f, 'rb').read()
    total = 0
    for pre in {(folder + '\\').encode(), (folder.replace('\\', '/') + '/').encode()}:
        new = b'_' * (len(pre) - 1) + pre[-1:]
        total += d.count(pre)
        d = d.replace(pre, new)
    open(f, 'wb').write(d)
    print(f, 'replaced', total, {k: d.count(k.encode()) for k in ('Orel claude', 'roblox-game-ari', 'orel6', 'Users', 'AppData')})

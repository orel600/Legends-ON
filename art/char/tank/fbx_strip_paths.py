# Same-length replacement of the absolute worktree prefix in Blender-exported binary FBX texture paths
# (FileName / Filename / Url of the embedded body texture). Equal length keeps every FBX node offset valid.
import sys

PRE = 'C:\\Orel claude\\roblox-game-ari-tank-back\\assets\\char\\tank\\'.encode()
NEW = b'_' * (len(PRE) - 1) + b'\\'
for f in sys.argv[1:]:
    d = open(f, 'rb').read()
    n = d.count(PRE)
    d = d.replace(PRE, NEW)
    open(f, 'wb').write(d)
    print(f, 'replaced', n, {k: d.count(k.encode()) for k in ('Orel claude', 'roblox-game-ari', 'orel6', 'Users', 'AppData')})

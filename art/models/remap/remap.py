import sys, struct, re, json
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbxm import *
remap = json.load(open(sys.argv[3]))['orelModels']['remap']
h, chunks = read(sys.argv[1])
counts = {}
for name, b in chunks:
    if name == b'INST':
        cid = struct.unpack('<I', b[:4])[0]; cname, i = rstr(b, 4); n = struct.unpack('<I', b[i+1:i+5])[0]
        counts[cid] = n
done = []; missing = []
def fix(uri):
    s = uri.decode()
    def sub(m):
        old = m.group(0)
        if old in remap:
            done.append(old); return remap[old]
        missing.append(old); return old
    return re.sub(r'(?<!\d)\d{8,}(?!\d)', sub, s).encode()
for c in chunks:
    name, b = c
    if name != b'PROP': continue
    cid = struct.unpack('<I', b[:4])[0]; pname, i = rstr(b, 4); t = b[i]; i += 1
    if t == 0x22:
        n = counts[cid]
        head = b[:i + 4*n]; j = i + 4*n
        k = struct.unpack('<I', b[j:j+4])[0]; j += 4
        out = bytearray(head) + struct.pack('<I', k)
        for _ in range(k):
            u, j = rstr(b, j); u2 = fix(u); out += struct.pack('<I', len(u2)) + u2
        out += b[j:]
        c[1] = bytes(out)
    elif t == 0x01:
        n = counts[cid]; out = bytearray(b[:i]); j = i
        for _ in range(n):
            u, j = rstr(b, j)
            u2 = fix(u) if re.match(rb'^(rbxassetid://|https?://)', u) else u
            out += struct.pack('<I', len(u2)) + u2
        out += b[j:]; c[1] = bytes(out)
write(sys.argv[2], h, chunks)
print(sys.argv[1], 'replaced', len(done), 'unmapped', sorted(set(missing)))

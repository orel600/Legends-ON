import struct, sys
def lz4_block(src, size):
    dst = bytearray(); i = 0
    while i < len(src):
        tok = src[i]; i += 1
        lit = tok >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1; lit += b
                if b != 255: break
        dst += src[i:i+lit]; i += lit
        if i >= len(src): break
        off = src[i] | (src[i+1] << 8); i += 2
        ml = tok & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1; ml += b
                if b != 255: break
        ml += 4
        start = len(dst) - off
        for k in range(ml): dst.append(dst[start + k])
    assert len(dst) == size, (len(dst), size)
    return bytes(dst)

def read(path):
    data = open(path, 'rb').read()
    header = data[:32]; i = 32; chunks = []
    while i < len(data):
        name = data[i:i+4]; clen, ulen, res = struct.unpack('<III', data[i+4:i+16]); i += 16
        if clen == 0:
            body = data[i:i+ulen]; i += ulen
        else:
            raw = data[i:i+clen]; i += clen
            assert raw[:4] != b'\x28\xb5\x2f\xfd', 'zstd'
            body = lz4_block(raw, ulen)
        chunks.append([name, body])
        if name == b'END\x00': break
    return header, chunks

def write(path, header, chunks):
    out = bytearray(header)
    for name, body in chunks:
        out += name + struct.pack('<III', 0, len(body), 0) + body
    open(path, 'wb').write(bytes(out))

def rstr(b, i):
    n = struct.unpack('<I', b[i:i+4])[0]; return b[i+4:i+4+n], i+4+n

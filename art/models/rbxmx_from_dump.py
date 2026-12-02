"""Route B of art/models/EXPORT_PLAN.md: turn read-only Studio dumps (art/models/dump_model.luau output, one JSON
per model) into one .rbxmx per group folder, ready for `rojo build` to pack as models/Orel_<Group>.rbxm.

Usage (repo root, standard-library Python):
  python art/models/rbxmx_from_dump.py <Group> <out.rbxmx> dump1.json [dump2.json ...]
The output's root is a Folder named <Group> holding every dumped model, so merge-place merges it into
ServerStorage.Models.<Group>. It refuses: unknown classes in a dump, unsupported value types, broken refs,
and any instance-count mismatch between the dump and what was written.
"""
import base64
import json
import struct
import sys
from xml.sax.saxutils import escape

# dump property name -> (xml type, xml name); anything not listed keeps its own name and dump type
RENAME = {
    'Size': ('Vector3', 'size'),
    'MeshSize': ('Vector3', 'InitialSize'),
    'WorldPivot': ('OptionalCoordinateFrame', 'WorldPivotData'),
    'MaterialVariant': ('string', 'MaterialVariantSerialized'),
    'MeshContent': ('Content', 'MeshId'),
    'TextureContent': ('Content', 'TextureID'),
    'ColorMapContent': ('Content', 'ColorMap'),
    'NormalMapContent': ('Content', 'NormalMap'),
    'MetalnessMapContent': ('Content', 'MetalnessMap'),
    'RoughnessMapContent': ('Content', 'RoughnessMap'),
    'Shape': ('token', 'shape'),
}
CONTENT_STRINGS = {'MeshId', 'TextureId', 'Texture'}   # string-typed in Luau, Content in the file


def fmt(x):
    return repr(float(x)) if isinstance(x, float) else str(x)


def cf_inner(v):
    tags = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    assert len(v) == 12, v
    return ''.join(f'<{t}>{fmt(x)}</{t}>' for t, x in zip(tags, v))


def _str(s):
    b = s.encode('utf-8')
    return struct.pack('<I', len(b)) + b


def attributes_b64(attrs, what):
    out = struct.pack('<I', len(attrs))
    for name, a in attrs.items():
        t, v = a['t'], a.get('v')
        out += _str(name)
        if t == 'boolean':
            out += b'\x03' + (b'\x01' if v else b'\x00')
        elif t == 'number':
            out += b'\x06' + struct.pack('<d', float(v))
        elif t == 'string':
            out += b'\x02' + _str(v)
        elif t == 'Vector3':
            out += b'\x11' + struct.pack('<3f', *v)
        elif t == 'Color3':
            out += b'\x0f' + struct.pack('<3f', *v)
        elif t == 'CFrame':
            # type 0x14: position (3 floats), rotation id 0 + 9 floats (full matrix)
            out += b'\x14' + struct.pack('<3f', *v[:3]) + b'\x00' + struct.pack('<9f', *v[3:])
        else:
            raise ValueError(f'{what}: attribute "{name}" has unsupported type {t}')
    return base64.b64encode(out).decode('ascii')


def prop_xml(cls, pname, val, refid, what):
    t = val['t']
    if t.startswith('unsupported'):
        raise ValueError(f'{what}.{pname}: {t}')
    xtype, xname = RENAME.get(pname, (None, pname))
    v = val.get('v')
    if t == 'CFrame' and xtype == 'OptionalCoordinateFrame':
        return f'<OptionalCoordinateFrame name="{xname}"><CFrame>{cf_inner(v)}</CFrame></OptionalCoordinateFrame>'
    if t == 'CFrame':
        return f'<{xtype or "CoordinateFrame"} name="{xname}">{cf_inner(v)}</{xtype or "CoordinateFrame"}>'
    if t == 'Vector3':
        return f'<Vector3 name="{xname}"><X>{fmt(v[0])}</X><Y>{fmt(v[1])}</Y><Z>{fmt(v[2])}</Z></Vector3>'
    if t == 'Color3':
        if pname == 'Color' and cls == 'BasePart':
            r, g, b = (max(0, min(255, round(c * 255))) for c in v)
            return f'<Color3uint8 name="Color3uint8">{0xFF000000 | r << 16 | g << 8 | b}</Color3uint8>'
        return f'<Color3 name="{xname}"><R>{fmt(v[0])}</R><G>{fmt(v[1])}</G><B>{fmt(v[2])}</B></Color3>'
    if t == 'Enum':
        return f'<token name="{xname}">{int(v)}</token>'
    if t == 'Ref':
        return f'<Ref name="{xname}">{refid(v) if v else "null"}</Ref>'
    if t == 'Content' or (t == 'string' and (xtype == 'Content' or pname in CONTENT_STRINGS)):
        return f'<Content name="{xname}">' + (f'<url>{escape(v)}</url>' if v else '<null></null>') + '</Content>'
    if t == 'boolean':
        return f'<bool name="{xname}">{"true" if v else "false"}</bool>'
    if t == 'number':
        return f'<float name="{xname}">{fmt(v)}</float>'
    if t == 'string':
        return f'<string name="{xname}">{escape(v)}</string>'
    raise ValueError(f'{what}.{pname}: unhandled type {t}')


def model_xml(dump, prefix):
    if dump.get('unknownClasses'):
        raise ValueError(f"{dump['path']}: classes without a property list: {dump['unknownClasses']}")
    items = dump['items']
    if len(items) != dump['count']:
        raise ValueError(f"{dump['path']}: dump has {len(items)} items, expected {dump['count']}")
    refid = lambda i: f'RBX{prefix}{i:08X}'
    kids = {}
    for it in items:
        kids.setdefault(it['parent'], []).append(it)

    def item(it):
        for key in ('props', 'attrs'):
            if isinstance(it[key], list):   # Luau's JSONEncode writes an empty table as []
                assert not it[key], it
                it[key] = {}
        what = f"{dump['path']}#{it['i']}"
        cls = it['class']
        base = 'BasePart' if 'CFrame' in it['props'] and 'Anchored' in it['props'] else cls
        parts = [f'<string name="Name">{escape(it["name"])}</string>']
        for pname, val in sorted(it['props'].items()):
            parts.append(prop_xml(base, pname, val, refid, what))
        if it['attrs']:
            parts.append(f'<BinaryString name="AttributesSerialize">{attributes_b64(it["attrs"], what)}</BinaryString>')
        if it['tags']:
            tb = base64.b64encode('\x00'.join(it['tags']).encode('utf-8')).decode('ascii')
            parts.append(f'<BinaryString name="Tags">{tb}</BinaryString>')
        inner = ''.join(item(k) for k in kids.get(it['i'], []))
        return (f'<Item class="{cls}" referent="{refid(it["i"])}"><Properties>{"".join(parts)}</Properties>'
                f'{inner}</Item>')

    roots = kids.get(0, [])
    assert len(roots) == 1, f"{dump['path']}: expected one root, got {len(roots)}"
    return item(roots[0]), len(items)


def main(group, out, paths):
    body, total = [], 0
    for n, p in enumerate(paths):
        dump = json.load(open(p, encoding='utf-8'))
        x, c = model_xml(dump, f'{n:04X}')
        body.append(x)
        total += c
        print(f'{dump["path"]}: {c} instances')
    xml = ('<roblox version="4"><Item class="Folder" referent="RBXROOT"><Properties>'
           f'<string name="Name">{escape(group)}</string></Properties>{"".join(body)}</Item></roblox>')
    written = xml.count('<Item ') - 1
    if written != total:
        raise ValueError(f'wrote {written} instances, dumps hold {total}')
    open(out, 'w', encoding='utf-8').write(xml)
    print(f'wrote {out}: Folder {group}, {len(paths)} models, {total} instances')


if __name__ == '__main__':
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3:])

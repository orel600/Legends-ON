"""Turn a model spec (JSON, written from read-only Studio inspect_instance data) into a .rbxmx model file.

Why: models imported and placed by hand live only in the open place; a rebuild without a saved place loses them.
A .rbxmx under assets/models/ is a file Rojo builds back into ServerStorage.Models on every build, like code.
The meshes themselves stay where the import put them (rbxassetid MeshIds on Orel's account): nothing is uploaded.

Usage (from the repo root):
    python art/models/rbxmx_from_spec.py art/models/specs/DeadTree.json        # one spec
    python art/models/rbxmx_from_spec.py art/models/specs/*.json               # several
Each spec names its output path relative to assets/models/ ("out"). See art/models/README.md for the format.
Standard library only.
"""
import base64
import json
import os
import struct
import sys
from xml.sax.saxutils import escape

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT_ROOT = os.environ.get('RBXMX_OUT_ROOT') or os.path.join(ROOT, 'assets', 'models')   # override only for tests

# Enum values as the place file stores them (token = the enum's Value).
MATERIAL = {
    'Plastic': 256, 'SmoothPlastic': 272, 'Neon': 288, 'Wood': 512, 'WoodPlanks': 528, 'Marble': 784, 'Basalt': 788,
    'Slate': 800, 'CrackedLava': 804, 'Concrete': 816, 'Limestone': 820, 'Granite': 832, 'Pavement': 836, 'Brick': 848,
    'Pebble': 864, 'Cobblestone': 880, 'Rock': 896, 'Sandstone': 912, 'CorrodedMetal': 1040, 'DiamondPlate': 1056,
    'Foil': 1072, 'Metal': 1088, 'Grass': 1280, 'LeafyGrass': 1284, 'Sand': 1296, 'Fabric': 1312, 'Snow': 1328,
    'Mud': 1344, 'Ground': 1360, 'Asphalt': 1376, 'Salt': 1392, 'Ice': 1536, 'Glacier': 1552, 'Glass': 1568,
    'ForceField': 1584,
}
ENUMS = {
    'Material': MATERIAL,
    'CollisionFidelity': {'Default': 0, 'Hull': 1, 'Box': 2, 'PreciseConvexDecomposition': 3},
    'RenderFidelity': {'Automatic': 0, 'Precise': 1, 'Performance': 2},
}

# Known properties: spec name -> (xml type, xml name). Anything else goes in "typed" with an explicit type.
KNOWN = {
    'MeshId': ('Content', 'MeshId'), 'TextureID': ('Content', 'TextureID'),
    'Size': ('Vector3', 'size'), 'MeshSize': ('Vector3', 'InitialSize'),
    'CFrame': ('CoordinateFrame', 'CFrame'), 'PivotOffset': ('CoordinateFrame', 'PivotOffset'),
    'WorldPivot': ('OptionalCoordinateFrame', 'WorldPivotData'),
    'Color': ('Color3uint8', 'Color3uint8'),
    'Material': ('token', 'Material'), 'CollisionFidelity': ('token', 'CollisionFidelity'),
    'RenderFidelity': ('token', 'RenderFidelity'), 'MaterialVariant': ('string', 'MaterialVariantSerialized'),
    'Anchored': ('bool', 'Anchored'), 'CanCollide': ('bool', 'CanCollide'), 'CanQuery': ('bool', 'CanQuery'),
    'CanTouch': ('bool', 'CanTouch'), 'CastShadow': ('bool', 'CastShadow'), 'Massless': ('bool', 'Massless'),
    'DoubleSided': ('bool', 'DoubleSided'), 'Locked': ('bool', 'Locked'), 'Visible': ('bool', 'Visible'),
    'Transparency': ('float', 'Transparency'), 'Reflectance': ('float', 'Reflectance'),
    'PrimaryPart': ('Ref', 'PrimaryPart'),
}
# MeshParts built from a file carry no physics data, so Box collision is the honest default (see README).
MESHPART_DEFAULTS = {'CollisionFidelity': 'Box'}


def nums(v, n, what):
    """accept a list of numbers or a comma/space separated string (as inspect_instance prints them)"""
    if isinstance(v, str):
        v = [float(x) for x in v.replace(',', ' ').split()]
    v = [float(x) for x in v]
    if len(v) != n:
        raise ValueError(f'{what}: expected {n} numbers, got {len(v)}')
    return v


def fmt(x):
    s = f'{x:.6f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def cframe_inner(v, what):
    c = nums(v, 12, what)
    keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    return ''.join(f'<{k}>{fmt(x)}</{k}>' for k, x in zip(keys, c))


def color_u32(v, what):
    """[r,g,b] 0-255 ints, or 0-1 floats if all <= 1 and any is fractional, or '#rrggbb'"""
    if isinstance(v, str) and v.startswith('#'):
        r, g, b = int(v[1:3], 16), int(v[3:5], 16), int(v[5:7], 16)
    else:
        c = nums(v, 3, what)
        if all(x <= 1 for x in c) and any(x != int(x) for x in c):
            c = [x * 255 for x in c]
        r, g, b = (int(round(x)) for x in c)
    return 0xFF000000 | (r << 16) | (g << 8) | b


def prop_xml(xtype, xname, value, what, refs):
    if xtype == 'string':
        return f'<string name="{xname}">{escape(str(value))}</string>'
    if xtype == 'bool':
        if not isinstance(value, bool):
            raise ValueError(f'{what}: expected true/false')
        return f'<bool name="{xname}">{"true" if value else "false"}</bool>'
    if xtype in ('float', 'double', 'int', 'int64'):
        return f'<{xtype} name="{xname}">{fmt(float(value)) if xtype in ("float", "double") else int(value)}</{xtype}>'
    if xtype == 'Content':
        if not value:
            return f'<Content name="{xname}"><null></null></Content>'
        v = str(value)
        if v.isdigit():
            v = 'rbxassetid://' + v
        return f'<Content name="{xname}"><url>{escape(v)}</url></Content>'
    if xtype == 'Vector3':
        x, y, z = nums(value, 3, what)
        return f'<Vector3 name="{xname}"><X>{fmt(x)}</X><Y>{fmt(y)}</Y><Z>{fmt(z)}</Z></Vector3>'
    if xtype == 'CoordinateFrame':
        return f'<CoordinateFrame name="{xname}">{cframe_inner(value, what)}</CoordinateFrame>'
    if xtype == 'OptionalCoordinateFrame':
        return f'<OptionalCoordinateFrame name="{xname}"><CFrame>{cframe_inner(value, what)}</CFrame></OptionalCoordinateFrame>'
    if xtype == 'Color3uint8':
        return f'<Color3uint8 name="{xname}">{color_u32(value, what)}</Color3uint8>'
    if xtype == 'token':
        if isinstance(value, str):
            table = ENUMS.get(xname, {})
            if value not in table:
                raise ValueError(f'{what}: unknown {xname} "{value}" (give the number instead)')
            value = table[value]
        return f'<token name="{xname}">{int(value)}</token>'
    if xtype == 'Ref':
        if value in (None, ''):
            return f'<Ref name="{xname}">null</Ref>'
        if value not in refs:
            raise ValueError(f'{what}: no descendant named "{value}" for {xname}')
        return f'<Ref name="{xname}">{refs[value]}</Ref>'
    raise ValueError(f'{what}: unsupported type {xtype}')


# ---- attributes (AttributesSerialize binary format) ----
def _str(s):
    b = s.encode('utf-8')
    return struct.pack('<I', len(b)) + b


def attributes_b64(attrs, what):
    out = struct.pack('<I', len(attrs))
    for name, v in attrs.items():
        out += _str(name)
        if isinstance(v, bool):
            out += b'\x03' + (b'\x01' if v else b'\x00')
        elif isinstance(v, (int, float)):
            out += b'\x06' + struct.pack('<d', float(v))
        elif isinstance(v, str):
            out += b'\x02' + _str(v)
        elif isinstance(v, dict) and v.get('type') == 'Vector3':
            out += b'\x11' + struct.pack('<3f', *nums(v['value'], 3, f'{what}.{name}'))
        elif isinstance(v, dict) and v.get('type') == 'Color3':
            c = nums(v['value'], 3, f'{what}.{name}')
            if any(x > 1 for x in c):
                c = [x / 255 for x in c]
            out += b'\x0f' + struct.pack('<3f', *c)
        else:
            raise ValueError(f'{what}: attribute "{name}" type not supported (bool, number, string, Vector3, Color3)')
    return base64.b64encode(out).decode('ascii')


# ---- tree ----
class Ids:
    n = 0

    @classmethod
    def next(cls):
        cls.n += 1
        return f'RBX{cls.n:032X}'


def item_xml(node, what):
    cls, name = node['class'], node['name']
    what = f'{what}/{name}'
    props = dict(MESHPART_DEFAULTS) if cls == 'MeshPart' else {}
    props.update(node.get('props', {}))
    refs = node.get('_refs', {})
    parts = [f'<string name="Name">{escape(name)}</string>']
    for k, v in props.items():
        if k not in KNOWN:
            raise ValueError(f'{what}: unknown property "{k}" (put it under "typed" with an explicit type)')
        xtype, xname = KNOWN[k]
        if k == 'PrimaryPart' and v and refs.get(v) is None:
            raise ValueError(f'{what}: PrimaryPart "{v}" not found or ambiguous (use a/b path)')
        parts.append(prop_xml(xtype, xname, v, f'{what}.{k}', refs))
    for k, tv in node.get('typed', {}).items():
        parts.append(prop_xml(tv['type'], k, tv['value'], f'{what}.{k}', refs))
    if node.get('attributes'):
        parts.append(f'<BinaryString name="AttributesSerialize">{attributes_b64(node["attributes"], what)}</BinaryString>')
    if node.get('tags'):
        tags = base64.b64encode('\0'.join(node['tags']).encode('utf-8')).decode('ascii')
        parts.append(f'<BinaryString name="Tags">{tags}</BinaryString>')
    kids = ''.join(item_xml(ch, what) for ch in node.get('children', []))
    return f'<Item class="{cls}" referent="{node["_ref"]}"><Properties>{"".join(parts)}</Properties>{kids}</Item>'


def build(spec):
    Ids.n = 0
    _assign(spec)
    set_names(spec)
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">'
            + item_xml(spec, '') + '</roblox>\n')


def _assign(node):
    node['_ref'] = Ids.next()
    for ch in node.get('children', []):
        _assign(ch)


def set_names(node):
    """Ref lookup tables per node, from the final referents: short Name (if unique) and a/b/c paths"""
    table = {}

    def walk(n, path):
        for ch in n.get('children', []):
            p = f'{path}/{ch["name"]}' if path else ch['name']
            table[p] = ch['_ref']
            table[ch['name']] = None if (ch['name'] in table and table[ch['name']] != ch['_ref']) else ch['_ref']
            walk(ch, p)
    walk(node, '')
    node['_refs'] = table
    for ch in node.get('children', []):
        set_names(ch)


def check(spec, path):
    for key in ('name', 'class', 'out'):
        if key not in spec:
            raise ValueError(f'{path}: missing "{key}"')
    stem = os.path.splitext(os.path.basename(spec['out']))[0]
    if stem != spec['name']:
        raise ValueError(f'{path}: out file name "{stem}" must equal the model name "{spec["name"]}" (Rojo names it by file)')
    if not spec['out'].endswith('.rbxmx') or os.path.isabs(spec['out']) or '..' in spec['out']:
        raise ValueError(f'{path}: "out" must be a relative .rbxmx path inside assets/models/')

    def walk(n, w):
        if n.get('class') == 'MeshPart' and not n.get('props', {}).get('MeshId'):
            raise ValueError(f'{w}/{n.get("name")}: MeshPart without MeshId')
        if n.get('class') == 'MeshPart' and not n.get('props', {}).get('MeshSize'):
            raise ValueError(f'{w}/{n.get("name")}: MeshPart without MeshSize (InitialSize); the mesh would scale wrong')
        for ch in n.get('children', []):
            walk(ch, f'{w}/{n.get("name")}')
    walk(spec, path)


def main(paths):
    for p in paths:
        spec = json.load(open(p, encoding='utf-8'))
        check(spec, p)
        xml = build(spec)
        out = os.path.join(OUT_ROOT, *spec['out'].split('/'))
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, 'w', encoding='utf-8', newline='\n').write(xml)
        print(f'{p} -> {os.path.relpath(out, ROOT)}')


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1:])

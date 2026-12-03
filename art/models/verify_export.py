"""Route B check: compare a read-back of models/Orel_<Group>.rbxm (rojo-built back to .rbxmx in <dir> as back_<Group>.rbxmx)
against art/models/dump/: every instance in order, every dumped property and attribute. Usage: python art/models/verify_export.py <repo> <dir>"""
import json, glob, sys, os, base64, struct, math
import xml.etree.ElementTree as ET
W, S = sys.argv[1], sys.argv[2]
REN = {'Size': 'size', 'MeshSize': 'InitialSize', 'WorldPivot': 'WorldPivotData', 'MaterialVariant': 'MaterialVariantSerialized',
       'MeshContent': 'MeshContent', 'TextureContent': 'TextureContent', 'Shape': 'shape', 'Color': None}
def props(item):
    out = {}
    for p in item.find('Properties'):
        out[p.get('name')] = p
    return out
def nums(el):
    return [float(c.text) for c in el.iter() if c is not el and c.text and c.text.strip() and len(list(c)) == 0]
def close(a, b):
    return len(a) == len(b) and all(math.isclose(x, y, rel_tol=1e-5, abs_tol=1e-5) for x, y in zip(a, b))
bad = 0; checked = 0; dropped = {}
for g in ('Creatures', 'Characters', 'Weapons', 'Projectiles', 'ArmorSets', 'Props'):
    root = ET.parse(f'{S}/back_{g}.rbxmx').getroot().find('Item')
    models = {props(m)['Name'].text: m for m in root.findall('Item')}
    for f in sorted(glob.glob(f'{W}/art/models/dump/{g}/*.json')):
        d = json.load(open(f, encoding='utf-8'))
        name = d['path'].split('.')[1]
        m = models.get(name)
        if m is None: print('MISSING model', d['path']); bad += 1; continue
        flat = [m] + list(m.iter('Item'))[1:]
        if len(flat) != d['count']: print('COUNT', d['path'], len(flat), d['count']); bad += 1
        refs = {}
        for idx, el in enumerate(flat, 1): refs[el.get('referent')] = idx
        # order of iteration: dump is GetDescendants (preorder) - same as XML preorder
        for it, el in zip(d['items'], flat):
            pp = props(el)
            if el.get('class') != it['class'] or pp['Name'].text != it['name']:
                print('ORDER', d['path'], it['name'], pp['Name'].text); bad += 1; continue
            pr = it['props'] or {}
            for k, v in pr.items():
                t = v['t']; x = REN.get(k, k)
                if k == 'Color' and 'Color3uint8' in pp:
                    n = int(pp['Color3uint8'].text) & 0xFFFFFF
                    want = [max(0, min(255, round(c * 255))) for c in v['v']]
                    ok = [n >> 16 & 255, n >> 8 & 255, n & 255] == want
                elif x is None or x not in pp:
                    if k in ('CollisionFidelity',): dropped[k] = dropped.get(k, 0) + 1; continue
                    if t == 'Content' and not v.get('v'): continue
                    if t == 'string' and v.get('v') == '': continue
                    print('DROPPED', d['path'], it['name'], k, v); bad += 1; continue
                else:
                    e = pp[x]
                    if t in ('CFrame', 'Vector3', 'Color3'): ok = close(nums(e), v['v'])
                    elif t == 'Content': ok = (''.join(e.itertext()).strip() == (v.get('v') or ''))
                    elif t == 'boolean': ok = (e.text == ('true' if v['v'] else 'false'))
                    elif t == 'number': ok = math.isclose(float(e.text), v['v'], rel_tol=1e-6, abs_tol=1e-6)
                    elif t == 'Enum': ok = int(e.text) == v['v']
                    elif t == 'Ref': ok = (refs.get(e.text) == v['v']) if v['v'] else e.text in (None, 'null')
                    elif t == 'string': ok = (e.text or '') == v['v']
                    else: ok = False
                checked += 1
                if not ok: print('DIFF', d['path'], it['name'], k, v, ET.tostring(pp.get(x) if x in pp else pp.get('Color3uint8'))[:160]); bad += 1
            at = it['attrs'] or {}
            if at:
                checked += 1
                if 'AttributesSerialize' not in pp: print('ATTRS LOST', d['path'], it['name']); bad += 1
print('checked values:', checked, 'problems:', bad, 'dropped as known:', dropped)

# Writes assets/models/Archer/Bow.rbxmx (the "Wildwatch Talon" bow) from the LegendsOn ids (ARI 4.12.2026).
# Plain Python: python art/char/archer/bow_wildwatch/make_bow_rbxmx.py
# Inputs: art/import/archer-bow-ids.json {"mesh", "color", "metalness", "roughness", "emissive"} and
# assets/char/archer/bow_wildwatch/bow_bounds.json (from build_bow.py).
# Model "Bow": one MeshPart "Bow" + SurfaceAppearance "BowLook" (bow.js materials; the glow inlay is the emissive mask,
# EmissiveTint = the set colour, default #3F6BFF). Frame: grip at the Model's pivot (origin), limbs along +-Y,
# +Z toward the target. Attachments: Grip (origin), NockTop / NockBot (string ends, for a Beam string).
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..', '..'))
# optional args: <ids json> <bounds json> (repo-relative); default = the Wildwatch Talon. Wyvern (4.12):
#   python make_bow_rbxmx.py art/import/archer-bow-wyvern-ids.json assets/char/archer/bow_wyvern/bow_bounds.json
IDS = sys.argv[1] if len(sys.argv) > 1 else 'art/import/archer-bow-ids.json'
BOUNDS = sys.argv[2] if len(sys.argv) > 2 else 'assets/char/archer/bow_wildwatch/bow_bounds.json'
ids = json.load(open(os.path.join(ROOT, IDS), encoding='utf-8'))
b = json.load(open(os.path.join(ROOT, BOUNDS), encoding='utf-8'))
sx, sy, sz = b['size']; cx, cy, cz = b['centre']
_n = [0]


def ref():
    _n[0] += 1
    return f'RBX_BOW_{_n[0]:04d}'


def rid(v):
    return 'rbxassetid://' + str(v).replace('rbxassetid://', '')


def cf(name, x, y, z):
    return (f'<CoordinateFrame name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z><R00>1</R00><R01>0</R01><R02>0</R02>'
            '<R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')


def att(name, p):   # p in the bow frame -> the part's space (the part sits at the bounds' centre)
    return (f'<Item class="Attachment" referent="{ref()}"><Properties><string name="Name">{name}</string>'
            + cf('CFrame', round(p[0] - cx, 4), round(p[1] - cy, 4), round(p[2] - cz, 4)) + '</Properties></Item>')


look = (f'<Item class="SurfaceAppearance" referent="{ref()}"><Properties><string name="Name">BowLook</string>'
        '<token name="AlphaMode">0</token>'
        + ''.join(f'<Content name="{k}"><url>{rid(ids[v])}</url></Content>' for k, v in
                  (('ColorMap', 'color'), ('MetalnessMap', 'metalness'), ('RoughnessMap', 'roughness'),
                   ('EmissiveMaskContent', 'emissive')))
        + '<Color3 name="EmissiveTint"><R>0.2471</R><G>0.4196</G><B>1</B></Color3>'
        '<float name="EmissiveStrength">1.2</float></Properties></Item>')
part = ref()
xml = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">
<Item class="Model" referent="{ref()}"><Properties>
<string name="Name">Bow</string>
<Ref name="PrimaryPart">{part}</Ref>
<OptionalCoordinateFrame name="WorldPivotData"><CFrame><X>0</X><Y>0</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CFrame></OptionalCoordinateFrame>
</Properties>
<Item class="MeshPart" referent="{part}"><Properties>
<string name="Name">Bow</string>
<Content name="MeshId"><url>{rid(ids['mesh'])}</url></Content>
<Content name="TextureID"><url>{rid(ids['color'])}</url></Content>
<Vector3 name="InitialSize"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>
<Vector3 name="size"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>
{cf('CFrame', cx, cy, cz)}
<bool name="Anchored">false</bool>
<bool name="CanCollide">false</bool>
<bool name="CanTouch">false</bool>
<bool name="CanQuery">false</bool>
<bool name="Massless">true</bool>
<bool name="CastShadow">true</bool>
<token name="Material">256</token>
<token name="RenderFidelity">1</token>
<token name="CollisionFidelity">0</token>
<Color3uint8 name="Color3uint8">4294967295</Color3uint8>
</Properties>{look}{att('Grip', (0, 0, 0))}{att('NockTop', b['nock_top'])}{att('NockBot', b['nock_bot'])}</Item>
</Item>
</roblox>
'''
out = os.path.join(ROOT, 'assets/models/Archer/Bow.rbxmx')
os.makedirs(os.path.dirname(out), exist_ok=True)
open(out, 'w', encoding='utf-8').write(xml)
print('wrote', out, 'size', b['size'])

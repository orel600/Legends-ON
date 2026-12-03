# Writes assets/models/Tank/Rod.rbxmx (ReplicatedStorage.Assets.Tank.Rod, cloned by KitVisuals for both rods) from
# the uploaded ids (ARI 3.12.2026). Plain Python, no Blender:  python art/char/tank/make_rod_rbxmx.py
# Inputs: art/import/tank-rod-ids.json {"mesh": <MeshId number>, "texture": <Image id number>} (LegendsOn uploads of
# assets/char/tank/char_tank_rod.fbx and char_tank_weapons_palette.png) and assets/char/tank/char_tank_rod_bounds.json.
# Model: one MeshPart "Rod" (the whole approved rod, 292 tris, palette texture), rod along +X (ring -X, ball +X).
# The Model's pivot (WorldPivot) is the rod's middle; the part's own centre is the mesh bounds' centre.
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
ids = json.load(open(os.path.join(ROOT, 'art/import/tank-rod-ids.json'), encoding='utf-8'))
b = json.load(open(os.path.join(ROOT, 'assets/char/tank/char_tank_rod_bounds.json'), encoding='utf-8'))
ids = {k: str(ids[k]).replace('rbxassetid://', '') for k in ('mesh', 'texture')}
sx, sy, sz = b['size']; cx, cy, cz = b['centre']


def cf(name, x, y, z):
    return (f'<CoordinateFrame name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z><R00>1</R00><R01>0</R01><R02>0</R02>'
            '<R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')


xml = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">
<Item class="Model" referent="RBX_ROD_MODEL"><Properties>
<string name="Name">Rod</string>
<Ref name="PrimaryPart">RBX_ROD_PART</Ref>
{cf('WorldPivotData', 0, 0, 0).replace('CoordinateFrame name="WorldPivotData"', 'OptionalCoordinateFrame name="WorldPivotData"><CFrame').replace('</CoordinateFrame>', '</CFrame></OptionalCoordinateFrame>')}
</Properties>
<Item class="MeshPart" referent="RBX_ROD_PART"><Properties>
<string name="Name">Rod</string>
<Content name="MeshId"><url>rbxassetid://{ids['mesh']}</url></Content>
<Content name="TextureID"><url>rbxassetid://{ids['texture']}</url></Content>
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
</Properties></Item>
</Item>
</roblox>
'''
out = os.path.join(ROOT, 'assets/models/Tank/Rod.rbxmx')
os.makedirs(os.path.dirname(out), exist_ok=True)
open(out, 'w', encoding='utf-8').write(xml)
print('wrote', out, 'size', b['size'])

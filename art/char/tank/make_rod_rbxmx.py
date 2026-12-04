# Writes the Tank look models from the uploaded ids (ARI 3.12.2026). Plain Python: python art/char/tank/make_rod_rbxmx.py
#   assets/models/Tank/Rod.rbxmx      ReplicatedStorage.Assets.Tank.Rod (KitVisuals clones it for both rods)
#   assets/models/Tank/BodyLook.rbxmx ReplicatedStorage.Assets.Tank.BodyLook (a SurfaceAppearance for the body MeshParts)
# Inputs: art/import/tank-rod-ids.json (mesh, texture), art/import/tank-look-ids.json (the look maps; without it the
# rod is the plain palette rod), assets/char/tank/char_tank_rod_bounds.json.
# Look (art/vfx/tank-preview-3d/LOOK_SPEC.md, the 3D preview page Orel chose):
#   rod: a SurfaceAppearance with the page's three materials (iron metal .9 rough .3, black grip metal .6 rough .35,
#        purple head metal .3 rough .4 with an emissive mask, tint #2A0A60), and the always-on head aura: a soft additive
#        glow on the ball (LightEmission 1, ~0.45 transparent, slow pulse), colour = the style colour (default B void).
#   body: SurfaceAppearance, colour map = the body texture, flat roughness 0.75, metalness 0.10. No Neon anywhere.
# Model: one MeshPart "Rod" (the whole approved rod, 292 tris), rod along +X (ring -X, ball +X); the Model's pivot is
# the rod's middle, the part's own centre is the mesh bounds' centre.
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))


def load(p):
    p = os.path.join(ROOT, p)
    return json.load(open(p, encoding='utf-8')) if os.path.exists(p) else None


def rid(v):
    return 'rbxassetid://' + str(v).replace('rbxassetid://', '')


ids = load('art/import/tank-rod-ids.json')
look = load('art/import/tank-look-ids.json') or {}
b = load('assets/char/tank/char_tank_rod_bounds.json')
sx, sy, sz = b['size']; cx, cy, cz = b['centre']
# The uploaded mesh's ball is at -X in Roblox (QUINN/BOB 3.12: the FBX X came in mirrored), so every rod-space X
# (the bounds' centre, the ball, the grip) is mirrored: ball -X, ring +X.
MX = -1
cx = MX * cx
STYLE = {'A': (255, 42, 16), 'B': (138, 43, 255), 'C': (255, 26, 46)}   # molten / void / blood runes (page PAL main)
AURA_STYLE = 'B'
_n = [0]


def ref():
    _n[0] += 1
    return f'RBX_TANK_{_n[0]:04d}'


def cf(name, x, y, z):
    return (f'<CoordinateFrame name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z><R00>1</R00><R01>0</R01><R02>0</R02>'
            '<R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')


def c3(name, rgb):
    r, g, bb = (v / 255 for v in rgb)
    return f'<Color3 name="{name}"><R>{r:.4f}</R><G>{g:.4f}</G><B>{bb:.4f}</B></Color3>'


def surface(name, maps, extra=''):
    props = ''.join(f'<Content name="{k}"><url>{rid(v)}</url></Content>' for k, v in maps.items() if v)
    return (f'<Item class="SurfaceAppearance" referent="{ref()}"><Properties><string name="Name">{name}</string>'
            f'<token name="AlphaMode">0</token>{props}{extra}</Properties></Item>')


def aura():
    r, g, bb = (v / 255 for v in STYLE[AURA_STYLE])
    col = f'0 {r:.4f} {g:.4f} {bb:.4f} 0 1 {r:.4f} {g:.4f} {bb:.4f} 0 '
    emitter = (f'<Item class="ParticleEmitter" referent="{ref()}"><Properties><string name="Name">HeadAura</string>'
               f'<Content name="Texture"><url>{rid(look["aura_glow"])}</url></Content>'
               f'<ColorSequence name="Color">{col}</ColorSequence>'
               '<NumberSequence name="Size">0 1.75 0 0.5 2.05 0 1 1.75 0 </NumberSequence>'
               '<NumberSequence name="Transparency">0 1 0 0.25 0.45 0 0.75 0.45 0 1 1 0 </NumberSequence>'
               '<NumberRange name="Lifetime">0.9 0.9 </NumberRange><float name="Rate">2.2</float>'
               '<NumberRange name="Speed">0 0 </NumberRange><NumberRange name="Rotation">0 0 </NumberRange>'
               '<NumberRange name="RotSpeed">0 0 </NumberRange><float name="LightEmission">1</float>'
               '<float name="LightInfluence">0</float><bool name="LockedToPart">true</bool>'
               '<float name="ZOffset">0.5</float><bool name="Enabled">true</bool>'
               '<float name="Brightness">1</float></Properties></Item>')
    # the ball centre, in the part's space (the part sits at the mesh bounds' centre)
    return (f'<Item class="Attachment" referent="{ref()}"><Properties><string name="Name">BallGlow</string>'
            + cf('CFrame', round(MX * b['ball_centre_x'] - cx, 4), 0, 0) + '</Properties>' + emitter + '</Item>')


# the grip-block centre (where the v2 clips put the fist; QUINN 4.12: at the ring the slam balls sank 0.54), in the
# part's space: the code's hand grip
RING_X = MX * b['grip_centre_x']
rod_children = (f'<Item class="Attachment" referent="{ref()}"><Properties><string name="Name">Grip</string>'
                + cf('CFrame', round(RING_X - cx, 4), 0, 0) + '</Properties></Item>')
if look:
    rod_children += surface('RodLook', {'ColorMap': look['rod_color'], 'MetalnessMap': look['rod_metalness'],
                                        'RoughnessMap': look['rod_roughness'],
                                        'EmissiveMaskContent': look['rod_emissive']},
                            c3('EmissiveTint', (42, 10, 96)) + '<float name="EmissiveStrength">1</float>')
    rod_children += aura()
part = ref()
rod = f'''<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">
<Item class="Model" referent="{ref()}"><Properties>
<string name="Name">Rod</string>
<Ref name="PrimaryPart">{part}</Ref>
<OptionalCoordinateFrame name="WorldPivotData"><CFrame><X>0</X><Y>0</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CFrame></OptionalCoordinateFrame>
</Properties>
<Item class="MeshPart" referent="{part}"><Properties>
<string name="Name">Rod</string>
<Content name="MeshId"><url>{rid(ids['mesh'])}</url></Content>
<Content name="TextureID"><url>{rid(ids['texture'])}</url></Content>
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
</Properties>{rod_children}</Item>
</Item>
</roblox>
'''
os.makedirs(os.path.join(ROOT, 'assets/models/Tank'), exist_ok=True)
open(os.path.join(ROOT, 'assets/models/Tank/Rod.rbxmx'), 'w', encoding='utf-8').write(rod)
print('wrote Rod.rbxmx', 'with look' if look else 'plain', 'size', b['size'])
if look:
    body = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
            + surface('BodyLook', {'ColorMap': look['body_color'], 'MetalnessMap': look['body_metalness'],
                                   'RoughnessMap': look['body_roughness']}) + '\n</roblox>\n')
    open(os.path.join(ROOT, 'assets/models/Tank/BodyLook.rbxmx'), 'w', encoding='utf-8').write(body)
    print('wrote BodyLook.rbxmx')

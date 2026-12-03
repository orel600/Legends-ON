"""Mage wall VFX (ARI, 2.12.2026): writes assets/vfx/MageWallFX.model.json, a Rojo model (Folder) with two
sub-folders, Fire and Cold, each holding 3 ParticleEmitters to PARENT TO THE WALL PART (MageService's MageWall_<name>).
Usage: python art/vfx/mage_wall/make_wall_fx.py

Scales with the part, by design (DANA signed Thickness 2 / Height 6 in b6d1fb9, but nothing here bakes them):
- every emitter is Shape = Box, ShapeStyle = Volume: a ParticleEmitter parented to a Part emits from that part's own
  box, so a longer / taller / thicker wall is filled automatically;
- Rate is authored for the signed 12 x 6 face. Attribute RatePerArea = Rate / 72: the attach code sets
  Rate = RatePerArea * Size.X * Size.Y (a wall twice as long gets twice the particles, same density);
- particle sizes are absolute studs (a flame is a flame), lifetimes fit inside Height 6 at the authored speeds.
Phone rule (docs/tech/ai-weapon-vfx-workflow.md): 3 emitters per wall, ~110 particles/s at 12 x 6, lifetimes <= 1.4 s.
Textures: only ids already in the game (CombatKit: Haze 4510290214, Embers 12156297119, Sparks 15947089313) and the
client's built-in fire sprite - nothing to upload.
Other attributes: EmitOnSpawn = a burst (Emit(n)) when the wall appears; the wall part itself stays MageService's
Neon box (Transparency 0.55) underneath.
"""
import json
import os
import sys

HAZE, EMBERS, SPARKS = 'rbxassetid://4510290214', 'rbxassetid://12156297119', 'rbxassetid://15947089313'
FIRE_SPRITE = 'rbxasset://textures/particles/fire_main.dds'
FACE = 12 * 6   # the signed face (Length x Height), studs^2


def ns(*pts):
    return {'NumberSequence': {'keypoints': [{'time': t, 'value': v, 'envelope': e} for t, v, e in pts]}}


def cs(*pts):
    return {'ColorSequence': {'keypoints': [{'time': t, 'color': [r / 255, g / 255, b / 255]} for t, (r, g, b) in pts]}}


def emitter(name, texture, rate, life, speed, size, transp, color, light_emission=1.0, accel=(0, 0, 0), drag=0.0,
            rot=(0, 360), rotspeed=(-30, 30), spread=(10, 10), direction=1, burst=0, z=0.0, light_influence=0.0):
    return {
        'name': name, 'className': 'ParticleEmitter',
        'properties': {
            'Enabled': True, 'Texture': texture, 'Color': color, 'Size': size, 'Transparency': transp,
            'Squash': ns((0, 0, 0), (1, 0, 0)),
            'LightEmission': light_emission, 'LightInfluence': light_influence, 'Brightness': 1.0, 'ZOffset': z,
            'Lifetime': {'NumberRange': list(life)}, 'Rate': float(rate), 'Speed': {'NumberRange': list(speed)},
            'SpreadAngle': {'Vector2': list(spread)}, 'Rotation': {'NumberRange': list(rot)},
            'RotSpeed': {'NumberRange': list(rotspeed)}, 'Orientation': {'Enum': 0},
            'EmissionDirection': {'Enum': direction},                       # NormalId: 1 Top, 4 Bottom
            'Shape': {'Enum': 0}, 'ShapeInOut': {'Enum': 0}, 'ShapeStyle': {'Enum': 0}, 'ShapePartial': 1.0,
            'Acceleration': {'Vector3': list(accel)}, 'Drag': drag, 'VelocityInheritance': 0.0, 'LockedToPart': False,
            'WindAffectsDrag': False, 'TimeScale': 1.0,
        },
        'attributes': {'RatePerArea': round(rate / FACE, 4), 'EmitOnSpawn': burst,
                       'Source': 'ARI make_wall_fx.py 2.12.2026'},
    }


FIRE = [
    # tongues of flame rising through the whole wall, yellow-white at the root, orange, then red smoke-dark
    emitter('WallFlames', FIRE_SPRITE, rate=60, life=(0.7, 1.1), speed=(3.5, 5.5),
            size=ns((0, 1.3, 0.3), (0.5, 1.7, 0.3), (1, 0.4, 0.1)),
            transp=ns((0, 0.35, 0), (0.15, 0.05, 0), (0.8, 0.6, 0), (1, 1, 0)),
            color=cs((0, (255, 230, 150)), (0.35, (255, 140, 40)), (1, (180, 40, 20))),
            accel=(0, 2, 0), drag=0.5, burst=40),
    emitter('WallEmbers', EMBERS, rate=30, life=(0.9, 1.4), speed=(4, 8),
            size=ns((0, 0.25, 0.1), (1, 0.05, 0)),
            transp=ns((0, 0, 0), (0.8, 0.2, 0), (1, 1, 0)),
            color=cs((0, (255, 220, 120)), (1, (255, 90, 30))),
            accel=(0, 3, 0), spread=(25, 25), rotspeed=(-180, 180), burst=25),
    emitter('WallHeat', HAZE, rate=18, life=(1.0, 1.4), speed=(2, 3),
            size=ns((0, 2.2, 0.4), (1, 3.4, 0.4)),
            transp=ns((0, 1, 0), (0.25, 0.75, 0), (1, 1, 0)),
            color=cs((0, (90, 40, 25)), (1, (40, 30, 30))), light_emission=0.0, light_influence=1.0, z=-0.5),
]

COLD = [
    # a slow churning frost mist filling the wall, glints of ice, and fine snow drifting down off it
    emitter('WallFrost', HAZE, rate=40, life=(1.0, 1.4), speed=(0.6, 1.4),
            size=ns((0, 2.0, 0.4), (1, 3.0, 0.4)),
            transp=ns((0, 1, 0), (0.25, 0.3, 0), (0.75, 0.4, 0), (1, 1, 0)),           # Studio look 2.12: denser
            color=cs((0, (235, 248, 255)), (1, (170, 215, 255))), light_emission=0.6, rotspeed=(-15, 15),
            spread=(40, 40), burst=30),
    emitter('WallGlints', SPARKS, rate=40, life=(0.4, 0.8), speed=(0, 0.5),
            size=ns((0, 0.0, 0), (0.3, 0.75, 0.2), (1, 0.0, 0)),                     # Studio look 2.12: bigger
            transp=ns((0, 0, 0), (1, 0.3, 0)),
            color=cs((0, (230, 250, 255)), (1, (150, 210, 255))), rotspeed=(-90, 90), burst=20),
    emitter('WallSnow', EMBERS, rate=30, life=(1.0, 1.4), speed=(0.5, 1.5),
            size=ns((0, 0.26, 0.05), (1, 0.18, 0.05)),
            transp=ns((0, 0.1, 0), (0.85, 0.3, 0), (1, 1, 0)),
            color=cs((0, (240, 250, 255)), (1, (200, 230, 255))), light_emission=0.6,
            accel=(0, -2, 0), direction=4, spread=(30, 30), rotspeed=(-60, 60)),
]

MODEL = {
    'className': 'Folder',
    'attributes': {'Doc': 'ARI 2.12.2026: parent each element folder\'s emitters to the wall part; '
                          'Rate = RatePerArea * Size.X * Size.Y; Emit(EmitOnSpawn) once on placement; '
                          'disable before removal and let the last particles die (max Lifetime 1.4 s).'},
    'children': [
        {'name': 'Fire', 'className': 'Folder', 'children': FIRE},
        {'name': 'Cold', 'className': 'Folder', 'children': COLD},
    ],
}

if __name__ == '__main__':
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
    out = os.path.join(root, 'assets', 'vfx', 'MageWallFX.model.json')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'w', encoding='utf-8') as fh:
        json.dump(MODEL, fh, indent=1)
    for el, ems in (('Fire', FIRE), ('Cold', COLD)):
        pps = sum(e['properties']['Rate'] for e in ems)
        alive = sum(e['properties']['Rate'] * sum(e['properties']['Lifetime']['NumberRange']) / 2 for e in ems)
        print(f'{el}: {len(ems)} emitters, {pps:.0f} particles/s at 12x6, ~{alive:.0f} alive')
    print('wrote', out)
    sys.exit(0)

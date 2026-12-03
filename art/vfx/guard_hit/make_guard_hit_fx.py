"""Guard B (energy bubble) + attack 2 (lightning on hit) VFX (ARI, 3.12.2026).
Writes assets/vfx/GuardBubbleFX.model.json and assets/vfx/HitLightningFX.model.json (Rojo models).
Usage: py -3 art/vfx/guard_hit/make_guard_hit_fx.py

Orel picked B + 2 on the 3D preview page (3.12.2026). Specs come from that page (sphere r 2.7, rim fresnel,
ripple 6 studs/s, 14 sparks, 0.3 s light; 5 bolts x 6 pieces, jitter 0.5, reach 1.8-3.4, re-roll 0.04 s, 25 sparks).
Textures: only ids already in the game (CombatKit), nothing to upload.
Code never bakes a number: every timing / count lives as an attribute on the template, for BOB's wiring.
Per-class colours: Tints/<Class> Configuration with Color3 attributes A and B (only Warrior approved so far).
"""
import json
import os

HAZE, EMBERS, SPARKS = 'rbxassetid://4510290214', 'rbxassetid://12156297119', 'rbxassetid://15947089313'
BOLT, IMPACT = 'rbxassetid://12402856027', 'rbxassetid://12402852980'
SRC = 'ARI make_guard_hit_fx.py 3.12.2026'

TINTS = {  # class: (A, B, C, D, approved) - catalogue v4 (Orel 3.12): black, red, white, cyan, blue, purple
    'Warrior': ('4DE8FF', '1F4BFF', 'FFFFFF', '8A2BFF', True),
    'Tank': ('FF1A2E', '8A2BFF', 'FFFFFF', 'B0001A', False),
    'Archer': ('4DE8FF', 'FFFFFF', '1F4BFF', '8A2BFF', False),
    'Mage': ('8A2BFF', '1F4BFF', '4DE8FF', 'FFFFFF', False),
    'Assassin': ('FF1A2E', '8A2BFF', 'FFFFFF', 'B0001A', False),
    'General': ('4DE8FF', 'FF1A2E', '8A2BFF', 'FFFFFF', False),
}
BLACK = (5, 5, 10)  # #05050A: the dark accent on every hit (normal blend, LightEmission 0)
WHITE = (255, 255, 255)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def c3(h):
    return {'Color3': [round(v / 255, 4) for v in rgb(h)]}


def ns(*pts):
    return {'NumberSequence': {'keypoints': [{'time': t, 'value': v, 'envelope': e} for t, v, e in pts]}}


def cs(*pts):
    return {'ColorSequence': {'keypoints': [{'time': t, 'color': [round(c / 255, 4) for c in col]} for t, col in pts]}}


def emitter(name, texture, life, speed, size, transp, color, rate=0.0, enabled=False, accel=(0, 0, 0), drag=0.0,
            rot=(0, 360), rotspeed=(-60, 60), spread=(180, 180), shape=0, style=0, locked=False, z=0.0, burst=0,
            tinted='A', squash=None, light_emission=0.7):
    """burst = the attribute EmitCount (code calls :Emit(EmitCount)). tinted = the class colours the code sets:
    one letter ('A'..'D') = that colour; 'A>B' = a ColorSequence from A to B over the lifetime; '' = authored colour."""
    return {
        'name': name, 'className': 'ParticleEmitter',
        'properties': {
            'Enabled': enabled, 'Texture': texture, 'Color': color, 'Size': size, 'Transparency': transp,
            'Squash': squash or ns((0, 0, 0), (1, 0, 0)),
            'LightEmission': light_emission, 'LightInfluence': 0.0, 'Brightness': 1.0, 'ZOffset': z,
            'Lifetime': {'NumberRange': list(life)}, 'Rate': float(rate), 'Speed': {'NumberRange': list(speed)},
            'SpreadAngle': {'Vector2': list(spread)}, 'Rotation': {'NumberRange': list(rot)},
            'RotSpeed': {'NumberRange': list(rotspeed)}, 'Orientation': {'Enum': 0},
            'EmissionDirection': {'Enum': 1},
            'Shape': {'Enum': shape}, 'ShapeInOut': {'Enum': 0}, 'ShapeStyle': {'Enum': style}, 'ShapePartial': 1.0,
            'Acceleration': {'Vector3': list(accel)}, 'Drag': drag, 'VelocityInheritance': 0.0,
            'LockedToPart': locked, 'WindAffectsDrag': False, 'TimeScale': 1.0,
        },
        'attributes': {'EmitCount': burst, 'Tinted': tinted, 'Source': SRC},
    }


def beam(name, width, transp, tinted, texture=BOLT, z=0.0):
    return {
        'name': name, 'className': 'Beam',
        'properties': {
            'Enabled': True, 'Texture': texture, 'TextureMode': {'Enum': 0}, 'TextureLength': 1.0,
            'TextureSpeed': 0.0, 'Color': cs((0, WHITE), (1, WHITE)), 'Transparency': transp,
            'Width0': width, 'Width1': width, 'FaceCamera': True, 'Segments': 1, 'CurveSize0': 0.0,
            'CurveSize1': 0.0, 'LightEmission': 0.8, 'LightInfluence': 0.0, 'Brightness': 1.5, 'ZOffset': z,
        },
        'attributes': {'Tinted': tinted, 'Source': SRC},
    }


def light(name, brightness, rng):
    return {'name': name, 'className': 'PointLight',
            'properties': {'Enabled': False, 'Brightness': brightness, 'Range': rng, 'Shadows': False,
                           'Color': {'Color3': [1, 1, 1]}},
            'attributes': {'Tinted': 'A', 'Source': SRC}}


def tints_folder():
    return {'name': 'Tints', 'className': 'Folder', 'children': [
        {'name': k, 'className': 'Configuration',
         'attributes': {'A': c3(a), 'B': c3(b), 'C': c3(c), 'D': c3(d), 'Approved': ok}}
        for k, (a, b, c, d, ok) in TINTS.items()]}



K = cs((0, BLACK), (1, BLACK))


def dark_set(smoke, shards, star):
    """Black on every hit (catalogue v4): a dark normal-blend star behind the flash, black smoke puffs, and
    dark shards (every 5th spark). Not tinted: the black stays black."""
    out = []
    if star:
        out.append(emitter('DarkStar', BOLT, life=(0.22, 0.22), speed=(0, 0), burst=1, tinted='', light_emission=0.0,
                           size=ns((0, 2.6, 0), (0.4, 3.6, 0), (1, 4.0, 0)), transp=ns((0, 0.1, 0), (0.5, 0.35, 0), (1, 1, 0)),
                           color=K, rot=(0, 360), rotspeed=(0, 0), z=-1))
    out.append(emitter('DarkSmoke', HAZE, life=(0.6, 0.9), speed=(1.5, 3), burst=smoke, tinted='', light_emission=0.0,
                       drag=2.5, accel=(0, 1.5, 0), size=ns((0, 0.8, 0.2), (1, 2.6, 0.3)),
                       transp=ns((0, 0.35, 0), (0.6, 0.6, 0), (1, 1, 0)), color=K, z=-0.5))
    out.append(emitter('DarkShards', SPARKS, life=(0.3, 0.6), speed=(6, 10), burst=shards, tinted='', light_emission=0.0,
                       accel=(0, -14, 0), drag=2.2, size=ns((0, 0.45, 0.1), (1, 0.05, 0)),
                       transp=ns((0, 0, 0), (0.8, 0.2, 0), (1, 1, 0)), color=K, squash=ns((0, -0.5, 0), (1, -0.5, 0))))
    return out


W = cs((0, WHITE), (1, WHITE))  # authored white; code multiplies the class colour where Tinted is set

# ---------------- Guard B: energy bubble ----------------
bubble = {
    'name': 'Bubble', 'className': 'Part',
    'properties': {
        'Shape': {'Enum': 0},  # Ball
        'Size': {'Vector3': [5.4, 5.4, 5.4]},  # radius 2.7 for the 5.2-tall R15 hero
        'Material': {'Enum': 1584},  # ForceField: clear middle, bright animated rim, shimmer
        'Color': c3(TINTS['Warrior'][0]),  # code sets A
        'Transparency': 0.0, 'CastShadow': False, 'CanCollide': False, 'CanTouch': False, 'CanQuery': False,
        'Massless': True, 'Anchored': False,
    },
    'attributes': {'Tinted': 'A', 'Source': SRC},
    'children': [
        # faint shimmer on the surface in colour B: a few motes drifting over the shell
        emitter('Shimmer', HAZE, life=(0.6, 1.0), speed=(0.2, 0.5), rate=10, enabled=True, shape=1, style=1,
                size=ns((0, 0.25, 0.1), (0.5, 0.45, 0.1), (1, 0.1, 0)),
                transp=ns((0, 1, 0), (0.3, 0.55, 0), (1, 1, 0)), color=W, locked=True, tinted='B>D'),
    ],
}

hit_point = {
    'name': 'HitPoint', 'className': 'Attachment',
    'attributes': {'Doc': 'Put on the bubble at the hit point (bubble centre + 2.7 x unit vector to the attacker), '
                          'facing the attacker (+Y toward him): sparks fly back at him.', 'Source': SRC},
    'children': [
        emitter('HitSpot', HAZE, life=(0.25, 0.25), speed=(0, 0), burst=1, tinted='C>A',
                size=ns((0, 1.2, 0), (0.3, 2.0, 0), (1, 2.4, 0)),
                transp=ns((0, 0, 0), (0.4, 0.2, 0), (1, 1, 0)), color=W, rot=(0, 0), rotspeed=(0, 0), z=1),
        # rings rippling out over the shell: ~6 studs/s -> radius 4.8 at 0.8 s; 3 staggered rings
        emitter('Ripple', IMPACT, life=(0.8, 0.8), speed=(0, 0), burst=3, tinted='A>B',
                size=ns((0, 0.3, 0), (0.5, 3.2, 0), (1, 4.8, 0)),
                transp=ns((0, 0, 0), (0.6, 0.45, 0), (1, 1, 0)), color=W, rotspeed=(0, 0), z=0.5),
        emitter('BlockSparks', SPARKS, life=(0.3, 0.6), speed=(7, 12), burst=11, tinted='D>B', spread=(35, 35),
                accel=(0, -18, 0), drag=2.2, size=ns((0, 0.35, 0.1), (1, 0.03, 0)),
                transp=ns((0, 0, 0), (0.7, 0.2, 0), (1, 1, 0)), color=W,
                squash=ns((0, -0.6, 0), (1, -0.6, 0))),
        light('Flash', 4, 12),
        *dark_set(smoke=4, shards=3, star=False),
    ],
}

guard = {
    'className': 'Folder',
    'attributes': {
        'Doc': 'ARI 3.12.2026, guard B (Warrior and Tank). Weld Bubble to UpperTorso (centre on the torso) while '
               'guarding; tint Bubble.Color = A and Shimmer = B. On a block: clone HitPoint onto the bubble at the '
               'hit point, Emit(EmitCount) per emitter, Flash on for FlashSeconds, bubble scale wobble +-Wobble for '
               'WobbleSeconds, hero recoil RecoilStuds, camera shake, hit-stop FreezeSeconds. See README.',
        'WobbleAmplitude': 0.03, 'WobbleSeconds': 0.8, 'FlashSeconds': 0.3, 'RecoilStuds': 0.5,
        'FreezeSeconds': 0.05, 'FadeInSeconds': 0.33, 'RippleStudsPerSecond': 6, 'Radius': 2.7, 'Source': SRC,
    },
    'children': [bubble, hit_point, tints_folder()],
}

# ---------------- Attack 2: lightning on hit ----------------
bolt_seg = {
    'name': 'BoltSegment', 'className': 'Folder',
    'attributes': {'Doc': 'One piece of a bolt: Core (white) + Glow (class A, 4x wider). Set both Beams\' '
                          'Attachment0/1 to the piece\'s two points.', 'Source': SRC},
    'children': [
        beam('Core', 0.14, ns((0, 0, 0), (1, 0, 0)), tinted='A', texture='', z=0.1),  # solid: the bolt sprite stretched on a beam read as blobs (Studio 3.12)
        beam('Glow', 0.45, ns((0, 0.6, 0), (1, 0.6, 0)), tinted='B', texture=''),  # solid band at 0.6: the haze texture only showed at the joints
    ],
}

hit_burst = {
    'name': 'HitBurst', 'className': 'Attachment',
    'attributes': {'Doc': 'At the enemy hit point. Emit(EmitCount) each; Flash on for FlashSeconds.', 'Source': SRC},
    'children': [
        emitter('SoftFlash', HAZE, life=(0.3, 0.3), speed=(0, 0), burst=1, tinted='C>B',
                size=ns((0, 2.5, 0), (0.4, 4.0, 0), (1, 4.5, 0)),
                transp=ns((0, 0, 0), (0.5, 0.4, 0), (1, 1, 0)), color=W, rotspeed=(0, 0)),
        emitter('Sparks', SPARKS, life=(0.3, 0.7), speed=(6, 10), burst=20, tinted='D>A', accel=(0, -9, 0), drag=2.2,
                size=ns((0, 0.4, 0.1), (1, 0.02, 0)), transp=ns((0, 0, 0), (0.7, 0.2, 0), (1, 1, 0)), color=W,
                squash=ns((0, -0.5, 0), (1, -0.5, 0))),
        emitter('BoltFlicker', BOLT, life=(0.06, 0.12), speed=(0, 0), burst=4, tinted='A>D',
                size=ns((0, 2.2, 0.6), (1, 2.6, 0.6)), transp=ns((0, 0, 0), (1, 0.6, 0)), color=W, rotspeed=(0, 0)),
        light('Flash', 5, 14),
        *dark_set(smoke=7, shards=5, star=True),
    ],
}

crackle = emitter('Crackle', BOLT, life=(0.05, 0.1), speed=(0, 0), rate=30, enabled=False, tinted='A>C', shape=0,
                  size=ns((0, 0.4, 0.15), (1, 0.4, 0.15)), transp=ns((0, 0, 0), (1, 0.5, 0)), color=W)
crackle['attributes']['Doc'] = ('Windup: parent to the weapon\'s VFX_* hook, Enabled = true during the windup, '
                                'false at the strike. Small 0.4-stud arcs along the blade.')

lightning = {
    'className': 'Folder',
    'attributes': {
        'Doc': 'ARI 3.12.2026, attack 2 (all classes). On a landed hit: HitBurst at the target; build BoltCount bolts '
               'of BoltPieces pieces (BoltSegment) from the hit point out ReachMin-ReachMax studs, jitter '
               'BoltJitter (x sin along the bolt), plus one bolt from the weapon tip to the hit point; re-roll the '
               'points every RerollSeconds for HitSeconds, then destroy. Enemy flash + shake, hit-stop FreezeSeconds.',
        'BoltCount': 5, 'BoltPieces': 6, 'BoltPiecesPhone': 4, 'BoltJitter': 0.5, 'TipBoltJitter': 0.35,
        'ReachMin': 1.8, 'ReachMax': 3.4, 'RerollSeconds': 0.04, 'HitSeconds': 0.45, 'FlashSeconds': 0.3,
        'FreezeSeconds': 0.07, 'Source': SRC,
    },
    'children': [bolt_seg, hit_burst, crackle, tints_folder()],
}

root = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
for name, data in (('GuardBubbleFX', guard), ('HitLightningFX', lightning)):
    path = os.path.join(root, 'assets', 'vfx', name + '.model.json')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, indent=1)
        f.write('\n')
    print('wrote', path)

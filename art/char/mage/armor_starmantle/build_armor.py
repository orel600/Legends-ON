# Mage armour set "Starmantle", tiers T1-T3 (ARI, 2.12.2026; style: docs/art/armor-sets-style-note.md, approved).
# Runs on top of the Warrior Stormguard builder (art/char/warrior/armor_stormguard/build_armor.py) - exec that first.
# The Mage reads ROBED and REGAL: gold over dark, light pieces on the robe, a shoulder mantle, a tall collar and a
# long cape at T3. Nothing on the legs (the robe covers them). The Crystal Staff rides the right hand (new grip, crystal
# up and forward, BOB 55c77ea / QUINN cc1cf96): the right cuff stays short so the grip stays clear.
# Budget (approved): T1 <= 1k, T2 <= 2k, T3 <= 3k.

SET = 'Starmantle'
PALETTE = [
    ('shell', (0.030, 0.032, 0.040)),      # dark gunmetal (family)
    ('steel', (0.20, 0.22, 0.26)),         # edge bands
    ('accent', (0.62, 0.40, 0.07)),        # gold
    ('glow', (0.30, 0.95, 1.00)),          # cyan glow (T3 trims)
    ('leather', (0.025, 0.030, 0.060)),    # deep navy cloth (sash, cape lining)
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
THICK = 0.05
JOINT.update({'Cuff': 'LowerArm', 'CuffGlow': 'LowerArm', 'Mantle': 'UpperArm'})


def build_set():
    for side in ('Left', 'Right'):
        s = side[0]
        # T1: flared gold cuffs at the wrist end of the forearm
        tube(f'Cuff_{s}', side + 'LowerArm', [0.62, 0.72, 0.84], 1, banded(['steel', 'accent']), n=10,
             flare=[1.0, 1.06, 1.22], gap=0.04, thick=THICK)
        # T2: a wide shoulder mantle per arm (the Archer's arm-shell fit: caps float on these A-pose rigs)
        arc = (-120, 120) if side == 'Left' else (60, 300)
        tube(f'Mantle_{s}', side + 'UpperArm', [0.0, 0.12, 0.30], 2, banded(['accent', 'shell']), n=9, arc=arc,
             flare=[1.30, 1.18, 1.06], gap=0.05, thick=THICK)
        # T3: glow strips on the cuffs
        tube(f'CuffGlow_{s}', side + 'LowerArm', [0.70, 0.73], 3, banded(['glow']), n=10, gap=0.10, thick=0.02)
    # T1: a navy sash with a gold band
    tube('Sash', 'LowerTorso', [0.56, 0.66, 0.76, 0.88], 1, banded(['accent', 'leather', 'accent']), n=12,
         bones=('LowerTorso', 'UpperTorso'), gap=0.04, thick=THICK)
    # T2: a front chest plate over the robe
    tube('Chest', 'UpperTorso', [0.20, 0.36, 0.54, 0.70], 2, banded(['steel', 'accent', 'shell']), n=11,
         arc=(20, 160), gap=0.05, flare=[1.0, 1.0, 1.0, 0.98], bones=('UpperTorso',), thick=THICK)
    # T3: a tall flared collar, a long cape, a glow line on the chest
    tube('Collar', 'UpperTorso', [0.80, 0.90, 1.00], 3, banded(['shell', 'accent']), n=12, arc=(-30, 210),
         gap=0.05, flare=[1.0, 1.15, 1.40], bones=('UpperTorso',), thick=THICK)
    cape('Cape', 3, length=3.2)
    tube('ChestGlow', 'UpperTorso', [0.53, 0.56], 3, banded(['glow']), n=11, arc=(25, 155), gap=0.10, thick=0.02,
         bones=('UpperTorso',))


ITEMS = {
    'Cuffs': (1, ['Cuff_L', 'Cuff_R']), 'Sash': (1, ['Sash']),
    'Mantle': (2, ['Mantle_L', 'Mantle_R']), 'Chest': (2, ['Chest']),
    'Collar': (3, ['Collar']), 'Cape': (3, ['Cape']), 'Glow': (3, ['CuffGlow_L', 'CuffGlow_R', 'ChestGlow']),
}

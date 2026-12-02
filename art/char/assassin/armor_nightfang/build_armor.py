# Assassin armour set "Nightfang", tiers T1-T3 (ARI, 2.12.2026; style: docs/art/armor-sets-style-note.md, approved).
# Runs on top of the Warrior Stormguard builder (art/char/warrior/armor_stormguard/build_armor.py) - exec that first.
# The Assassin reads NARROW and SHARP: thin tight shells, dark leather with crimson, small arm-shell pads (the Archer
# fit - a cap over the joint floats on these A-pose rigs), a half-mask over the lower face at T3.
# The Twin Hooks ride the hands (reverse grip): nothing on the hands or the inner forearm edge near the wrist.
# Budget (approved): T1 <= 1k, T2 <= 2k, T3 <= 3k.

SET = 'Nightfang'
PALETTE = [
    ('shell', (0.030, 0.032, 0.040)),      # dark gunmetal (family)
    ('steel', (0.20, 0.22, 0.26)),         # edge bands
    ('accent', (0.30, 0.012, 0.022)),      # crimson
    ('glow', (0.30, 0.95, 1.00)),          # cyan glow (T3 trims)
    ('leather', (0.035, 0.022, 0.020)),    # near-black leather
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
THICK = 0.045
JOINT.update({'Pad': 'UpperArm', 'PadGlow': 'UpperArm'})


def build_set():
    for side in ('Left', 'Right'):
        s = side[0]
        # T1: long tight bracers (stop short of the wrist: the hook grips), soft boots
        tube(f'Bracer_{s}', side + 'LowerArm', [0.34, 0.46, 0.70, 0.84], 1,
             banded(['steel', 'leather', 'accent']), n=9, flare=[1.0, 1.0, 1.02, 1.06], gap=0.04, thick=THICK)
        tube(f'Boot_{s}', side + 'LowerLeg', [0.64, 0.72, 0.88, 1.0], 1,
             banded(['accent', 'leather', 'leather']), n=9, flare=[1.08, 1.03, 1.0, 1.0],
             bones=(side + 'LowerLeg', side + 'Foot'), gap=0.04, thick=THICK)
        # T2: front greaves. (Thigh straps were dropped: her baked skirt flaps belong to the UpperLeg segment, so a
        # conformed strap became a wide hoop round the skirt - render 2.12.)
        tube(f'Greave_{s}', side + 'LowerLeg', [0.20, 0.34, 0.56], 2, banded(['steel', 'accent']), n=7,
             arc=(40, 140), gap=0.05, thick=THICK)
    # T1 torso: a wrapped sash with a crimson band
    tube('Wrap', 'LowerTorso', [0.54, 0.64, 0.74, 0.90], 1, banded(['leather', 'accent', 'leather']), n=11,
         bones=('LowerTorso', 'UpperTorso'), gap=0.04, thick=THICK)
    # T2: the left pad (her lead arm), a chest harness band
    tube('Pad_L', 'LeftUpperArm', [0.0, 0.14, 0.30], 2, banded(['accent', 'steel']), n=8, arc=(-110, 110),
         flare=[1.08, 1.04, 1.0], gap=0.04, thick=THICK)
    tube('Harness', 'UpperTorso', [0.22, 0.30, 0.44, 0.52], 2, banded(['steel', 'accent', 'steel']), n=12,
         gap=0.04, bones=('UpperTorso',), thick=THICK)
    # T3: the right pad, a half-mask over the lower face, glow strips on the bracers and the harness
    # T3 identity that survives a found helmet hiding the mask (MAX / DANA 3066e7b): a bold right pauldron (steel over
    # crimson, flared, its own glow ring) and a crimson scarf trailing from the neck down her back.
    tube('Pad_R', 'RightUpperArm', [0.0, 0.10, 0.22, 0.34], 3, banded(['steel', 'accent', 'steel']), n=9,
         arc=(55, 305), flare=[1.34, 1.20, 1.08, 1.0], gap=0.04, thick=THICK)
    tube('PadGlow_R', 'RightUpperArm', [0.16, 0.19], 3, banded(['glow']), n=9, arc=(60, 300), gap=0.06,
         flare=[1.13, 1.12], thick=0.02)
    cape('Scarf', 3, length=1.7, cols=3, rows_n=5, width=0.42, flare=0.25)
    tube('Mask', 'Head', [0.04, 0.14, 0.26], 3, banded(['leather', 'accent']), n=9, arc=(15, 165),
         gap=0.03, flare=[1.0, 1.0, 0.98], bones=('Head',), thick=0.035)
    for side in ('Left', 'Right'):
        tube(f'BracerGlow_{side[0]}', side + 'LowerArm', [0.56, 0.59], 3, banded(['glow']), n=9, gap=0.07,
             thick=0.02)
    tube('HarnessGlow', 'UpperTorso', [0.365, 0.39], 3, banded(['glow']), n=12, gap=0.07, bones=('UpperTorso',),
         thick=0.02)


ITEMS = {
    'Bracers': (1, ['Bracer_L', 'Bracer_R']), 'Boots': (1, ['Boot_L', 'Boot_R']), 'Wrap': (1, ['Wrap']),
    'PadLeft': (2, ['Pad_L']), 'Harness': (2, ['Harness']), 'Greaves': (2, ['Greave_L', 'Greave_R']),
    'PadRight': (3, ['Pad_R', 'PadGlow_R']), 'Mask': (3, ['Mask']), 'Scarf': (3, ['Scarf']),
    'Glow': (3, ['BracerGlow_L', 'BracerGlow_R', 'HarnessGlow']),
}

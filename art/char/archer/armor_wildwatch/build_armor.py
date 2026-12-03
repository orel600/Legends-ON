# Archer armour set "Wildwatch", tiers T1-T3 (ARI, 2.12.2026; style: docs/art/armor-sets-style-note.md, approved).
# Reuses the Warrior Stormguard builder (art/char/warrior/armor_stormguard/build_armor.py: body sampling, conformed
# closed shells, caps, cape, palette, export, poke check) - exec that file first, then this one, which replaces the
# set name, the palette accent, the pieces and the items.
# The Archer reads LIGHT and OPEN: thinner shells, leather over metal, ONE pauldron on the bow shoulder (left; the bow
# rides the LeftHand), a short cloak. Accent = forest green. Budget (approved): T1 <= 1k, T2 <= 2k, T3 <= 3k.

SET = 'Wildwatch'
PALETTE = [
    ('shell', (0.030, 0.032, 0.040)),      # dark gunmetal (family)
    ('steel', (0.20, 0.22, 0.26)),         # edge bands
    ('accent', (0.045, 0.20, 0.035)),      # forest green
    ('glow', (0.30, 0.95, 1.00)),          # cyan glow (T3 trims)
    ('leather', (0.10, 0.055, 0.030)),     # leather
]
CELL = {n: i for i, (n, _) in enumerate(PALETTE)}
THICK = 0.05
JOINT.update({'ThighGuard': 'UpperLeg'})


def build_set():
    for side in ('Left', 'Right'):
        s = side[0]
        # T1: leather bracers with a green band, soft boot cuffs
        tube(f'Bracer_{s}', side + 'LowerArm', [0.48, 0.58, 0.84, 0.94], 1,
             banded(['steel', 'leather', 'accent']), n=10, flare=[1.0, 1.0, 1.03, 1.08], thick=THICK)
        tube(f'Boot_{s}', side + 'LowerLeg', [0.62, 0.70, 0.86, 1.0], 1,
             banded(['accent', 'leather', 'leather']), n=10, flare=[1.10, 1.04, 1.0, 1.0],
             bones=(side + 'LowerLeg', side + 'Foot'), thick=THICK)
        # T2: thigh guards (front-outer plates)
        arc = (-20, 115) if side == 'Left' else (65, 200)
        tube(f'ThighGuard_{s}', side + 'UpperLeg', [0.22, 0.36, 0.56], 2,
             banded(['steel', 'accent']), n=7, arc=arc, gap=0.05, thick=THICK)
        # T3: greaves (front only), glow strips on the bracers
        tube(f'Greave_{s}', side + 'LowerLeg', [0.18, 0.30, 0.52], 3,
             banded(['steel', 'shell']), n=7, arc=(35, 145), gap=0.06, thick=THICK)
        tube(f'BracerGlow_{s}', side + 'LowerArm', [0.70, 0.735], 3, banded(['glow']), n=10, gap=0.08, thick=0.02)
    # T1 torso: a quiver-strap belt
    tube('Belt', 'LowerTorso', [0.56, 0.66, 0.84], 1, banded(['leather', 'steel']), n=12,
         bones=('LowerTorso', 'UpperTorso'), thick=THICK)
    # T2: one pauldron on the bow shoulder (cap follow), a leather vest with a green panel
    # reach / min_r: her baked hood-cloak reaches far over the shoulder; only the shoulder itself shapes the pad
    # The pad is an upper-arm shell (outer / front / back, flared at the top) riding LeftUpperArm, like the Tank's
    # Shoulder sleeve: a conformed cap floated above her A-pose shoulder, inside the baked hood-cloak (probe 2.12).
    tube('Pauldron_L', 'LeftUpperArm', [0.0, 0.14, 0.32], 2, banded(['accent', 'leather']), n=9, arc=(-115, 115),
         flare=[1.28, 1.14, 1.04], gap=0.06, thick=THICK)
    tube('Vest', 'UpperTorso', [0.08, 0.26, 0.48, 0.70], 2, banded(['leather', 'accent', 'leather']), n=12,
         arc=(5, 175), gap=0.05, flare=[1.0, 1.0, 1.0, 0.97], bones=('UpperTorso',), thick=THICK)
    # T3: a short hooded-cloak panel and a glow line on the vest
    cape('Cloak', 3, length=1.9)
    tube('VestGlow', 'UpperTorso', [0.47, 0.50], 3, banded(['glow']), n=12, arc=(10, 170), gap=0.10, thick=0.02,
         bones=('UpperTorso',))


ITEMS = {
    'Bracers': (1, ['Bracer_L', 'Bracer_R']), 'Boots': (1, ['Boot_L', 'Boot_R']), 'Belt': (1, ['Belt']),
    'Pauldron': (2, ['Pauldron_L']), 'Vest': (2, ['Vest']), 'ThighGuards': (2, ['ThighGuard_L', 'ThighGuard_R']),
    'Greaves': (3, ['Greave_L', 'Greave_R']), 'Cloak': (3, ['Cloak']),
    'Glow': (3, ['BracerGlow_L', 'BracerGlow_R', 'VestGlow']),
}

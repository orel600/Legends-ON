# W1 "small nuisance" (swarm biter), hand-built faceted low-poly from the approved concept (c01_nuisance).
# Hyena-like six-legged biter: tan body, green spiky back and head, rust ears, yellow eyes, bone fangs,
# brown spindly legs with dark claws, green-tipped tail. Fits WaveConfig W1 BodySize (1.6, 1.6, 2.4) studs.
import math

PALETTE = {'tan': (0.42, 0.30, 0.18), 'green': (0.12, 0.30, 0.04), 'brown': (0.13, 0.07, 0.035),
           'dark': (0.02, 0.018, 0.016), 'rust': (0.45, 0.12, 0.04), 'yellow': (0.85, 0.55, 0.05),
           'bone': (0.80, 0.74, 0.60), 'mouth': (0.25, 0.04, 0.03)}
BODY_SIZE = (1.6, 1.6, 2.4)


def build(Kit):
    k = Kit('w1_nuisance', PALETTE)
    k.blob('tan', (0, 0, 0.45), (0.22, 0.42, 0.20))                         # body
    k.blob('green', (0, 0.02, 0.57), (0.24, 0.44, 0.12))                    # back cape
    for i, y in enumerate((-0.30, -0.17, -0.04, 0.09, 0.22, 0.34)):           # back spikes, leaning back
        h = 0.20 - 0.025 * abs(i - 2)
        k.cone('green', (0, y, 0.62), (0, y + 0.13, 0.66 + h), 0.08, 0, 4)
        for sx in (1, -1):
            k.cone('green', (sx * 0.12, y + 0.03, 0.58), (sx * 0.22, y + 0.12, 0.70), 0.05, 0, 4)
    k.blob('tan', (0, -0.48, 0.55), (0.16, 0.20, 0.15))                       # head
    k.blob('green', (0, -0.46, 0.63), (0.15, 0.18, 0.08))                     # head crest
    k.cone('tan', (0, -0.60, 0.52), (0, -0.86, 0.47), 0.11, 0.05, 5)          # snout
    k.cone('mouth', (0, -0.62, 0.43), (0, -0.82, 0.41), 0.07, 0.03, 5)        # open jaw
    k.blob('dark', (0, -0.87, 0.48), (0.035, 0.035, 0.03), sub=0)              # nose
    for sx in (1, -1):
        k.cone('bone', (sx * 0.05, -0.76, 0.45), (sx * 0.055, -0.79, 0.31), 0.022, 0, 4)   # fangs
        k.cone('bone', (sx * 0.03, -0.82, 0.44), (sx * 0.03, -0.83, 0.37), 0.014, 0, 4)
        k.cone('rust', (sx * 0.09, -0.40, 0.66), (sx * 0.16, -0.33, 0.88), 0.06, 0, 4)       # ears
        k.blob('yellow', (sx * 0.10, -0.63, 0.58), (0.026, 0.02, 0.022), sub=0)           # eyes
        for y in (-0.24, 0.0, 0.24):                                           # 3 legs per side
            hip = (sx * 0.17, y, 0.44); knee = (sx * 0.42, y - 0.05, 0.56); foot = (sx * 0.50, y + 0.02, 0.10)
            k.limb('brown', [hip, knee, foot], 0.055, 0.03, 5)
            k.cone('dark', foot, (sx * 0.53, y - 0.05, 0.0), 0.035, 0, 4)                    # claw
    k.cone('tan', (0, 0.38, 0.52), (0, 0.72, 0.74), 0.08, 0.03, 5)            # tail
    k.cone('green', (0, 0.66, 0.70), (0, 0.86, 0.84), 0.055, 0, 4)            # tail tip
    return k

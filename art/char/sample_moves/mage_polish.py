"""rig-animator polish of the Mage MG clips: the Warrior's polish ops + drift (a held pose keeps breathing).
Hit / Windup marker times are never moved: ops only reshape poses between them."""
import json, math, sys
sys.path.insert(0, 'C:/Orel claude/creative-work/warrior-vfx/anim')
import numpy as np
import polish as P
def drift(c, t0, t1, deg=1.6):
    a, b = int(round(t0 * 60)), int(round(t1 * 60))
    for f in range(a, b + 1):
        u = (f - a) / max(1, b - a); w = math.sin(math.pi * u)
        for bn, k in (('UpperTorso', 1.0), ('Head', 0.7), ('RightUpperArm', 0.6), ('LeftUpperArm', 0.6)):
            if bn not in c.F[f]: continue
            ang = math.radians(deg * k) * w * (1 if bn != 'Head' else -1)
            q = np.array([math.cos(ang / 2), math.sin(ang / 2), 0, 0])
            c.F[f][bn] = c.F[f][bn][:3] + [round(x, 5) for x in P.qn(P.qmul(np.array(c.F[f][bn][3:]), q))]
OPS = {
 'Mage_MG2': [('flow', 0.08, 0.2)],
 'Mage_MG5': [('drift', 1.15, 1.42), ('drift', 1.73, 2.03)],
 'Mage_MG6': [('drift', 2.62, 2.93), ('smooth', 0.22, 0.32, ['RightUpperArm', 'RightLowerArm', 'RightHand'], 3)],
 'Mage_MG7': [('drift', 3.98, 4.37)],
 'Mage_MG8': [('lag', 0.43, 1.0), ('smooth', 0.36, 0.5, ['UpperTorso', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand'], 3), ('drift', 3.92, 4.23),
              ('flow', 0.46, 0.6), ('smooth', 0.45, 0.56, ['LowerTorso'], 3)],
}
if __name__ == '__main__':
    src, out = sys.argv[1], sys.argv[2]
    import os; name = os.path.basename(src).split('.')[0]
    c = P.Clip(src)
    for op in OPS.get(name, []):
        if op[0] == 'drift': drift(c, op[1], op[2])
        elif op[0] == 'lag': P.lag(c, op[1], op[2])
        elif op[0] == 'flow': P.flow(c, op[1], op[2])
        elif op[0] == 'smooth': P.smooth(c, op[1], op[2], op[3], op[4])
    json.dump(c.c, open(out, 'w')); print('ok', name, len(OPS.get(name, [])), 'ops')

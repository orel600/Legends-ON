"""Assassin AS4 variants for BOB's ledge fix (ARI 5.12; MAX: claude/project-thread-6ewvzp @ ce541b0).
python as4_variants.py <assassin_C dump.json>
The server now decides at the cast: a real ledge -> Latch (it lifts the root itself), no ledge -> Dash. The full sample
clip carried the 8-stud climb in the body, which floated with no ledge and doubled the server's climb on one, so:

  Assassin_AS4_Latch  the sample's own AS4 with its vertical root removed (the server lifts the HumanoidRootPart):
                      crouch + dash (sample 0-0.45 s) in 0-0.15 s, the wall grab / run-up (0.45-0.85 -> 0.15-0.22)
                      and the flip over the top (0.85-1.15 -> 0.22-0.40) as the 0.25 s pull-up, the landing settle
                      (1.15-1.40) to
                      0.55 s. Ends standing in the idle stance at rest height. Hit at 0.15.
  Assassin_AS4_Dash   the same 0-0.15 s dash, then a 0.30 s grounded stop / recover (blend to the idle stance, feet on
                      the floor, no vertical offset). Hit at 0.15.

Both go through sample_to_r15.build() (visual-rig fit, bone space, footwork, any-body pelvis cap), with the vertical
root zeroed for every frame and no extra slow-down (the timings above are the clip's own)."""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import sample_to_r15 as s2r  # noqa: E402

s2r.SLOW = 1.0
s2r.GROUNDED['Assassin'] = set()           # every Assassin frame here: vertical root dropped (the server owns height)
HIT = 0.15


def remap(frames, keys):
    """frames in clip time (60 fps) from a piecewise-linear clip->sample time map [(clip_t, sample_t), ...]"""
    L = keys[-1][0]; n = round(L * 60) + 1; out = []
    for i in range(n):
        t = i / 60
        for (c0, s0), (c1, s1) in zip(keys, keys[1:]):
            if t <= c1 + 1e-9:
                st = s0 + (s1 - s0) * (t - c0) / max(1e-9, c1 - c0); break
        out.append(s2r.sample_at(frames, st))
    return out


def ground(o):
    o = dict(o); p = list(o.get('pos', [0, 0, 0])); p[1] = 0.0; o['pos'] = p; return o


def latch(fr):
    """v2 (MAX 12-05, hand plant): the sample's dash, then a vault-style mantle instead of the somersault (a full flip
    can't keep the hands on the ledge): reach (0.20, lean in, arms overhead), the body goes over the planted hands
    (0.29, tucked, leaning forward), a low crouch on the top with the hands by the feet (0.38), stand up (0.55).
    The arms are then solved onto the ledge by plant() below."""
    out = [ground(o) for o in remap(fr, [(0.0, 0.0), (0.15, 0.45)])]
    p15 = out[-1]; idle = ground(s2r.sample_at(fr, 1.40)); idle['pitch'] = 0.0; idle['pos'] = list(p15['pos'])
    k20 = dict(p15, pitch=0.25, lean=0.5, crouch=0.3, liftR=0.3, liftL=0.2)
    k29 = dict(p15, pitch=0.15, lean=0.35, crouch=1.2, liftR=1.2, liftL=1.1)
    k38 = dict(p15, pitch=0.2, lean=0.4, crouch=1.1, liftR=0.6, liftL=0.6)
    keys = [(0.15, p15), (0.20, k20), (0.29, k29), (0.38, k38), (0.55, idle)]
    for i in range(round(0.15 * 60) + 1, round(0.55 * 60) + 1):
        t = i / 60
        for (t0, a), (t1, b) in zip(keys, keys[1:]):
            if t <= t1 + 1e-9:
                k = (t - t0) / (t1 - t0); k = k * k * (3 - 2 * k); out.append(s2r.lerp_pose(a, b, k)); break
    return out


# ---- the hand plant (MAX / BOB 12-05). Root space = the HumanoidRootPart's frame (Roblox: +Y up, forward -Z).
RREF = 6.0             # the ledge rise: the most common Latch-able top in the stage 1-3 arenas (ArenaConfig, see README)
S_STAND = 3.0          # the standing root height above the floor
T_PLANT, T_RELEASE = 0.20, 0.34    # MAX 12-05: release at 0.34 (was 0.38: the last hand spot was out of reach)
T_CLIMB_END = 0.38                 # the server's climb: dash end 0.20 + ClimbSeconds 0.18
BLEND = 0.05           # arms blend onto the ledge over this long
BLEND_OUT = 0.14       # ... and off it after the release (0.05 popped the left arm 130 deg in a frame)
# horizontal (MovementService): the dash stops WallPadding 2 + half the 1-stud cast box = 2.5 from the face, and
# climbTo lerps the pivot to LedgeInset 1.2 past the face over ClimbSeconds, so a world-fixed hand also slides back
# BOB 12-05 (6ewvzp @ 2258736): Latch-only WallPadding 0.5 -> the root stops 1 stud from the face
FACE = 1.0; INSET = 1.2; GRIP = 0.3   # hands this far past the edge
HAND_X = 0.75; WRIST_UP = 0.15
# Studio check 12-05 (real AssassinRig, 6-stud wall): climbTo lerps the root diagonally through the wall's corner, so
# mid-climb the body went into the wall and at 0.33 it lay flat on the top. The body now stays up and back (behind
# the face, above the corner) while the root cuts it, upright, knees tucked, and catches up after the release.
PELVIS_KEYS = [(0.15, (0, 0, 0)), (0.20, (0, 0.6, 0.15)), (0.26, (0, 1.0, 0.9)), (0.30, (0, 0.7, 1.2)),
               (0.34, (0, -0.45, 1.05)), (0.48, (0, 0, 0))]


def pelvis_offset(t):
    for (t0, a), (t1, b) in zip(PELVIS_KEYS, PELVIS_KEYS[1:]):
        if t0 <= t <= t1:
            k = (t - t0) / (t1 - t0); k = k * k * (3 - 2 * k)
            return s2r.V(*a) + (s2r.V(*b) - s2r.V(*a)) * k
    return s2r.V(0, 0, 0)


def plant_target(side, t):
    k = min(1.0, max(0.0, (t - T_PLANT) / (T_CLIMB_END - T_PLANT)))    # the root's climb fraction (world-fixed hands)
    y = (RREF - S_STAND) - RREF * k + WRIST_UP
    z = -(FACE + GRIP) + (FACE + INSET) * k
    return s2r.V(side * HAND_X, y, z)


def fk_roblox(T):
    J = s2r.JOINT; W, P = {}, {}
    for b in s2r.ORDER:
        p = s2r.PARENT[b]
        if p is None:
            W[b] = T[b][:3, :3]; P[b] = J[b] + T[b][:3, 3]
        else:
            W[b] = W[p] @ T[b][:3, :3]; P[b] = P[p] + W[p] @ (J[b] - J[p])
    return W, P


PREV = {}
WORST = []


def plant(Ts, n):
    import numpy as np
    J = s2r.JOINT; worst = 0.0; PREV.clear()
    for i in range(n):
        t = i / 60
        w = min(1.0, max(0.0, (t - (T_PLANT - BLEND)) / BLEND, 0.0)) * min(1.0, max(0.0, ((T_RELEASE + BLEND_OUT) - t) / BLEND_OUT))
        w = w * w * (3 - 2 * w)
        if w <= 0 and not (0.15 <= t <= 0.50):
            continue
        T = {b: A.copy() for b, A in Ts[i].items()}
        # the pelvis in root space: up and forward into the reach at the plant, then it lags the root over the planted
        # hands (the root slides 3.7 forward and 6 up in 0.18 s), back and low at the release, and catches up by 0.50
        T['LowerTorso'][:3, 3] += pelvis_offset(t)
        F = {b: A.copy() for b, A in T.items()}          # the clip's own arms (for the blend)
        for side, U, Lo, Hd in ((1, 'RightUpperArm', 'RightLowerArm', 'RightHand'), (-1, 'LeftUpperArm', 'LeftLowerArm', 'LeftHand')):
            if w <= 0:
                break
            W, P = fk_roblox(T)
            l1 = np.linalg.norm(J[Lo] - J[U]); l2 = np.linalg.norm(J[Hd] - J[Lo])
            tgt = plant_target(side, min(max(t, T_PLANT), T_RELEASE))
            if t > T_RELEASE:                            # release: the target eases to the clip's own hand
                tgt = P[Hd] + (tgt - P[Hd]) * w
            d = tgt - P[U]; L = np.linalg.norm(d); Lc = min(L, (l1 + l2) * 0.999); dirv = d / max(L, 1e-9)
            # elbow bends out and back (pole), law of cosines for the upper-arm angle
            pole = s2r.unit(s2r.V(side * 1.0, -0.2, 0.6)); pole = s2r.unit(pole - np.dot(pole, dirv) * dirv)
            a = math.acos(max(-1.0, min(1.0, (l1 * l1 + Lc * Lc - l2 * l2) / (2 * l1 * Lc))))
            elbow = P[U] + l1 * (math.cos(a) * dirv + math.sin(a) * pole)
            wrist = P[U] + Lc * dirv
            # the arm's roll carries over from the previous solved frame (from the clip's own arm it popped ~100 deg)
            bu, bl = PREV.get(U, (W[U], P[Lo] - P[U])), PREV.get(Lo, (W[Lo], P[Hd] - P[Lo]))
            Wu = s2r.from_unit(W[s2r.PARENT[U]] @ bu[1] if U in PREV else bu[1], elbow - P[U]) @ (W[s2r.PARENT[U]] @ bu[0] if U in PREV else bu[0])
            T[U][:3, :3] = W[s2r.PARENT[U]].T @ Wu
            W, P = fk_roblox(T)
            Wl = s2r.from_unit(W[U] @ bl[1] if Lo in PREV else bl[1], wrist - P[Lo]) @ (W[U] @ bl[0] if Lo in PREV else bl[0])
            T[Lo][:3, :3] = W[U].T @ Wl
            PREV[U] = (W[s2r.PARENT[U]].T @ Wu, W[s2r.PARENT[U]].T @ (elbow - P[U]))
            PREV[Lo] = (W[U].T @ Wl, W[U].T @ (wrist - P[Lo]))
            if w >= 1 and T_PLANT <= t <= T_RELEASE:
                miss = float(np.linalg.norm(fk_roblox(T)[1][Hd] - plant_target(side, t)))
                if miss > worst:
                    worst = miss; WORST[:] = [round(t, 3), Hd]
            elif w < 1:
                # blend on as rotations; on the release the target has already eased to the clip's hand, so only
                # the arm's roll is left to hand back, in the last third (where the two arms point the same way)
                s = w if t < T_PLANT else min(1.0, w * 3)
                for b in (U, Lo):
                    T[b][:3, :3] = s2r.mof(s2r.slerp_x(s2r.qof(F[b][:3, :3]), s2r.qof(T[b][:3, :3]), s))
        Ts[i] = T
    for i in range(1, n):
        for b in ('RightUpperArm', 'RightLowerArm', 'LeftUpperArm', 'LeftLowerArm'):
            Mx = Ts[i - 1][b][:3, :3].T @ Ts[i][b][:3, :3]
            a = math.degrees(math.acos(max(-1, min(1, (np.trace(Mx) - 1) / 2))))
            if a > 40:
                print('   arm step %.0f deg @%.3f %s' % (a, i / 60, b))
    return Ts, worst


def dash(fr):
    a = [ground(o) for o in remap(fr, [(0.0, 0.0), (0.15, 0.45)])]
    end = a[-1]; idle = ground(s2r.sample_at(fr, 1.40)); idle['pos'] = list(end['pos']); idle['pitch'] = 0.0
    n = round(0.30 * 60)
    for i in range(1, n + 1):
        k = i / n; k = k * k * (3 - 2 * k)
        a.append(s2r.lerp_pose(end, idle, k))
    return a


def main():
    dump = json.load(open(sys.argv[1], encoding='utf-8'))
    mv = dump['moves']['AS4']; fr = s2r.unwrap(s2r.sanitize(mv['frames']))
    s2r.set_rig('Assassin')
    orig = s2r.build

    def build(m, cls, retime=None):
        b = orig(m, cls, retime)
        if m.get('id') == 'AS4_Latch':
            b['Ts'], err = plant(b['Ts'], b['n'])
            print('AS4_Latch hand plant: Rref %.1f, S %.1f, worst wrist miss %.2f studs %s (0.20-0.34)' % (RREF, S_STAND, err, WORST))
            W, P = fk_roblox(b['Ts'][16])
            print('  t 0.267 L wrist %s target %s L shoulder %s R shoulder %s' % tuple(
                [round(float(x), 2) for x in v] for v in (P['LeftHand'], plant_target(-1, 16 / 60), P['LeftUpperArm'], P['RightUpperArm'])))
            for f in (12, 15, 18, 20, 21):
                t = f / 60
                W, P = fk_roblox(b['Ts'][f])
                J = s2r.JOINT; reach = (sum(float(((J[a] - J[c]) ** 2).sum()) ** .5 for a, c in (('RightLowerArm', 'RightUpperArm'), ('RightHand', 'RightLowerArm'))))
                print('  t %.2f  R wrist %s  target %s  shoulder->target %.2f (reach %.2f)' % (
                    t, [round(float(x), 2) for x in P['RightHand']], [round(float(x), 2) for x in plant_target(1, t)],
                    float(((plant_target(1, t) - P['RightUpperArm']) ** 2).sum()) ** .5, reach))
        return b
    s2r.build = build
    kfs = os.path.join(HERE, 'kfs'); rootd = os.path.join(HERE, 'root'); ren = os.path.join(HERE, 'renders'); out = []
    for mid, frames in (('AS4_Latch', latch(fr)), ('AS4_Dash', dash(fr))):
        jmv = dict(mv, id=mid, frames=frames, L=(len(frames) - 1) / 60, hits=[[HIT, 0]])
        s2r.convert_one(mid, jmv, None, 'Assassin', '', [], dump, kfs, rootd, ren, out)
    # report: the LowerTorso height the clip itself applies (must stay ~0: the server owns the climb)
    for name in out:
        tr = json.load(open(os.path.join(rootd, name + '.json')))['track']
        ys = [r[4] for r in tr]
        print('%s: LowerTorso y min %.2f max %.2f end %.2f, L %.2f' % (name, min(ys), max(ys), ys[-1], tr[-1][0]))


if __name__ == '__main__':
    main()

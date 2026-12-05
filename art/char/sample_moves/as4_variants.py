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
    # the grab is short and the flip gets most of the pull-up: at 0.30 the somersault turned >120 deg per frame (a pop)
    keys = [(0.0, 0.0), (0.15, 0.45), (0.22, 0.85), (0.40, 1.15), (0.55, 1.40)]
    out = [ground(o) for o in remap(fr, keys)]
    # the flip ends at pitch -2pi: same pose as 0, written as 0 from there so the pose stays upright to the end
    for o in out:
        if isinstance(o.get('pitch'), (int, float)) and o['pitch'] <= -2 * math.pi + 1e-3:
            o['pitch'] = 0.0
    return out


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

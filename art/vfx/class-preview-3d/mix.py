# Preview sound for the Archer / Mage / Assassin option pages. NO new generations (Orel: new SFX only after he picks):
# layers are the project's existing ElevenLabs clips (Tank art/audio/tank, Warrior art/audio/warrior, both ours, game-use only)
# re-pitched and cut, plus synthesized layers made here (string twang, whoosh, ice/glass, chime, wind, flame, ink, sub).
# Output: mix/<ID>-<ST>-<v>.mp3, 3 variations each, -16 LUFS, peak <= -1 dB.  Usage: python3 mix.py <audio dir> <out dir>
import numpy as np, subprocess, os, sys, json, pyloudnorm as pyln
SR = 44100; AUD = sys.argv[1]; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
def load(p):
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', p, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout
    return np.frombuffer(raw, np.float32).copy()
CL = {}
for sub, pre in [('tank', 't_'), ('tank/v2', 't2_'), ('warrior', 'w_')]:
    d = os.path.join(AUD, sub)
    for f in os.listdir(d):
        if f.endswith('.mp3'): CL[pre + f[:-4]] = load(os.path.join(d, f))
R0 = np.random.default_rng(3)
T = lambda d: np.arange(int(d * SR)) / SR
def env(d, a=.004, r=8): t = T(d); return (1 - np.exp(-t / a)) * np.exp(-t * r)
def noise(d, seed=0): return np.random.default_rng(seed).standard_normal(len(T(d))).astype(np.float32)
def lp(x, k):  # one-pole low-pass, k in (0,1]
    y = np.empty_like(x); a = 0.
    for i in range(len(x)): a += k * (x[i] - a); y[i] = a
    return y
def lpf(x, n): return np.convolve(x, np.ones(n) / n, 'same').astype(np.float32)
def hp(x, n=6): return (x - lpf(x, n)).astype(np.float32)
def thump(f0=80, f1=30, d=.45):
    t = T(d); f = f1 + (f0 - f1) * np.exp(-t * 9); ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) * np.exp(-t * 7) * (1 - np.exp(-t * 400))).astype(np.float32)
def click(d=.03): t = T(d); return (noise(d, 1) * np.exp(-t * 160)).astype(np.float32)
def ring(f=660, d=1.6, dec=2):
    t = T(d); y = sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * (dec + m * 1.4)) for m, a in [(1, 1), (2.76, .5), (5.4, .25), (8.9, .12)])
    return (y * (1 - np.exp(-t * 800))).astype(np.float32)
def twang(f=110, d=.6):  # Karplus-Strong bow string
    n = int(SR / f); buf = np.random.default_rng(int(f)).uniform(-1, 1, n); out = np.zeros(int(d * SR), np.float32)
    for i in range(len(out)): out[i] = buf[i % n]; buf[i % n] = .996 * .5 * (buf[i % n] + buf[(i + 1) % n])
    return out * np.exp(-T(d) * 4)
def whoosh(d=.35, f0=.05, f1=.4, seed=0):  # band-swept noise
    x = noise(d, seed); t = T(d); k = np.interp(t, [0, d * .6, d], [f0, f1, f0]); y = np.empty_like(x); a = b = 0.
    for i in range(len(x)): a += k[i] * (x[i] - a); b += k[i] * (a - b); y[i] = a - b
    return (y * np.sin(np.pi * t / d) ** 1.5 * 3).astype(np.float32)
def wind(d=1.2, seed=0): x = whoosh(d, .01, .06, seed); return x * (1 + .5 * np.sin(T(d) * 9))
def glass(d=.9, seed=0):
    t = T(d); r = np.random.default_rng(seed); y = hp(noise(d, seed), 3) * np.exp(-t * 18) * .8
    for _ in range(7): f = r.uniform(2500, 7000); t0 = r.uniform(0, .12); y += np.sin(2 * np.pi * f * (t - t0)) * np.exp(-np.clip(t - t0, 0, None) * r.uniform(8, 18)) * (t > t0) * .25
    return y.astype(np.float32)
def chime(d=1.4, base=880, seed=0):
    r = np.random.default_rng(seed); y = np.zeros(len(T(d)), np.float32)
    for i, m in enumerate([1, 1.5, 2, 2.5, 3]):
        t0 = i * .045 + r.uniform(0, .02); s = ring(base * m * r.uniform(.99, 1.01), d - t0, 3 + i); y[int(t0 * SR):int(t0 * SR) + len(s)] += s * .35
    return y
def sizzle(d=1.2, seed=0):
    rng = np.random.default_rng(seed); t = T(d); n = rng.standard_normal(len(t)); crack = (rng.random(len(t)) > .9993) * rng.standard_normal(len(t)) * 4
    return ((hp(n.astype(np.float32)) * .5 + crack) * np.exp(-t * 2.6) * (1 - np.exp(-t * 30))).astype(np.float32)
def flame(d=1.0, seed=0): x = lpf(noise(d, seed), 40) * 6; t = T(d); return (x * (1 - np.exp(-t * 20)) * np.exp(-t * 2.5) * (1 + .4 * np.sin(t * 31))).astype(np.float32)
def rev(x, d): y = x[:int(d * SR)][::-1].copy(); return y * np.linspace(.15, 1, len(y)) ** 2
def zap(d=.4, f=300):
    t = T(d); ph = 2 * np.pi * np.cumsum(f * (1 + 2 * np.exp(-t * 12)) + 80 * np.sin(t * 90)) / SR
    return (np.sign(np.sin(ph)) * .3 * np.exp(-t * 7) * (1 - np.exp(-t * 500))).astype(np.float32)
def shing(d=.7, f=2400): t = T(d); return (ring(f, d, 4) * .6 + hp(noise(d, 9), 2) * np.exp(-t * 30) * .5).astype(np.float32)
def poof(d=.9, seed=0): t = T(d); return (lpf(noise(d, seed), 25) * 5 * (1 - np.exp(-t * 60)) * np.exp(-t * 4)).astype(np.float32)
def pit(name, rate): x = CL[name]; n = int(len(x) / rate); return np.interp(np.arange(n) * rate, np.arange(len(x)), x).astype(np.float32)
def rs(x, rate):
    if abs(rate - 1) < 1e-3: return x
    n = int(len(x) / rate); return np.interp(np.arange(n) * rate, np.arange(len(x)), x).astype(np.float32)
# ---- per-class style signature on every contact (g = gain) ----
SIG = {
 'archer': {
  'A': lambda t, g, s: [(glass(.9, s), t, .5 * g, 1), (ring(1760, 1.2, 4), t + .01, .18 * g, 1), (pit('t_acc_rune', 1.5), t, .25 * g, 1)],
  'B': lambda t, g, s: [(chime(1.4, 1046, s), t, .45 * g, 1), (ring(2093, 1.6, 2.5), t + .04, .12 * g, 1), (pit('t_acc_void', 1.4), t, .2 * g, 1)],
  'C': lambda t, g, s: [(wind(.9, s), t - .05, .7 * g, 1), (whoosh(.4, .08, .5, s), t, .5 * g, 1), (pit('t_parry_whip', 1.3), t, .25 * g, 1)]},
 'mage': {
  'A': lambda t, g, s: [(ring(523, 1.6, 2.2), t, .3 * g, 1), (ring(784, 1.4, 2.6), t + .02, .22 * g, 1), (ring(1046, 1.2, 3), t + .05, .15 * g, 1), (pit('t_acc_rune', 1.1), t, .35 * g, 1)],
  'B': lambda t, g, s: [(rev(CL['t_acc_void'], .45), t - .45, .55 * g, 1), (pit('t_acc_void', .85), t, .5 * g, 1), (thump(55, 22, .8), t, .7 * g, 1)],
  'C': lambda t, g, s: [(flame(1.1, s), t, .6 * g, 1), (sizzle(1.3, s), t + .02, .3 * g, 1), (pit('t_acc_molten', 1.15), t, .4 * g, 1)]},
 'warrior': {
  'A': lambda t, g, s: [(shing(.7, 1500), t, .3 * g, 1), (pit('w_hit', .95), t, .3 * g, 1), (whoosh(.3, .1, .7, s), t - .05, .35 * g, 1)],
  'B': lambda t, g, s: [(pit('w_lightning', 1.15 if g < 1 else .95), t, .5 * g, 1), (sizzle(.7, s), t + .02, .3 * g, 1), (zap(.25, 420), t, .2 * g, 1)],
  'C': lambda t, g, s: [(thump(60, 24, .7), t, .6 * g, 1), (pit('t_body_impact', 1.1), t, .35 * g, 1), (poof(.6, s), t, .3 * g, 1)]},
 'assassin': {
  'A': lambda t, g, s: [(shing(.8, 1800), t, .35 * g, 1), (pit('w_hit', .85), t, .4 * g, 1), (ring(330, 1, 3), t, .15 * g, 1)],
  'B': lambda t, g, s: [(rev(CL['t_acc_void'], .3), t - .3, .45 * g, 1), (poof(.8, s), t, .5 * g, 1), (pit('t_acc_void', 1.2), t, .3 * g, 1)],
  'C': lambda t, g, s: [(shing(.6, 3200), t, .45 * g, 1), (glass(.6, s), t + .01, .35 * g, 1), (click(.02), t, .5 * g, 1)]},
}
def HIT(cls, t, st, heavy=False, s=0):
    g = 1 if heavy else .6
    L = [(pit('w_hit_finisher' if heavy else 'w_hit', .9 if heavy else 1.05), t, .55 * g, 1), (click(), t, .5 * g, 1), (thump(70 if heavy else 100, 28, .55 if heavy else .3), t, (.85 if heavy else .5) * g, 1)]
    if heavy: L += [(pit('t_rod_hit', .8), t, .35, 1), (thump(52, 22, .9), t, .6, 1)]
    return L + SIG[cls][st](t, g, s)
S = lambda n, t, g=1, r=1: [(n, t, g, r)]
X = lambda x, t, g=1: [(x, t, g, 1)]
# ---- moves: (length, events(st)) ; contact times match HITS in the class modules ----
def arrow(t, st, s=0): return X(twang(98 + s * 7, .6), t, .55) + X(whoosh(.25, .1, .6, s), t + .01, .45) + S('w_swing_light', t, .3, 1.5)
MOVES = {
 'archer': {
  'AR1': (2.6, lambda st: arrow(.32, st, 0) + HIT('archer', .5, st, False, 0) + arrow(.68, st, 1) + HIT('archer', .86, st, False, 1) + S('t_charge_rumble', .9, .35, 1.7) + X(rev(CL['w_whirl_charge'], .5), .9, .4) + arrow(1.38, st, 2) + X(whoosh(.25, .1, .8, 11), 1.46, .5) + SIG['archer'][st](1.46, .5, 4) + HIT('archer', 1.62, st, True, 2)),
 'AR2': (3.2, lambda st: S('t_charge_rumble', .2, .55, 1.4) + X(rev(CL['w_whirl_charge'], 1.0), .25, .5) + X(chime(.4, 660, 1), .55, .25) + X(chime(.4, 990, 2), .9, .3) + arrow(1.25, st, 3) + S('w_lightning', 1.26, .35, 1.3) + sum([HIT('archer', h, st, i == 2, i) for i, h in enumerate([1.32, 1.4, 1.5])], []) + X(thump(70, 30, .6), 1.3, .5) + sum([X(click(.02), 2.25 + i * .08, .5) + HIT('archer', 2.25 + i * .08, st, False, 5 + i) for i in range(3)], [])),
 'AR3': (3.1, lambda st: arrow(.4, st) + S('t_chain_throw', .6, .5, 1.4) + HIT('archer', .78, st, False) + X(whoosh(.5, .02, .2, 3), .8, .6) + S('t_chain_latch', 1.0, .5, 1.1) + S('t_stun', 1.3, .35, 1.1) + X(rev(CL['w_whirl_charge'], .5), 1.8, .4) + HIT('archer', 2.3, st, True, 4) + X(thump(60, 25, .7), 2.3, .6)),
 'AR4': (3.4, lambda st: arrow(.32, st) + X(wind(2.6, 4), .6, .3) + sum([X(whoosh(.3, .1, .7, int(h * 10)), h - .2, .4) + HIT('archer', h, st, False, i) + sum([X(click(.015), h + k * .04, .3) for k in range(6)], []) for i, h in enumerate([.95, 1.45, 1.95])], []) + X(rev(CL['w_whirl_charge'], .4), 2.15, .4) + HIT('archer', 2.55, st, True, 5) + X(thump(65, 25, .7), 2.55, .6)),
 'AR5': (2.5, lambda st: X(whoosh(.5, .03, .4, 5), .18, .7) + S('w_lunge', .2, .6, 1.2) + SIG['archer'][st](.3, .5, 1) + arrow(.48, st, 2) + HIT('archer', .62, st, False, 2) + X(thump(120, 50, .25), .78, .5) + X(click(.02), 1.2, .5) + HIT('archer', 1.25, st, True, 3) + X(thump(60, 25, .6), 1.25, .6)),
 'AR6': (2.7, lambda st: sum([X(twang(95 + i * 9, .5), .45 + i * .005, .25) for i in range(5)], []) + X(whoosh(.35, .08, .6, 6), .46, .6) + HIT('archer', .66, st, True) + S('w_hit', .68, .3, 1.15) + sum([X(whoosh(.18, .2, .9, 20 + i), .76 + i * .04, .3) + HIT('archer', .98 + i * .03, st, False, 3 + i) for i in range(3)], []) + X(wind(1.4, 9), 1.0, .2)),
 'AR7': (3.3, lambda st: S('t_charge_rumble', .1, .3, 1.6) + arrow(.7, st, 2) + HIT('archer', .86, st, True) + X(chime(1.2, 520, 4), .95, .3) + sum([HIT('archer', h, st, False, 4 + i) for i, h in enumerate([1.05, 1.2, 1.32])], []) + S('t_body_impact', 1.5, .45, .9) + HIT('archer', 1.5, st, False, 8) + X(whoosh(.5, .05, .5, 7), 1.6, .45) + HIT('archer', 2.1, st, True, 3)),
 'AR8': (4.0, lambda st: S('t_charge_rumble', 0, .3, 1.6) + arrow(.4, st) + X(wind(3, 8), .7, .4) + sum([X(click(.015), 1 + k * .08, .25) for k in range(24)], []) + sum([HIT('archer', h, st, False, i) for i, h in enumerate([1.1, 1.6, 2.1])], []) + X(rev(CL['w_whirl_charge'], .45), 2.6, .5) + HIT('archer', 3.05, st, True, 5) + X(thump(55, 22, .9), 3.05, .7)),
 },
 'mage': {
  'MG1': (2.7, lambda st: X(chime(.6, 520, 1), .1, .2) + X(zap(.25, 500), .5, .35) + X(whoosh(.3, .1, .8, 2), .52, .5) + HIT('mage', .75, st, False) + X(rev(CL['t_acc_rune'], .5), .8, .35) + S('w_lightning', 1.28, .55, 1.1) + HIT('mage', 1.3, st, True) + X(glass(1.0, 4), 1.62, .4) + HIT('mage', 1.62, st, False, 1)),
  'MG2': (3.5, lambda st: S('t_charge_rumble', .05, .7, 1.1) + X(chime(1.2, 440, 2), .25, .25) + S('t_earth_slam', 1.08, .6, 1.2) + HIT('mage', 1.1, st, True) + X(flame(1.8, 3), 1.15, .3) + S('t_block', 2.2, .5, 1.1) + HIT('mage', 2.2, st, False, 1) + X(glass(1.0, 5), 2.85, .4) + HIT('mage', 2.85, st, False, 2)),
  'MG3': (3.1, lambda st: S('w_swing_light', .4, .4, .8) + X(whoosh(.3, .05, .5, 2), .42, .5) + HIT('mage', .7, st, True) + X(chime(1.0, 880, 3), .9, .25) + S('t_stun', 1.3, .35, 1.2) + X(glass(1.2, 4), 2.35, .45) + HIT('mage', 2.35, st, False, 1)),
  'MG4': (3.4, lambda st: S('t_charge_rumble', .05, .8, .9) + X(rev(CL['w_whirl_charge'], 1.3), .1, .6) + S('w_whirl_release', 1.38, .7, .9) + S('t_finisher_slam', 1.4, .7, 1.05) + HIT('mage', 1.4, st, True) + HIT('mage', 1.55, st, False, 2) + X(glass(1.0, 6), 2.4, .4) + HIT('mage', 2.4, st, False, 3)),
  'MG5': (2.3, lambda st: X(rev(CL['t_acc_void'], .3), .1, .5) + X(zap(.3, 500), .5, .4) + X(whoosh(.25, .2, .9, 3), .5, .5) + SIG['mage'][st](.62, .8, 3) + X(thump(140, 60, .2), .62, .5)),
  'MG6': (2.8, lambda st: X(chime(.8, 660, 1), .55, .3) + sum([X(zap(.25, 400 + i * 80), h - .05, .25) + HIT('mage', h, st, False, i) for i, h in enumerate([.95, 1.1, 1.25])], []) + S('w_lightning', 1.73, .5, 1) + HIT('mage', 1.75, st, True, 3)),
  'MG7': (3.7, lambda st: S('w_swing_light', .45, .4, .8) + HIT('mage', .75, st, False) + X(rev(CL['t_titan_spin'], 1.8), .85, .45) + X(wind(2.2, 5), .8, .4) + X(thump(40, 25, 2.0), .8, .3) + S('t_earth_slam', 2.98, .7, 1.0) + S('t_finisher_slam', 3.0, .6, .9) + HIT('mage', 3.0, st, True, 1) + X(glass(1.0, 7), 3.05, .35)),
  'MG8': (3.9, lambda st: S('t_charge_rumble', .1, .5, .8) + X(chime(.8, 330, 6), .25, .25) + X(whoosh(.85, .01, .25, 7), .85, .8) + S('t_earth_slam', 1.68, .9, .9) + S('t_finisher_slam', 1.7, .8, .85) + HIT('mage', 1.7, st, True) + X(flame(2.0, 8), 1.9, .4) + X(sizzle(1.8, 8), 2.0, .3)),
  'MG10': (3.9, lambda st: (lambda P: sum([X(zap(.05, 900 + j * 55), t0 + j * .07, .14) for (t0, n) in [(.3, P[0]), (1.65, P[1])] for j in range(n)], []) + X(chime(.6, 990, 4), .3 + P[0] * .07 + .15, .35) + X(whoosh(.3, .1, .8, 5), .3 + P[0] * .07 + .27, .45) + HIT('mage', 1.4, st, False, 1) + X(chime(.7, 1180, 6), 1.65 + P[1] * .07 + .15, .4) + X(whoosh(.35, .1, .8, 7), 1.65 + P[1] * .07 + .27, .5) + S('t_finisher_slam', 2.98, .7, 1.05) + HIT('mage', 3.0, st, True, 2) + X(glass(.8, 9), 3.02, .35) + S('t_block', 3.7, .4, 1.2))({'A': (6, 9), 'B': (6, 11), 'C': (9, 8)}[st])),
  'MG9': (4.7, lambda st: X(chime(.8, 330, 9), .2, .25) + X(zap(.25, 500), .5, .35) + X(whoosh(.3, .1, .8, 9), .5, .5) + S('t_charge_rumble', .6, .5, 1.0) + S('t_stun', .98, .5, 1.0) + S('t_block', 1.0, .5, .8) + HIT('mage', 1.0, st, True) + X(rev(CL['t_titan_spin'], 2.4), 1.05, .3) + sum([X(zap(.2, 600 + i * 60), h - .05, .3) + HIT('mage', h, st, False, i + 1) for i, h in enumerate([1.6, 2.1, 2.6, 3.1])], []) + X(whoosh(.3, .02, .5, 11), 3.45, .7) + S('t_earth_slam', 3.73, .9, .95) + S('t_finisher_slam', 3.75, .8, .9) + HIT('mage', 3.75, st, True, 5) + X(glass(1.2, 12), 3.78, .5) + X(flame(1.0, 13), 3.9, .35) + X(sizzle(.9, 13), 3.95, .25)),
 },
 'warrior': {
  'WN1': (2.7, lambda st: S('w_swing_light', .25, .5, 1.05) + HIT('warrior', .42, 'A', False, 0) + S('w_swing_light', .66, .5, .95) + HIT('warrior', .82, 'A', False, 1) + S('w_lunge', 1.0, .35, 1.2) + S('w_swing_heavy', 1.12, .6, 1.0) + HIT('warrior', 1.3, 'A', True, 2)),
  'WN3': (2.6, lambda st: S('w_whirl_charge', .05, .6, 1.0) + sum([X(click(.02), .15 + i * .1, .15) for i in range(7)], []) + S('w_whirl_release', .88, .8, 1.0) + HIT('warrior', 1.0, 'A', False, 3) + HIT('warrior', 1.25, 'A', True, 4) + X(thump(60, 25, .6), 1.62, .6)),
  'WN4': (2.6, lambda st: X(rev(CL['w_whirl_charge'], .5), .1, .4) + S('w_lunge', .6, .8, 1.0) + X(whoosh(.35, .1, .8, 31), .6, .6) + HIT('warrior', .72, 'A', True, 5) + X(poof(.6, 32), .85, .5) + X(sizzle(.5, 33), .9, .25)),
  'WN5': (2.4, lambda st: S('w_guard_raise', .0, .6, 1.0) + S('w_block', .7, .8, 1.0) + X(thump(90, 40, .3), .7, .5) + S('w_block', 1.4, .8, .95) + X(thump(90, 40, .3), 1.4, .5)),
  'WN6': (2.4, lambda st: X(whoosh(.3, .1, .6, 34), .4, .4) + S('w_parry', .62, .9, 1.0) + X(shing(.9, 2600), .62, .4) + X(thump(70, 30, .5), .62, .6) + S('w_swing_light', 1.05, .5, 1.0) + HIT('warrior', 1.2, 'A', False, 6) + S('w_stun', 1.0, .3, 1.0)),
  'WCRY': (2.6, lambda st: X(thump(80, 30, .4), .45, .7) + S('t_charge_rumble', .5, .5, .9) + X(rev(CL['w_whirl_charge'], .4), .15, .35) + X(thump(45, 20, 1.2), .55, .7) + X(wind(1.5, 35), .55, .5) + X(flame(1.4, 36), .7, .35)),
  'WSKY': (3.0, lambda st: X(thump(70, 30, .3), .55, .5) + X(whoosh(.5, .03, .4, 37), .55, .6) + X(chime(1.0, 660, 6), .8, .3) + S('w_swing_heavy', 1.05, .6, .9) + HIT('warrior', 1.25, 'A', True, 7) + S('t_earth_slam', 1.25, .8, .95) + X(thump(40, 18, 1.4), 1.25, .8)),
  'WB': (2.7, lambda st: S('w_swing_light', .25, .5, 1.05) + HIT('warrior', .42, st, False, 0) + S('w_swing_light', .66, .5, .95) + HIT('warrior', .82, st, False, 1) + S('w_swing_heavy', 1.12, .6, 1.0) + HIT('warrior', 1.3, st, True, 2) + WBX[st]()),
 },
 'assassin': {
  'AS1': (2.2, lambda st: sum([S('w_swing_light', h - .1, .45, 1.3 + .05 * (i % 2)) + HIT('assassin', h, st, i == 3, i) for i, h in enumerate([.3, .55, .8, 1.05])], [])),
  'AS2': (2.8, lambda st: X(rev(CL['w_whirl_charge'], .6), .02, .45) + X(whoosh(.4, .05, .6, 2), .62, .7) + S('w_lunge', .64, .5, 1.3) + S('w_swing_heavy', .95, .5, 1.2) + HIT('assassin', 1.05, st, True) + S('t_body_impact', 1.1, .35, 1.3)),
  'AS3': (3.2, lambda st: X(poof(1.2, 3), .3, .9) + X(whoosh(.5, .02, .3, 4), .3, .6) + SIG['assassin'][st](.32, .8, 1) + X(wind(2, 6), .6, .25) + X(poof(.6, 5), 2.5, .5)),
  'AS4': (2.4, lambda st: X(whoosh(.4, .05, .6, 2), .18, .7) + S('w_lunge', .2, .5, 1.4) + S('t_chain_latch', .62, .5, 1.5) + HIT('assassin', .62, st, False) + X(click(.02), .75, .3) + X(click(.02), .85, .3) + X(thump(130, 60, .2), .95, .4)),
  'AS5': (2.6, lambda st: X(whoosh(.3, .1, .9, 3), .28, .8) + HIT('assassin', .42, st, False) + X(rev(CL['t_acc_rune'], .5), .78, .35) + S('w_swing_heavy', 1.18, .5, 1.25) + HIT('assassin', 1.3, st, True) + S('w_hit_finisher', 1.3, .35, 1.1)),
  'AS6': (2.8, lambda st: S('w_swing_light', .4, .5, 1.1) + sum([X(whoosh(.2, .15, .9, i), .45 + i * .015, .25) for i in range(5)], []) + sum([HIT('assassin', .62 + i * .02, st, i == 1, i) for i in range(3)], []) + X(sizzle(1.4, 2), .8, .25) + X(poof(.6, 2), 1.6, .4)),
  'AS7': (2.9, lambda st: X(rev(CL['t_acc_void'], .4), .05, .4) + X(zap(.2, 600), .45, .3) + X(whoosh(.2, .2, .9, 5), .5, .6) + S('w_swing_heavy', .66, .6, 1.15) + HIT('assassin', .75, st, True) + S('t_finisher_slam', .76, .4, 1.3) + S('t_body_impact', 1.6, .5, 1.1) + X(poof(.9, 7), 1.6, .5) + X(chime(.8, 1320, 3), 2.2, .3)),
 },
}
# Warrior WB takes: A storm crescents (wave launch whoosh + 3 cuts), B thunder (sky bolts + storm pillar), C earth breaker (slam rumble + slabs)
WBX = {'A': lambda: X(whoosh(.6, .03, .5, 21), 1.36, .6) + sum([X(shing(.4, 2000 + i * 300), 1.56 + i * .05, .25) for i in range(3)], []) + S('w_whirl_release', 1.5, .35, 1.2),
       'B': lambda: X(sizzle(1.4, 22), .05, .15) + S('w_lightning', 1.05, .45, 1.05) + S('w_lightning', 1.3, .7, .85) + X(thump(45, 20, 1.2), 1.3, .7) + X(sizzle(1.2, 23), 1.35, .3),
       'C': lambda: S('t_earth_slam', 1.3, .8, 1.0) + sum([X(thump(90 - i * 6, 30, .35), 1.3 + i * .045, .3) for i in range(7)], []) + S('t_charge_rumble', 1.35, .3, 1.1) + X(poof(1, 24), 1.4, .4)}
# Assassin v2 takes: extra layers per take (A blood, B shadow chains, C glass/time) on top of the move bed
CHN = lambda t, g=.5: S('t_chain_latch', t, g, 1.2)
GLS = lambda t, g=.4, s=0: X(glass(.6, s), t, g)
ASX = {
  'AS1': {'A': lambda: sum([X(sizzle(.4, i), h + .05, .2) for i, h in enumerate([.3, .55, .8])], []) + X(rev(CL['t_acc_void'], .3), .78, .35),
          'B': lambda: sum([CHN(h + .08, .4) for h in [.3, .55, .8]], []) + X(thump(60, 25, .6), 1.1, .6),
          'C': lambda: X(rev(CL['w_whirl_charge'], .25), .05, .3) + sum([GLS(h, .3, i) for i, h in enumerate([.3, .55, .8])], []) + X(shing(.8, 3200), 1.05, .4)},
  'AS2': {'A': lambda: X(whoosh(.5, .05, .5, 7), .62, .5) + X(sizzle(.6, 3), 1.08, .25),
          'B': lambda: X(poof(.8, 4), .6, .5) + X(rev(CL['t_acc_void'], .4), .65, .4) + X(poof(.6, 6), .95, .45),
          'C': lambda: sum([GLS(.62 + i * .14, .35, i) + X(click(.02), .62 + i * .14, .4) for i in range(3)], [])},
  'AS3': {'A': lambda: X(sizzle(1.4, 2), .4, .2),
          'B': lambda: sum([X(poof(.5, 8 + i), .5 + i * .1, .3) for i in range(3)], []) + sum([X(poof(.6, 11 + i), d, .45) for i, d in enumerate([1.3, 1.75, 2.2])], []),
          'C': lambda: X(shing(.6, 4000), .32, .45) + X(chime(1.2, 1760, 4), .4, .2)},
  'AS4': {'A': lambda: sum([X(click(.03), .55 + j * .1, .5) for j in range(4)], []),
          'B': lambda: CHN(.18, .5) + CHN(.35, .6) + X(whoosh(.6, .02, .3, 9), .4, .5),
          'C': lambda: sum([GLS(tb, .25, i) for i, tb in enumerate([.2, .32, .5, .62, .74])], []) + X(shing(.6, 3000), .95, .35)},
  'AS5': {'A': lambda: X(sizzle(.8, 5), .9, .2),
          'B': lambda: X(whoosh(.3, .1, .8, 12), .6, .4) + CHN(.75, .5) + X(poof(.5, 13), .9, .4),
          'C': lambda: GLS(.45, .3, 7) + X(shing(.5, 2600), 1.28, .35)},
  'AS6': {'A': lambda: sum([X(sizzle(.3, 20 + i), 1.0 + i * .3, .15) for i in range(3)], []) + X(poof(.6, 21), 1.6, .3),
          'B': lambda: CHN(.8, .5) + CHN(.95, .4) + S('t_chain_latch', 1.6, .6, .9) + X(thump(70, 30, .5), 1.9, .6),
          'C': lambda: X(whoosh(.3, .1, .7, 14), .1, .4) + X(chime(.6, 1320, 5), .45, .25) + sum([GLS(.62 + i * .02, .2, 30 + i) for i in range(4)], [])},
  'AS7': {'A': lambda: X(sizzle(1.0, 9), .8, .25),
          'B': lambda: CHN(.4, .5) + CHN(.5, .4) + X(thump(55, 22, .8), .76, .6),
          'C': lambda: sum([X(shing(.3, 2400 + i * 300), .76 + i * .05, .18) for i in range(6)], [])},
}
for _m, (_L, _f) in list(MOVES['assassin'].items()):
    MOVES['assassin'][_m] = (_L, (lambda f, m: lambda st: f(st) + ASX[m][st]())(_f, _m))

# Tank TN1-8 (12-04 class-engine port): the approved Tank v2 bed (body + style-C signature clips, aligned on their peak) plus a
# free depth pass; the Kenney layers of the Tank page are replaced by synthesis here.
def _pk(x): e = np.convolve(np.abs(x), np.ones(441) / 441, 'same'); return int(np.argmax(e)) / SR
TKEY = {'TN1': (1.25, 1.25), 'TN2': (.69, .69), 'TN3': (.53, .53), 'TN4': (1.42, 1.42), 'TN5': (.55, 2.76), 'TN6': (.42, .42), 'TN7': (.27, .27), 'TN8': (1.38, 1.38)}
THITS = {'TN1': [(.27, 0), (.64, 0), (1.27, 1)], 'TN2': [(.69, 0), (1.69, 0)], 'TN3': [(.53, 1)], 'TN4': [(1.42, 1)], 'TN5': [(.55, 0), (2.76, 1)], 'TN6': [(.42, 1)], 'TN7': [(.27, 1), (1.55, 0), (2.25, 0)], 'TN8': [(1.38, 1)]}
TLEN = {'TN1': 2.7, 'TN2': 2.8, 'TN3': 2.9, 'TN4': 3.6, 'TN5': 4.2, 'TN6': 2.6, 'TN7': 3.2, 'TN8': 3.8}
def TNEV(mid):
    kb, ks = TKEY[mid]; b = 't2_body_' + mid; g = 't2_sig_' + mid + '-C'
    L = [(b, max(0, kb - _pk(CL[b])), 1.0, 1), (g, max(0, ks - _pk(CL[g])), 1.0, 1)]
    for h, big in THITS[mid]: L += [(thump(52, 22, .9), h, .75, 1), (click(.02), h, .6, 1), (poof(.6, 3), h, .3, 1)] if big else [(click(.015), h, .45, 1), (thump(110, 45, .16), h, .4, 1)]
    return L
MOVES['tank'] = {m: (TLEN[m], (lambda mm: lambda st: TNEV(mm))(m)) for m in TLEN}
HITS = {'TN1': [(.27, 0), (.64, 0), (1.27, 1)], 'TN2': [(.69, 0), (1.69, 0)], 'TN3': [(.53, 1)], 'TN4': [(1.42, 1)], 'TN5': [(.55, 0), (2.76, 1)], 'TN6': [(.42, 1)], 'TN7': [(.27, 1), (1.55, 0), (2.25, 0)], 'TN8': [(1.38, 1)], 'WB': [(.42, 0), (.82, 0), (1.3, 1)], 'WN1': [(.42, 0), (.82, 0), (1.3, 1)], 'WN3': [(1.0, 0), (1.25, 1)], 'WN4': [(.72, 1)], 'WN5': [(.7, 0), (1.4, 0)], 'WN6': [(.62, 1), (1.2, 0)], 'WCRY': [(.55, 1)], 'WSKY': [(1.25, 1)], 'AR1': [(.5, 0), (.86, 0), (1.62, 1)], 'AR2': [(1.32, 0), (1.4, 0), (1.5, 1), (2.25, 0)], 'AR3': [(.78, 0), (2.3, 1)], 'AR4': [(.95, 0), (1.45, 0), (1.95, 0), (2.55, 1)], 'AR5': [(.62, 0), (1.25, 1)], 'AR6': [(.66, 1), (.98, 0)], 'AR7': [(.86, 1), (1.5, 0), (2.1, 1)], 'AR8': [(1.1, 0), (1.6, 0), (2.1, 0), (3.05, 1)],
        'MG1': [(.75, 0), (1.3, 1), (1.62, 0)], 'MG2': [(1.1, 1), (2.2, 0), (2.85, 0)], 'MG3': [(.7, 1), (2.35, 0)], 'MG4': [(1.4, 1), (1.55, 0), (2.4, 0)], 'MG5': [(.62, 0)], 'MG6': [(.95, 0), (1.1, 0), (1.25, 0), (1.75, 1)], 'MG7': [(.75, 0), (3.0, 1)], 'MG8': [(1.7, 1)], 'MG9': [(1.0, 1), (1.6, 0), (2.1, 0), (2.6, 0), (3.1, 0), (3.75, 1)], 'MG10': [(1.4, 0), (3.0, 1)],
        'AS1': [(.3, 0), (.55, 0), (.8, 0), (1.05, 1)], 'AS2': [(1.05, 1)], 'AS3': [(.32, 1)], 'AS4': [(.62, 0)], 'AS5': [(.42, 0), (1.3, 1)], 'AS6': [(.62, 1)], 'AS7': [(.75, 1)]}
def duck(out, mid):  # a short dip right before each contact: the hit reads louder
    e = np.ones(len(out), np.float32)
    for h, b in HITS[mid]:
        i1 = int(h * SR); i0 = max(0, i1 - int((.09 if b else .05) * SR)); e[i0:i1] = np.minimum(e[i0:i1], np.linspace(1, .45 if b else .65, i1 - i0))
    return out * e
meter = pyln.Meter(SR); rep = []
only = sys.argv[3] if len(sys.argv) > 3 else None
for cls, mv in MOVES.items():
    for mid, (L, fn) in mv.items():
        if only and not mid.startswith(only): continue
        for st in 'ABC':
            ev = fn(st)
            for v in range(3):
                rng = np.random.default_rng(abs(hash((mid, st, v))) % 2 ** 32); out = np.zeros(int((L + .7) * SR), np.float32)
                for src, t, g, r in ev:
                    x = CL[src] if isinstance(src, str) else src
                    x = rs(x, r * (1 + rng.uniform(-.06, .06)) if v else r); t = max(0, t + (rng.uniform(-.012, .012) if v else 0)); i = int(t * SR)
                    if i >= len(out): continue
                    x = x[:len(out) - i]; out[i:i + len(x)] += x * g * .5 * (rng.uniform(.9, 1.1) if v else 1)
                out = duck(out, mid); out = np.tanh(out * 1.35) / 1.35
                lo = meter.integrated_loudness(out.astype(np.float64)); out *= 10 ** ((-16 - lo) / 20)
                pk = np.abs(out).max(); lim = 10 ** (-1 / 20)
                if pk > lim: out *= lim / pk
                fn_ = f'{OUT}/{mid}-{st}-{v + 1}.mp3'
                subprocess.run(['ffmpeg', '-v', 'quiet', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-b:a', '64k', fn_], input=out.tobytes())
                rep.append((fn_, round(float(meter.integrated_loudness(out.astype(np.float64))), 1)))
        print(mid, flush=True)
json.dump(rep, open(f'{OUT}/report.json', 'w'), indent=0)
print(len(rep))

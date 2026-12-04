# Sound for the 3-look previews (now / classic Roblox / anime). NO new generations, no credits:
# now = the move's existing preview sound (cut from its current clip); anime = that sound + synthesized anime layers
# (rising pre-hit whoosh, hit-stop dropout, sharp crack + sub boom per hit); classic = simple old-Roblox-style synth
# (square-wave swoosh, noise "bonk", crunchy 8-bit boom on the big hit) with the original kept quiet underneath.
# Usage: python3 styles_mix.py <meta.json> <src dir with <ID>.wav> <silent mp4 dir> <out dir> <class>
import numpy as np, subprocess, os, sys, json, pyloudnorm as pyln
SR = 44100
meta = json.load(open(sys.argv[1])); SRC, SIL, OUT, CLS = sys.argv[2:6]; os.makedirs(OUT, exist_ok=True)
def load(p):
    raw = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', p, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout
    return np.frombuffer(raw, np.float32).copy()
T = lambda d: np.arange(int(d * SR)) / SR
rng = np.random.default_rng(7)
def noise(d): return rng.standard_normal(len(T(d))).astype(np.float32)
def lpf(x, n): return np.convolve(x, np.ones(n) / n, 'same').astype(np.float32)
def hp(x, n=6): return (x - lpf(x, n)).astype(np.float32)
def put(buf, x, t, g=1.):
    i = int(t * SR)
    if i < 0: x = x[-i:]; i = 0
    j = min(len(buf), i + len(x));
    if j > i: buf[i:j] += x[:j - i] * g
def boom(d=.6, f0=90, f1=32):
    t = T(d); f = f1 + (f0 - f1) * np.exp(-t * 8); return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5) * (1 - np.exp(-t * 300))).astype(np.float32)
def crack(d=.25):
    t = T(d); return (hp(noise(d), 3) * np.exp(-t * 28) * 1.4).astype(np.float32)
def shing(f=2400, d=.45):
    t = T(d); y = sum(a * np.sin(2 * np.pi * f * m * t) for m, a in [(1, 1), (1.51, .6), (2.33, .35)]); return (y * np.exp(-t * 9) * .35).astype(np.float32)
def riser(d=.3):
    t = T(d); n = noise(d); y = np.zeros_like(n); k = 3 + 30 * (t / d) ** 2
    out = lpf(n, 2) * (t / d) ** 2.2; return (hp(out, 4) * 1.1).astype(np.float32)
def square(f, t): return np.sign(np.sin(2 * np.pi * f * t))
def c_swoosh(d=.22):  # classic: band of noise sweeping down, a bit lo-fi
    t = T(d); n = noise(d); y = lpf(n, 3) * np.sin(np.pi * t / d) ** 2; return (y[::1] * .6).astype(np.float32)
def c_bonk(d=.16):
    t = T(d); f = 520 * np.exp(-t * 14) + 140; return (square(1, np.cumsum(f) / SR) * np.exp(-t * 22) * .28 + noise(d) * np.exp(-t * 50) * .25).astype(np.float32)
def c_boom(d=.9):  # old-Roblox-style explosion: crushed noise + low square drop
    t = T(d); n = noise(d); hold = 6; n = np.repeat(n[::hold], hold)[:len(t)]
    f = 110 * np.exp(-t * 3) + 30; return (lpf(n, 4) * np.exp(-t * 4.5) * .9 + square(1, np.cumsum(f) / SR) * np.exp(-t * 6) * .25).astype(np.float32)
def norm(y):
    m = pyln.Meter(SR); l = m.integrated_loudness(y.astype(np.float64)) if len(y) > SR * .4 else -20
    y = y * 10 ** ((-16 - l) / 20) if np.isfinite(l) else y; p = np.max(np.abs(y)) + 1e-9
    return (y * min(1, .89 / p)).astype(np.float32)
def write(y, path):
    subprocess.run(['ffmpeg', '-v', 'quiet', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'aac', '-b:a', '80k', path], input=y.astype(np.float32).tobytes())
for mid, m in meta.items():
    src = os.path.join(SRC, mid + '.wav'); n = int(m['len'] * SR)
    base = load(src) if os.path.exists(src) else np.zeros(n, np.float32); base = np.pad(base, (0, max(0, n - len(base))))[:n]
    hits = m['hits']; big = [h for h, b in hits if b] or [hits[-1][0]]
    # ANIME
    a = base * .8
    for h, b in hits:
        if b:
            put(a, riser(.32), h - .32, .5); s0, s1 = int((h - .07) * SR), int((h + .0) * SR); a[max(0, s0):max(0, s1)] *= .15  # hit-stop dropout
            put(a, crack(.3), h, .9); put(a, boom(.8, 100, 30), h, 1.); put(a, shing(1800, .6), h + .02, .6)
        else:
            put(a, crack(.12), h, .5); put(a, shing(2600 + 300 * (hits.index([h, b]) % 3), .3), h, .45); put(a, boom(.3, 120, 50), h, .4)
    # CLASSIC
    c = base * .22
    for h, b in hits:
        put(c, c_swoosh(.2), h - .18, .7)
        if b: put(c, c_boom(.9), h, 1.)
        else: put(c, c_bonk(), h, .9)
    for look, y in (('now', base), ('anime', a), ('classic', c)):
        tmp = f'/tmp/claude-0/sty/{CLS}_{mid}-{look}.m4a'; write(norm(y), tmp)
        sil = os.path.join(SIL, f'{CLS}_{mid}-{look}.silent.mp4')
        if not os.path.exists(sil): continue
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', sil, '-i', tmp, '-c:v', 'copy', '-c:a', 'copy', '-shortest', '-movflags', '+faststart', os.path.join(OUT, f'{CLS}_{mid}-{look}.mp4')], check=True)
    print('mixed', CLS, mid)

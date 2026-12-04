# Preview sound for the anime 3D VFX options (no credits, no new generations: Orel's 12-04 sound rule).
# Impacts are cut from our own existing clips (Tank + Warrior ElevenLabs SFX, as heard in the approved demo videos);
# whooshes, paper cracks, sub thumps and shimmer are synthesized here with numpy.
# Usage: python3 mix_anime.py <dir with tank-c-77a6ccf.wav and WN1-6_both_sides_47eb39a.wav> <out dir>
import numpy as np, subprocess, os, sys
SR = 44100; SRC, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True)
def load(p): return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'quiet', '-i', p, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True).stdout, np.float32).copy()
TK, WN = load(os.path.join(SRC, 'tank-c-77a6ccf.wav')), load(os.path.join(SRC, 'WN1-6_both_sides_47eb39a.wav'))
def cut(x, t, d=1.3): a = int((t - .02) * SR); y = x[a:a + int(d * SR)].copy(); y *= np.minimum(1, np.linspace(d, 0, len(y)) * 4); return y / (np.abs(y).max() + 1e-6)
HIT = {'big': cut(TK, 12.23), 'mid': cut(TK, 6.44), 'slash': cut(WN, 16.58, .9), 'heavy': cut(WN, 34.41), 'light': cut(WN, 13.15, .8)}
T = lambda d: np.arange(int(d * SR)) / SR
def noise(d, s=0): return np.random.default_rng(s).standard_normal(len(T(d))).astype(np.float32)
def whoosh(d=.4, f0=.03, f1=.35, s=0):
    x = noise(d, s); t = T(d); k = np.interp(t, [0, d * .6, d], [f0, f1, f0]); y = np.empty_like(x); a = b = 0.
    for i in range(len(x)): a += k[i] * (x[i] - a); b += k[i] * (a - b); y[i] = a - b
    return (y * np.sin(np.pi * t / d) ** 1.5 * 3).astype(np.float32)
def thump(f0=90, f1=32, d=.6): t = T(d); f = f1 + (f0 - f1) * np.exp(-t * 9); return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6) * (1 - np.exp(-t * 400))).astype(np.float32)
def crack(d=.12, s=1): t = T(d); x = noise(d, s); x = x - np.convolve(x, np.ones(6) / 6, 'same'); return (x * np.exp(-t * 45)).astype(np.float32)
def shimmer(f=1200, d=1.0): t = T(d); return (sum(a * np.sin(2 * np.pi * f * m * t + 3 * np.sin(2 * np.pi * 7 * t)) for m, a in [(1, 1), (1.5, .5), (2.01, .35), (3.2, .2)]) * np.exp(-t * 3.5) * (1 - np.exp(-t * 300))).astype(np.float32)
def rise(d=.6, f0=200, f1=900): t = T(d); f = f0 + (f1 - f0) * (t / d) ** 2; return (np.sin(2 * np.pi * np.cumsum(f) / SR) * (t / d) ** 1.5 * .5).astype(np.float32)
EV = {  # real-time seconds in the rendered clip (see anime.js events + slow motion)
 'warrior': dict(L=2.9, sw=[(.36, .3)], hit=[(.62, 'heavy', 1)]),
 'tank': dict(L=3.1, sw=[(.25, .62)], hit=[(.85, 'big', 1), (1.66, 'mid', .45)]),
 'archer': dict(L=2.9, charge=(.15, .57), sw=[(.7, .3)], hit=[(.98, 'mid', .9)]),
 'mage': dict(L=3.1, charge=(.2, .6), sw=[(.78, .36)], hit=[(1.12, 'big', 1)]),
 'assassin': dict(L=2.8, sw=[(.5, .18)], hit=[(.62, 'slash', .8), (.72, 'slash', .7), (1.03, 'heavy', 1)]),
}
def add(buf, x, t, g=1.): a = int(t * SR); n = min(len(x), len(buf) - a); buf[a:a + n] += x[:n] * g if n > 0 else 0
for cls, e in EV.items():
    for st in 'ABC':
        b = np.zeros(int((e['L'] + .3) * SR), np.float32)
        for i, (t, d) in enumerate(e['sw']): add(b, whoosh(d, s=i + ord(st)), t, .55)
        if 'charge' in e: t0, d = e['charge']; add(b, rise(d, 220 if st != 'C' else 400, 900 if st != 'C' else 1800), t0, .35)
        for t, k, g in e['hit']:
            add(b, HIT[k], t, g)
            if st == 'A': add(b, crack(), t, .45 * g)  # paper/ink snap
            if st == 'B': add(b, thump(), t, .7 * g); add(b, whoosh(.25, .2, .02, 9)[::-1].copy(), max(0, t - .25), .35 * g)  # manga sub + reverse suck-in
            if st == 'C': add(b, shimmer(1500 if cls != 'tank' else 700), t, .3 * g); add(b, thump(70, 28, .5), t, .45 * g)
        b /= np.abs(b).max() / .89
        p = os.path.join(OUT, f'{cls}-{st}.wav'); import wave
        with wave.open(p, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((b * 32767).astype(np.int16).tobytes())
        print(p)

# Archer AR1-AR8 (style B starfall, sapphire): realistic rebuild, real recordings only (Orel 12-09).
# One file per move per phase: <ar>-windup runs on the sample clock from t=0 (WindupAt = 0) up to the big hit;
# <ar>-hit starts at the big hit (HitPeak). Physical sources: wooden bow limbs creak, leather grip, string snap
# (leather belt snap + fast stick swish), arrow flight (stick/whip swishes), arrows into bodies (owner stab
# recordings + axe chop into wood), ground detonations (stone crash, natural hit, rubble pitched down),
# weight = recorded low hit on the mono sub bus. No synth, no AI bed, no glass pings.
import json, os, random
os.makedirs('recipes', exist_ok=True)
def L(name, path, at, db, bus='main', dur=None, start=0.0, chain=None, ch=1, pitch=0.0, role='body', onset=True):
    s = {'gen': 'sample', 'path': path, 'start': start}
    if dur: s['dur'] = dur
    if ch == 2: s['channels'] = 2
    if pitch: s['pitch_st'] = pitch
    d = {'name': name, 'role': role, 'bus': bus, 'at': round(at, 3), 'gain_db': db, 'source': s,
         'chain': (chain or []) + [{'op': 'fade', 'in': 0.002, 'out': 0.12}], 'recording_kind': 'real'}
    if onset: d['anchor'] = 'onset'
    return d
CRUMBLE = [{'op': 'lowpass', 'freq': [[0, 14000], [0.25, 9000], [1.2, 5000]]}]
BUSES = {
 'sub': {'mono': True, 'chain': [{'op': 'lowpass', 'freq': 110, 'order': 4}]},
 'main': {'chain': [{'op': 'highpass', 'freq': 45}, {'op': 'reverb', 'decay': 0.7, 'predelay_ms': 10, 'damp_hz': 9500, 'wet': 0.08, 'early': 0.7, 'lowcut_hz': 300}]},
}
def recipe(name, dur, hit_t, layers):
    seen = {}
    for d in layers:
        n = d['name']; seen[n] = seen.get(n, 0) + 1
        if seen[n] > 1: d['name'] = f"{n} {seen[n]}"
    beats = [{'t': hit_t, 'name': 'hit', 'hit': True}] if hit_t is not None else []
    return {'name': name, 'duration': dur, 'seed': abs(hash(name)) % 997, 'fade_out': 0.2, 'tags': ['organic', 'realistic'],
            'variation': {'time_ms': 5, 'gain_db': 1.5, 'pitch_st': 0.8}, 'beats': beats, 'buses': BUSES,
            'master': {'chain': [], 'target_lufs': -15, 'ceiling_db': -1.0, 'mono_lows_hz': 120, 'clip': True},
            'layers': layers}
F, K = 'freesound/', 'kenney/'
CREAK1, CREAK2, CREAK3 = K+'rpg_creak1.ogg', K+'rpg_creak2.ogg', K+'rpg_creak3.ogg'
GRIP, GRIP2, BELT, BELT2 = K+'rpg_handleSmallLeather.ogg', K+'rpg_handleSmallLeather2.ogg', K+'rpg_beltHandle1.ogg', K+'rpg_beltHandle2.ogg'
CHOP, PLANK = K+'rpg_chop.ogg', K+'impact_impactPlank_medium_00%d.ogg'
CLOTH, FLAPS = F+'fs494791.mp3', F+'fs844390.mp3'
SNAP, SWISH, SWISHES, CURVE, SWOOSH, WHOOSH, GUST = F+'fs393811.mp3', F+'fs742903.mp3', F+'fs855286.mp3', F+'fs614169.mp3', F+'fs263595.mp3', F+'fs449994.mp3', F+'fs738085.mp3'
STICK = F+'fs485277.mp3'
STAB = 'owner-impact/impact_stab_0%d.wav'
BODY, HEAVY = 'owner-impact/impact_body_01.wav', 'owner-combat/combat_heavy_%02d.wav'
BIG, TAIL, ROLL = 'owner-impact/impact_big_01.wav', 'owner-impact/impact_tail_01.wav', 'owner-impact/impact_roll_01.wav'
STONE, NATHIT, RUBBLE, ROCK = F+'fs711657.mp3', F+'fs701309.mp3', F+'fs691985.mp3', F+'fs385938.mp3'
SLIDE, SKID, STEP, LAND, LAND2, JUMP = F+'fs584322.mp3', F+'fs584323.mp3', F+'fs517124.mp3', F+'fs646661.mp3', F+'fs646662.mp3', F+'fs572459.mp3'
MEAT, FALL = F+'fs779805.mp3', F+'fs614064.mp3'
R = {}
rnd = random.Random(7)
def draw(t, db=-12, big=False):
    out = [L('bow limbs bend: wood creak', CREAK2 if big else CREAK1, t, db, dur=0.7 if big else 0.5, onset=False),
           L('grip tightens: leather', GRIP, t + 0.03, db - 6, dur=0.3)]
    return out
def release(t, db=-6, big=False):
    out = [L('string snaps: leather snap', BELT if big else BELT2, t, db, dur=0.25),
           L('arrow leaves: fast swish', SNAP, t + 0.01, db - 2, dur=0.25)]
    if big: out.append(L('heavy shot: stick swing', STICK, t + 0.01, db - 3, dur=0.5))
    return out
def thunk(t, db=-8, i=1):
    return [L('arrow lands: stab', STAB % (1 + i % 4), t, db, dur=0.25),
            L('arrow bites: chop into wood', CHOP, t + 0.004, db - 4, dur=0.35)]
def stake(t, db=-13, i=0):
    return [L('arrow into the ground: stab', STAB % (1 + i % 4), t, db, dur=0.2, pitch=rnd.uniform(-2, 1)),
            L('ground: earth thud', LAND, t + 0.005, db - 6, dur=0.25)]
def body(t, db=-10, n=4):
    return [L('body hit: recorded impact', HEAVY % n, t + 0.02, db, dur=0.6)]
def sub(t, db=-8):
    return [L('weight: recorded low hit', BIG, t + 0.01, db, bus='sub', dur=1.0)]
def crumble(name, at, db, pitch=-5, dur=1.0):
    return L(name, RUBBLE, at, db, dur=dur, pitch=pitch, chain=CRUMBLE, ch=2, role='debris')
# ---- AR1 triple shot -> split -> detonation (big hit at 1.63) ----
R['ar1-windup'] = recipe('ar1-windup', 1.6, None,
    draw(0.0) + release(0.32) + thunk(0.5, -9, 1) +
    draw(0.45, -14) + release(0.68) + thunk(0.86, -9, 2) +
    draw(0.9, -10, True) + [L('charge: second creak', CREAK3, 1.1, -12, dur=0.35, onset=False),
                            L('charge: air gathers', WHOOSH, 0.95, -20, dur=0.45, ch=2, onset=False)] +
    release(1.38, -5, True) + [L('split: three arrows whip apart', SWISHES, 1.46, -10, dur=0.3)])
R['ar1-hit'] = recipe('ar1-hit', 1.4, 0.02,
    thunk(0.0, -4, 1) + thunk(0.015, -7, 3) + thunk(0.03, -5, 2) + body(0.0, -6, 13) + sub(0.0, -9) +
    [L('room tail', TAIL, 0.08, -18, dur=1.0, ch=2)])
# ---- AR2 piercing shot: file 0 = sample 0.2 (charge start); release at 1.05, pierces 1.12/1.20, big at 1.30 ----
R['ar2-windup'] = recipe('ar2-windup', 1.28, None,
    [L('charge: limbs bend far', CREAK2, 0.0, -11, dur=0.8, onset=False), L('charge: grip', GRIP, 0.05, -16, dur=0.3),
     L('charge: limbs strain', CREAK1, 0.35, -11, dur=0.5, pitch=-2, onset=False), L('charge: last strain', CREAK3, 0.72, -10, dur=0.33, pitch=-3, onset=False),
     L('charge: body sets', CLOTH, 0.1, -15, dur=0.8, onset=False)] +
    release(1.05, -3, True) + [L('huge arrow tears the air', SWOOSH, 1.06, -7, dur=0.6)] +
    thunk(1.12, -7, 1) + body(1.12, -11, 10) + thunk(1.2, -7, 2) + body(1.2, -11, 12))
R['ar2-hit'] = recipe('ar2-hit', 1.6, 0.02,
    thunk(0.0, -3, 3) + body(0.0, -5, 22) + sub(0.0, -8) +
    [L('trench: ground breaks', NATHIT, 0.04, -9, dur=1.0, pitch=-5), crumble('trench debris', 0.15, -12, dur=0.9)] +
    [x for i in range(3) for x in thunk(0.75 + i * 0.08, -11, i)] +
    [L('room tail', TAIL, 0.08, -18, dur=1.0, ch=2)])
# ---- AR4 arrow rain: up-shot 0.32, sky opens 0.6, waves 0.95 / 1.45 / 1.95, detonation 2.57 ----
w4 = draw(0.0) + release(0.32, -6, True) + [L('arrow climbs: long swish', CURVE, 0.34, -10, dur=0.5),
    L('sky opens: wind gust', GUST, 0.6, -13, dur=1.9, ch=2, onset=False)]
for wv in (0.95, 1.45, 1.95):
    w4.append(L('wave falls: swishes', SWISHES, wv - 0.22, -14, dur=0.3, start=rnd.uniform(0, 2.5)))
    for i in range(6):
        w4 += stake(wv + rnd.uniform(-0.07, 0.07), -15 + (3 if i == 0 else 0), i)
    w4 += body(wv, -14, 3)
R['ar4-windup'] = recipe('ar4-windup', 2.5, None, w4)
R['ar4-hit'] = recipe('ar4-hit', 1.8, 0.02,
    [L('fence bursts: stone crash', STONE, 0.0, -3, dur=1.4, pitch=-4), L('detonation: natural hit', NATHIT, 0.02, -7, dur=1.3, pitch=-3)] +
    sub(0.0, -5) + [x for i in range(5) for x in stake(0.01 + i * 0.02, -14, i)] +
    [crumble('debris: rubble', 0.1, -11, dur=1.4), L('room tail', TAIL, 0.08, -17, dur=1.2, ch=2)])
# ---- AR5 back leap: take-off 0.22, aerial shot 0.48 -> 0.62, land 0.78, trap erupts 1.27 ----
R['ar5-windup'] = recipe('ar5-windup', 1.22, None,
    [L('take-off: foot push', JUMP, 0.2, -9, dur=0.4), L('take-off: cloth flaps', FLAPS, 0.22, -13, dur=0.55, start=0.5, ch=2, onset=False),
     L('leap: body through air', SWOOSH, 0.24, -11, dur=0.5), L('trap drops: leather', K+'rpg_dropLeather.ogg', 0.3, -13, dur=0.4)] +
    draw(0.34, -14) + release(0.48) + thunk(0.62, -8, 2) +
    [L('lands: feet', LAND2, 0.78, -7, dur=0.6), L('lands: cloth settles', CLOTH, 0.8, -14, dur=0.5, onset=False)])
R['ar5-hit'] = recipe('ar5-hit', 1.6, 0.02,
    [L('trap erupts: stone crash', STONE, 0.0, -3, dur=1.3, pitch=-5), L('eruption: natural hit', NATHIT, 0.01, -6, dur=1.0, pitch=-3)] +
    body(0.0, -8, 17) + sub(0.0, -6) + [crumble('debris: rubble', 0.12, -12, dur=1.2), L('room tail', TAIL, 0.08, -18, dur=1.0, ch=2)])
# ---- AR6 fan volley: spin 0.12, release 0.45, hits 0.66+, ricochets 0.98+ ----
R['ar6-windup'] = recipe('ar6-windup', 0.62, None,
    [L('spin: cloth', CLOTH, 0.1, -13, dur=0.4, onset=False), L('spin: body turns', SWISH, 0.14, -15, dur=0.3)] +
    draw(0.2, -13) + release(0.45, -4, True) +
    [L('five arrows: swishes', SWISHES, 0.46 + i * 0.012, -12 - i, dur=0.25, start=i * 0.6) for i in range(3)])
R['ar6-hit'] = recipe('ar6-hit', 1.1, 0.02,
    [x for i in range(3) for x in thunk(i * 0.012, -6 - i, i)] + body(0.0, -9, 4) + sub(0.0, -12) +
    [L('ricochet: arrow whips back', SNAP, 0.08 + i * 0.04, -14, dur=0.2) for i in range(3)] +
    [x for i in range(3) for x in thunk(0.31 + i * 0.03, -10, i + 1)] +
    [L('room tail', TAIL, 0.05, -19, dur=0.8, ch=2)])
# ---- AR7 hunter's mark: charge 0.1-0.7, curved shot lands 0.87 (big), death 1.5, mark jumps 1.6-2.1 ----
R['ar7-windup'] = recipe('ar7-windup', 0.82, None,
    draw(0.1, -11, True) + [L('aim holds: limbs strain', CREAK3, 0.45, -13, dur=0.3, pitch=-2, onset=False),
                            L('aim: breath of cloth', CLOTH, 0.2, -17, dur=0.5, onset=False)] +
    release(0.7, -5) + [L('arrow curves: long swish', CURVE, 0.71, -9, dur=0.4)])
R['ar7-hit'] = recipe('ar7-hit', 2.0, 0.02,
    thunk(0.0, -4, 2) + body(0.0, -7, 10) + sub(0.0, -11) +
    [x for i, t in enumerate((0.18, 0.33, 0.45)) for x in thunk(t, -11, i)] +
    body(0.63, -7, 22) + [L('the marked one falls', FALL, 0.66, -10, dur=0.9)] +
    [L('mark jumps: swoosh', SWOOSH, 0.74, -11, dur=0.5)] + thunk(1.23, -6, 3) + body(1.23, -9, 13) +
    [L('room tail', TAIL, 0.05, -19, dur=0.8, ch=2)])
# ---- AR8 arrow storm: charge 0-0.4, up-shot 0.4, vortex 0.7-3.3, rain 1.0-2.9, finisher 3.07 ----
w8 = draw(0.0, -10, True) + release(0.4, -4, True) + [L('arrow climbs: long swish', CURVE, 0.42, -9, dur=0.5),
    L('storm: wind gust', GUST, 0.7, -12, dur=2.3, ch=2, onset=False), L('storm turns: air rush', WHOOSH, 1.0, -15, dur=2.0, ch=2, onset=False)]
for i in range(24):
    w8 += stake(1.0 + i / 24 * 1.9 + rnd.uniform(0, 0.08), -16, i)
for t in (1.1, 1.6, 2.1):
    w8 += thunk(t, -9, int(t * 10)) + body(t, -12, 3)
w8 += [L('finisher falls: heavy swoosh', SWOOSH, 2.62, -9, dur=0.4, pitch=-4)]
R['ar8-windup'] = recipe('ar8-windup', 3.0, None, w8)
R['ar8-hit'] = recipe('ar8-hit', 2.2, 0.02,
    [L('giant arrow lands: stone crash', STONE, 0.0, -2, dur=1.8, pitch=-5), L('ground breaks: natural hit', NATHIT, 0.02, -6, dur=1.6, pitch=-4)] +
    thunk(0.0, -6, 1) + sub(0.0, -4) + [L('ground roll', ROLL, 0.05, -11, bus='sub', dur=1.2)] +
    [crumble('debris: rubble', 0.12, -9, dur=1.8), L('room tail', TAIL, 0.08, -16, dur=1.4, ch=2)])
for n, g in (('ar6-windup', 5), ('ar7-windup', 2)):
    for d in R[n]['layers']: d['gain_db'] += g
for n, r in R.items():
    json.dump(r, open(f'recipes/{n}.json', 'w'), indent=1)
print(len(R), 'recipes')

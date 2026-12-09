# Mage MG1-MG9 v2 (12-09, Orel: "sounds very bad, make it more realistic").
# Real recordings only: no ElevenLabs magic bed, no glass-break pings, no punch "snaps".
# Ice = real ice cracking/crunch pitched down; stone = stone crash/hits; debris = dense gravel crumble;
# weight = recorded low hit on the mono sub bus; one dry attack owner per hit, body +20 ms, sub +10 ms.
import json, os
os.makedirs('recipes_v2', exist_ok=True)
def L(name, path, at, db, bus='main', dur=None, start=0.0, chain=None, ch=1, pitch=0.0, role='body', onset=True):
    s = {'gen': 'sample', 'path': path, 'start': start}
    if dur: s['dur'] = dur
    if ch == 2: s['channels'] = 2
    if pitch: s['pitch_st'] = pitch
    d = {'name': name, 'role': role, 'bus': bus, 'at': at, 'gain_db': db, 'source': s,
         'chain': (chain or []) + [{'op': 'fade', 'in': 0.002, 'out': 0.15}], 'recording_kind': 'real'}
    if onset: d['anchor'] = 'onset'
    return d
CRUMBLE = [{'op': 'lowpass', 'freq': [[0, 14000], [0.25, 9000], [1.2, 5000]]}]  # debris tail only, darkens after the attack
BUSES = {
 'sub': {'mono': True, 'chain': [{'op': 'lowpass', 'freq': 110, 'order': 4}]},
 'main': {'chain': [{'op': 'highpass', 'freq': 38}, {'op': 'reverb', 'decay': 0.8, 'predelay_ms': 12, 'damp_hz': 9500, 'wet': 0.09, 'early': 0.7, 'lowcut_hz': 250}]},
}
def recipe(name, dur, hit_t, layers, tags=('organic', 'realistic')):
    beats = [{'t': hit_t, 'name': 'hit', 'hit': True}] if hit_t is not None else []
    return {'name': name, 'duration': dur, 'seed': abs(hash(name)) % 997, 'fade_out': 0.3, 'tags': list(tags),
            'variation': {'time_ms': 5, 'gain_db': 1.5, 'pitch_st': 0.8}, 'beats': beats, 'buses': BUSES,
            'master': {'chain': [], 'target_lufs': -15, 'ceiling_db': -1.0, 'mono_lows_hz': 120, 'clip': True},
            'layers': layers}
F = 'freesound/'
ROBE, ROBE2, ROBE3 = F+'fs494791.mp3', F+'fs494796.mp3', F+'fs494795.mp3'
STAFF, STICK = F+'fs422495.mp3', F+'fs485277.mp3'
SWOOSH, SWOOSH_SLOW, WHOOSH, GUST = F+'fs475132.mp3', F+'fs475133.mp3', F+'fs449994.mp3', F+'fs738085.mp3'
ICEBEND, ICECRACK, ICELONG = F+'fs621138.mp3', F+'fs624163.mp3', F+'fs764657.mp3'
CRUNCH1, CRUNCH4, CRUNCH5, BONE = F+'fs630593.mp3', F+'fs630590.mp3', F+'fs630594.mp3', F+'fs269025.mp3'
STONE, STONEHIT, ROCK, STEP = F+'fs711657.mp3', F+'fs350749.mp3', F+'fs385938.mp3', F+'fs517124.mp3'
GRAVEL, SLIDE, SLIDE2, RUBBLE, QUAKE = F+'fs569745.mp3', F+'fs584322.mp3', F+'fs584323.mp3', F+'fs691985.mp3', F+'fs222521.mp3'
NATHIT, FARBOOM = F+'fs701309.mp3', F+'fs147583.mp3'
BIG, TAIL, ROLL = 'owner-impact/impact_big_01.wav', 'owner-impact/impact_tail_01.wav', 'owner-impact/impact_roll_01.wav'
R = {}
def windup(key, dur, extra, robe=ROBE):
    return recipe(f'mg{key}-windup', dur, None, [
        L('hero: robe moves', robe, 0.0, -11, dur=0.9, onset=False),
        L('hero: staff swings (wood through air)', STICK, 0.1, -9, dur=0.6),
        L('frost forming: ice creak', ICEBEND, 0.3, -14, dur=0.45, pitch=-3),
    ] + extra)
STONEHIT = NATHIT  # stonehit2 clicks like pebbles: the natural hit is one heavy body
R['mg1-windup'] = windup(1, 1.2, [L('bolt forms: ice cracks', ICECRACK, 0.55, -15, dur=0.5, pitch=-2)])
R['mg2-windup'] = windup(2, 1.8, [L('letters cut: chisel scrape', STEP, 0.2, -18, dur=0.4),
                                  L('tablets rise: stone grinds', QUAKE, 0.55, -12, start=3.5, dur=1.1, pitch=-2, ch=2, onset=False)], ROBE2)
R['mg3-windup'] = windup(3, 1.4, [L('cold gathers: ice cracking', ICECRACK, 0.4, -15, dur=0.7, pitch=-3)])
R['mg4-windup'] = windup(4, 2.2, [L('ground strains: earth cracking', QUAKE, 0.3, -12, start=2.0, dur=1.7, ch=2, onset=False),
                                  L('ground strains: low', ROLL, 0.6, -12, bus='sub', dur=1.2)], ROBE3)
R['mg5-windup'] = windup(5, 1.0, [L('blink departure: air rush', SWOOSH, 0.32, -10, dur=0.7)])
R['mg6-windup'] = windup(6, 1.4, [L('missiles form: ice crackle', ICECRACK, 0.3, -17, dur=0.7, pitch=-1)], ROBE2)
R['mg7-windup'] = windup(7, 2.4, [L('well opens: stone slides', SLIDE2, 0.5, -13, dur=1.5, pitch=-11, ch=2),
                                  L('well: earth cracking', QUAKE, 0.7, -14, start=5.0, dur=1.5, ch=2, onset=False)], ROBE3)
R['mg8-windup'] = windup(8, 2.4, [L('meteor called: wind rises', GUST, 0.2, -12, dur=2.0, ch=2, onset=False),
                                  L('meteor: earth rumbles', QUAKE, 0.8, -13, start=0.5, dur=1.5, ch=2, onset=False),
                                  L('meteor: low', ROLL, 1.0, -12, bus='sub', dur=1.2)])
R['mg9-windup'] = windup(9, 2.4, [L('tablets rise: stone grinds', QUAKE, 0.5, -12, start=9.0, dur=1.4, pitch=-2, ch=2, onset=False),
                                  L('letters cut: chisel scrape', STEP, 1.1, -19, dur=0.4)], ROBE2)
def hit(key, dur, attack, body, tail, subdb=-5, sub=BIG):
    return recipe(f'mg{key}-hit', dur, 0.02, [attack, L('weight: recorded low hit', sub, 0.01, subdb, bus='sub', dur=1.0)]
                  + body + [L('room tail', TAIL, 0.08, -18, dur=1.2, ch=2)] + tail)
def crumble(name, at, db, pitch=-3, dur=1.6, src=RUBBLE, start=0.0):
    return L(name, src, at, db, dur=min(dur,1.0), pitch=pitch-2, start=start, chain=CRUMBLE, ch=2, role='debris')
R['mg1-hit'] = hit(1, 1.6, L('bolt lands: ice cracks', ICECRACK, 0.0, -2, dur=0.7, pitch=-2),
    [L('bolt lands: ice crunch', CRUNCH1, 0.02, -7, pitch=-5), L('body: heavy thud', 'owner-combat/combat_heavy_04.wav', 0.02, -9)],
    [crumble('ice debris: crumble', 0.1, -17, pitch=-2, dur=1.0)], subdb=-8)
R['mg2-hit'] = hit(2, 2.4, L('wall slams down: stone crash', STONE, 0.0, -2, dur=1.6, pitch=-4),
    [L('wall: stone hit', STONEHIT, 0.02, -6, dur=1.6, pitch=-5), L('frost on the wall: ice cracks', ICECRACK, 0.06, -12, pitch=-3)],
    [crumble('stone debris: gravel crumble', 0.12, -11, pitch=-3)])
R['mg3-hit'] = hit(3, 2.4, L('cold burst: ice cracking', ICECRACK, 0.0, -2, dur=0.7, pitch=-2),
    [L('burst: air push', WHOOSH, 0.02, -11, dur=1.0, pitch=-3, ch=2), L('ice: crunch', CRUNCH5, 0.03, -9, pitch=-4)],
    [crumble('frost debris: ice crumble', 0.25, -16, pitch=-1, dur=1.4)], subdb=-7)
R['mg4-hit'] = hit(4, 2.4, L('collapse: stone crash', STONE, 0.0, -1, dur=1.8, pitch=-5),
    [L('ground breaks: earth cracking', QUAKE, 0.02, -6, start=6.0, dur=1.8, ch=2, onset=False),
     L('slabs: stone hit', STONEHIT, 0.04, -7, dur=1.6, pitch=-4), L('ground roll', ROLL, 0.05, -11, bus='sub')],
    [crumble('stone debris: gravel crumble', 0.12, -9, pitch=-4, dur=1.8)], subdb=-4)
R['mg5-hit'] = hit(5, 1.2, L('arrival: air rush stops', SWOOSH_SLOW, 0.0, -4, dur=0.8),
    [L('robe settles', ROBE, 0.06, -10, start=0.3, dur=0.6, onset=False), L('feet land: step', STEP, 0.05, -12)],
    [L('frost: small ice crack', ICECRACK, 0.08, -17, pitch=-1)], subdb=-12)
R['mg6-hit'] = hit(6, 2.0, L('missile 1 lands: ice crunch', CRUNCH1, 0.0, -2, pitch=-4),
    [L('missile 2: ice crunch', CRUNCH4, 0.09, -4, pitch=-5), L('missile 3: ice crunch', CRUNCH5, 0.17, -5, pitch=-6),
     L('ice cracks', ICECRACK, 0.03, -10, pitch=-2)],
    [crumble('ice debris: crumble', 0.2, -17, pitch=-2, dur=1.2)], subdb=-7)
R['mg7-hit'] = hit(7, 2.4, L('well bursts: stone hit', STONEHIT, 0.0, -2, dur=1.6, pitch=-3),
    [L('well: stone crash', STONE, 0.03, -8, dur=1.4, pitch=-4), L('ground: earth cracking', QUAKE, 0.04, -9, start=8.0, dur=1.6, ch=2, onset=False),
     L('frost column: ice cracking', ICECRACK, 0.05, -12, dur=0.7, pitch=-3)],
    [crumble('stone debris: gravel crumble', 0.25, -13, pitch=-4)])
R['mg8-hit'] = hit(8, 2.8, L('meteor lands: stone crash', STONE, 0.0, -1, dur=1.8, pitch=-5),
    [L('crater: natural hit', NATHIT, 0.02, -5, dur=2.4, ch=2), L('ground breaks: earth cracking', QUAKE, 0.03, -7, start=3.0, dur=2.0, ch=2, onset=False),
     L('distance: far boom', FARBOOM, 0.04, -10, dur=2.4), L('ground roll', ROLL, 0.04, -9, bus='sub')],
    [crumble('rubble rain: gravel', 0.18, -9, pitch=-3, dur=2.2), L('rubble: bag of stones', RUBBLE, 0.3, -14, pitch=-3, role='debris', chain=CRUMBLE)], subdb=-3)
R['mg9-hit'] = hit(9, 2.4, L('tablet 1 slams: stone crash', STONE, 0.0, -2, dur=1.4, pitch=-4),
    [L('tablet 2 slams: stone hit', STONEHIT, 0.07, -5, dur=1.2, pitch=-2), L('tablet 3 slams: stone hit', STONEHIT, 0.14, -6, dur=1.2, pitch=-4),
     L('frost bars: ice cracks', ICECRACK, 0.05, -12, pitch=-3)],
    [crumble('stone debris: gravel crumble', 0.2, -13, pitch=-3)])
for n, r in R.items():
    json.dump(r, open(f'recipes_v2/{n}.json', 'w'), indent=1)
print(len(R))

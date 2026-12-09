# Mage MG1-MG9: windup + hit per move, physical recordings first, the picked ElevenLabs take as the magic bed under them.
# Each layer is named after the VFX layer it voices (the layer table in the report comes from these names).
import json, os
P = 'C:/Orel claude/creative-work/mage-vfx/sfx/picked/'
def L(name, path, at, db, bus='main', dur=None, start=0.0, chain=None, ch=1, pitch=0.0, role='body'):
    s = {'gen': 'sample', 'path': path, 'start': start}
    if dur: s['dur'] = dur
    if ch == 2: s['channels'] = 2
    if pitch: s['pitch_st'] = pitch
    return {'name': name, 'role': role, 'bus': bus, 'at': at, 'gain_db': db, 'source': s,
            'chain': (chain or []) + [{'op': 'fade', 'in': 0.002, 'out': 0.15}], 'recording_kind': 'real'}
def magic(take, db=-9, at=0.0):
    return L('magic bed: the picked take (ElevenLabs, approved)', P + take + '.mp3', at, db, bus='magic', ch=2, role='magic')
BUSES = {
 'sub': {'mono': True, 'chain': [{'op': 'lowpass', 'freq': 110, 'order': 4}]},
 'main': {'chain': [{'op': 'highpass', 'freq': 38}, {'op': 'reverb', 'decay': 0.7, 'predelay_ms': 10, 'damp_hz': 9500, 'wet': 0.1, 'early': 0.7, 'lowcut_hz': 250}]},
 'magic': {'chain': [{'op': 'highpass', 'freq': 180}, {'op': 'gain', 'db': -1}]},
}
def recipe(name, dur, hit_t, layers, tags=('organic',)):
    beats = [{'t': hit_t, 'name': 'hit', 'hit': True}] if hit_t is not None else []
    return {'name': name, 'duration': dur, 'seed': abs(hash(name)) % 997, 'fade_out': 0.3, 'tags': list(tags),
            'variation': {'time_ms': 5, 'gain_db': 1.5, 'pitch_st': 0.8},
            'beats': beats, 'buses': BUSES,
            'master': {'chain': [], 'target_lufs': -15, 'ceiling_db': -1.0, 'mono_lows_hz': 120, 'clip': True},
            'layers': layers}
STAFF = 'freesound/fs422495.mp3'; STAFF2 = 'freesound/fs422499.mp3'
ROBE = 'freesound/fs494790.mp3'; CLOTH = 'kenney/rpg_cloth1.ogg'
ICEBEND = 'freesound/fs621138.mp3'; ICECRACK = 'freesound/fs624163.mp3'; ICECRACK2 = 'freesound/fs624163.mp3'
GLASS = 'freesound/fs566448.mp3'; GLASSB = 'freesound/fs521342.mp3'; GLASSDEB = 'freesound/fs521345.mp3'
STONE = 'freesound/fs711657.mp3'; STONEDEC = 'freesound/fs350749.mp3'; ROCK = 'freesound/fs385938.mp3'
RUBBLE = 'freesound/fs691985.mp3'; GRAVEL = 'freesound/fs569745.mp3'; STEP = 'freesound/fs517124.mp3'
BIG = 'owner-impact/impact_big_01.wav'; TAIL = 'owner-impact/impact_tail_01.wav'; ROLL = 'owner-impact/impact_roll_01.wav'
SNAP = 'owner-combat/combat_snap_09.wav'; SNAP2 = 'owner-combat/combat_snap_18.wav'; HEAVY = 'owner-combat/combat_heavy_13.wav'
CRACKLE = 'owner-charge/charge_crackle_02.wav'; RUMBLE = 'owner-charge/charge_rumble_02.wav'; RISER = 'owner-charge/charge_riser_01.wav'
R = {}
# windups: robe + staff move, the letters cut into stone (scrape/step), frost forming (ice bend), the picked take under
def windup(key, take, dur, extra):
    return recipe(f'mg{key}-windup', dur, None, [
        L('hero: robe + cloth move', ROBE, 0.0, -12, dur=0.9),
        L('hero: staff swing (air)', STAFF, 0.08, -8, dur=0.3),
        L('letters write in: stone chip', STEP, 0.15, -18, dur=0.45),
        L('frost forming: ice bend', ICEBEND, 0.25, -12, dur=0.45),
    ] + extra + [magic(take, -8)])
R['mg1-windup'] = windup(1, 'MG1_windup_v3', 1.2, [L('orb spark: glass snap', SNAP2, 0.55, -14)])
R['mg2-windup'] = windup(2, 'MG2_windup_v1', 1.8, [L('tablets rise: stone grind', STONEDEC, 0.6, -14, dur=1.0, pitch=-3)])
R['mg3-windup'] = windup(3, 'MG3_windup_v2', 1.4, [L('cold gathers: ice crackle', ICECRACK2, 0.4, -14, dur=0.9)])
R['mg4-windup'] = windup(4, 'MG4_windup_v3', 2.2, [L('ground circle charge: rumble', RUMBLE, 0.3, -12, bus='sub', dur=1.6)])
R['mg5-windup'] = windup(5, 'MG5_windup_v1', 1.0, [L('blink departure: shard snap', SNAP, 0.35, -12)])
R['mg6-windup'] = windup(6, 'MG6_windup_v3', 1.4, [L('missiles form: ice crackle', CRACKLE, 0.3, -16, dur=1.0, ch=2)])
R['mg7-windup'] = windup(7, 'MG7_windup_v2', 2.4, [L('well opens: stone grind', STONEDEC, 0.5, -13, dur=1.4, pitch=-5), L('well: rumble', RUMBLE, 0.6, -12, bus='sub', dur=1.6)])
R['mg8-windup'] = windup(8, 'MG8_windup_v3', 2.4, [L('meteor rises: riser', RISER, 0.2, -14, dur=2.0, ch=2), L('meteor: rumble', RUMBLE, 0.8, -12, bus='sub', dur=1.5)])
R['mg9-windup'] = windup(9, 'MG9_windup_v2', 2.4, [L('tablets rise: stone grind', STONEDEC, 0.5, -13, dur=1.4, pitch=-2), L('letters write in: chip 2', STEP, 1.1, -18, dur=0.45, pitch=2)])
# hits: one attack owner (the recorded crack / break), body +20 ms, sub +10 ms, debris tail, magic under
def hit(key, take, dur, attack, body, tail, sub=BIG, subdb=-5):
    return recipe(f'mg{key}-hit', dur, 0.02, [attack, L('weight: recorded low hit', sub, 0.01, subdb, bus='sub', dur=1.0)] + body
                  + [L('room tail', TAIL, 0.08, -17, dur=1.2, ch=2)] + tail + [magic(take, -9)], tags=('organic', 'big'))
R['mg1-hit'] = hit(1, 'MG1_hit_v3', 1.8, L('bolt lands: glass snap', SNAP, 0.0, -2),
    [L('seal circle: glass break', GLASS, 0.02, -11, dur=1.0), L('toon impact: heavy body', HEAVY, 0.02, -6)],
    [L('ice shards: crackle', ICECRACK, 0.1, -12)], subdb=-7)
R['mg2-hit'] = hit(2, 'MG2_hit_v3', 2.4, L('tablet wall slams: stone crash', STONE, 0.0, -2, dur=1.6),
    [L('wall: rock impact', ROCK, 0.02, -5), L('frost on the wall: ice crack', ICECRACK, 0.05, -9)],
    [L('stone debris', RUBBLE, 0.15, -12)])
R['mg3-hit'] = hit(3, 'MG3_hit_v1', 2.4, L('cold burst: ice cracking', ICECRACK2, 0.0, -2, dur=1.4),
    [L('dome forms: glass break', GLASSB, 0.03, -12, dur=1.5), L('slabs: rock impact', ROCK, 0.02, -7)],
    [L('frost debris: glass tinkle', GLASSDEB, 0.3, -20, dur=1.8, ch=2)], subdb=-7)
R['mg4-hit'] = hit(4, 'MG4_hit_v1', 2.2, L('collapse: stone crash', STONE, 0.0, -2, dur=1.6),
    [L('ring + slabs: rock impact', ROCK, 0.02, -4), L('shatter: glass break', GLASS, 0.03, -12, dur=1.0)],
    [L('stone debris', RUBBLE, 0.12, -11), L('ground roll', ROLL, 0.05, -12, bus='sub')], subdb=-4)
R['mg5-hit'] = hit(5, 'MG5_hit_v2', 1.2, L('arrival: shard snap', SNAP2, 0.0, -3),
    [L('arrival circle: glass break', GLASS, 0.02, -13, dur=0.8), L('robe settles', CLOTH, 0.05, -12)],
    [L('frost sparkle: ice crackle', ICECRACK, 0.08, -14)], subdb=-9)
R['mg6-hit'] = hit(6, 'MG6_hit_v1', 2.0, L('missiles land: glass snaps', SNAP, 0.0, -3),
    [L('missile 2: snap', SNAP2, 0.09, -6), L('missile 3: snap', SNAP, 0.17, -7, pitch=2), L('toon impact: heavy body', HEAVY, 0.02, -7)],
    [L('ice shards: crackle', ICECRACK, 0.1, -12)], subdb=-8)
R['mg7-hit'] = hit(7, 'MG7_hit_v1', 2.2, L('well bursts: rock impact', ROCK, 0.0, -2),
    [L('well: stone crash', STONE, 0.02, -7, dur=1.4), L('frost column: ice crack', ICECRACK2, 0.05, -9, dur=1.2)],
    [L('stone debris', RUBBLE, 0.25, -15)])
R['mg8-hit'] = hit(8, 'MG8_hit_v1', 2.6, L('meteor lands: stone crash', STONE, 0.0, -1, dur=1.8),
    [L('crater: rock impact', ROCK, 0.02, -3), L('ice shatter: glass break', GLASSB, 0.03, -12, dur=1.5), L('ground roll', ROLL, 0.04, -9, bus='sub')],
    [L('rubble rain', RUBBLE, 0.18, -10)], subdb=-3)
R['mg9-hit'] = hit(9, 'MG9_hit_v1', 2.4, L('prison tablets slam: stone crash', STONE, 0.0, -2, dur=1.6),
    [L('tablet 2: rock impact', ROCK, 0.06, -5), L('tablet 3: rock impact', ROCK, 0.13, -7, pitch=-2), L('frost bars: ice crack', ICECRACK, 0.05, -9)],
    [L('stone debris', RUBBLE, 0.2, -13)])
for n, r in R.items():
    json.dump(r, open(f'recipes/{n}.json', 'w'), indent=1)
print(len(R))

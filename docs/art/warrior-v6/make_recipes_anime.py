# Warrior V6 anime sound set, ElevenLabs ONLY (Orel 12-10): every layer is an ElevenLabs SFX v2 take, from gen/
# (57 V6 crystal/ice/steel takes) or gen_anime/ (60 anime takes: whooshes, energy slashes, impact pops, booms,
# power-ups, dash, whirl, shockwave, dive, ultimate impact, ground shatter, debris, parry clang, block thud,
# armour, boots, dissipate). sfx-designer only trims, times, pitches, filters, pans and levels them; the bus reverb
# is processing. Same clip markers as the V6 set (phase7-sync-map). Anime rules: an exaggerated whoosh peaks
# just before each hit, a bright pop + energy slash own the hit, a boom gives the weight, power-ups climb into it.
import json
import os

os.makedirs('recipes_anime', exist_ok=True)
G = 'C:/Orel claude/creative-work/warrior-v6/sfx/gen/'
A = 'C:/Orel claude/creative-work/warrior-v6/sfx/gen_anime/'

# where each anime take peaks (measured, seconds) so whooshes and bursts land on the marker
PK = {
    'whoosh_light': [0.22, 0.14, 0.06], 'whoosh_heavy': [0.06, 0.08, 0.01], 'slash_energy': [0.19, 0.0, 0.0],
    'impact_pop': [0.01, 0.14, 0.01], 'dash_zip': [0.26, 0.01, 0.0], 'whirl_spin': [0.48, 0.16, 0.01],
    'parry_clang': [0.29, 0.09, 0.17], 'armour_rattle': [0.27, 0.01, 0.12], 'powerup_burst': [0.01, 0.19, 0.01],
    'sword_dive': [0.0, 0.0, 0.0],
}


def a(name, k):
    return A + f'{name}_{k % 3 + 1}.wav'


def g(name, k):
    return G + f'{name}_{k % 3 + 1}.wav'


def L(name, path, at, db, bus='main', dur=None, start=0.0, chain=None, pitch=0.0, role='body', onset=True,
      pan=None, fade_out=0.2, ch=1):
    s = {'gen': 'sample', 'path': path, 'start': max(start, 0.0)}
    if dur:
        s['dur'] = dur
    if ch == 2:
        s['channels'] = 2
    if pitch:
        s['pitch_st'] = pitch
    c = list(chain or [])
    if pan is not None:
        c.append({'op': 'pan', 'pos': pan})
    c.append({'op': 'fade', 'in': 0.002, 'out': fade_out})
    d = {'name': name, 'role': role, 'bus': bus, 'at': round(max(at, 0.0), 4), 'gain_db': db, 'source': s,
         'chain': c, 'recording_kind': 'real'}
    if onset:
        d['anchor'] = 'onset'
    return d


def HP(f):
    return {'op': 'highpass', 'freq': f}


def env(*pts):
    return {'op': 'env', 'points': [list(p) for p in pts]}


DARK = {'op': 'lowpass', 'freq': [[0, 15000], [0.15, 7000], [0.6, 4000]]}  # a dense crumble, not clicks

BUSES = {
    'sub': {'mono': True, 'chain': [{'op': 'lowpass', 'freq': 120, 'order': 4}]},
    'main': {'chain': [HP(38), {'op': 'reverb', 'decay': 0.7, 'predelay_ms': 8, 'damp_hz': 10000, 'wet': 0.07,
                                'early': 0.7, 'lowcut_hz': 300}]},
}


def recipe(name, dur, hits, layers, lufs=-16):
    seen = {}
    for l in layers:
        n = l['name']
        seen[n] = seen.get(n, 0) + 1
        if seen[n] > 1:
            l['name'] = f"{n} ({seen[n]}, {l['at']:.2f} s)"
    return {'name': name, 'duration': dur, 'seed': sum(map(ord, name)) % 997, 'fade_out': 0.25,
            'tags': ['anime', 'stylized', 'combat'],
            'variation': {'time_ms': 4, 'gain_db': 1.2, 'pitch_st': 0.6},
            'beats': [{'t': t, 'name': n, 'hit': True} for t, n in hits], 'buses': BUSES,
            'master': {'chain': [], 'target_lufs': lufs, 'ceiling_db': -1.0, 'mono_lows_hz': 120, 'clip': True},
            'layers': layers}


# ---------------------------------------------------------------- the anime layer helpers (all ElevenLabs)
def whoosh(hit, db, k=0, heavy=False, pan=0.0, lead=0.16, pitch=0.0):
    """exaggerated anime whoosh: its peak lands 25 ms before the hit"""
    nm = 'whoosh_heavy' if heavy else 'whoosh_light'
    pk = PK[nm][k % 3]
    st = max(pk - lead, 0.0)
    return L(('anime: heavy blade whoosh' if heavy else 'anime: blade whoosh'), a(nm, k), hit - 0.025 - (pk - st),
             db, start=st, dur=(pk - st) + 0.03, onset=False, role='swing', pan=pan, pitch=pitch,
             chain=[HP(160)], fade_out=0.03)


def slash(hit, db, k=0, pan=0.0, pitch=0.0):
    """sharp cyan energy slash: the shing that owns the hit (attack owner)"""
    pk = PK['slash_energy'][k % 3]
    return L('anime: energy slash (attack owner)', a('slash_energy', k), hit - 0.002, db, start=max(pk - 0.01, 0),
             dur=0.45, pitch=pitch, role='attack', pan=pan, chain=[HP(600), {'op': 'transient', 'attack_db': 6, 'sustain_db': -3}], fade_out=0.25)


def pop(hit, db, k=0, pitch=0.0):
    """bright impact pop on the contact, +6 ms behind the slash"""
    pk = PK['impact_pop'][k % 3]
    return L('anime: bright impact pop', a('impact_pop', k), hit + 0.012, db, start=max(pk - 0.01, 0), dur=0.35,
             pitch=pitch, role='pop', chain=[HP(200)], fade_out=0.15)


def big(hit, db, k=0, pitch=0.0):
    return L('anime: big crunch impact', a('impact_big', k), hit + 0.02, db, dur=0.9, pitch=pitch, role='body',
             chain=[HP(90)], fade_out=0.35)


def boom(hit, db, k=0, dur=1.2):
    return L('weight: cinematic boom (sub)', a('boom', k), hit + 0.01, db, bus='sub', dur=dur, role='sub',
             fade_out=0.4)


def shatter(hit, db, k=0, pitch=-1.0, dur=0.9):
    return L('ground: stone shatters', a('ult_impact', 2), hit + 0.03, db, dur=0.6, pitch=-1.5,
             role='ground', chain=[HP(120), env((0, 0), (0.3, -20))], fade_out=0.1)


def debris(at, db, k=0, dur=1.0):
    return L('ground: debris rains down', a('debris', k), at, db, start=0.05, dur=dur, onset=False, role='debris',
             pitch=-2, chain=[HP(250), DARK, env((0, 0), (dur, -16))], fade_out=0.3)


def dissipate(at, db, k=0, dur=0.7):
    return L('cooling: crystal energy fades', a('dissipate', k), at, db, start=0.1, dur=dur, onset=False,
             role='tail', chain=[HP(1500), env((0, -2), (dur, -24))], fade_out=0.2)


def rattle(at, db, k=0, dur=0.3):
    pk = PK['armour_rattle'][k % 3]
    return L('armour: plates shift', a('armour_rattle', k), at, db, start=max(pk - 0.03, 0), dur=dur, role='foley',
             chain=[HP(500)], fade_out=0.12)


def boot(at, db, k=0):
    return L('foot: armoured boot stomps', a('boot_stomp', k), at, db, dur=0.4, role='foley', chain=[HP(60)],
             fade_out=0.2)


def ice_crack(at, db, k=0, pan=0.0, pitch=0.0):
    return L('crystal: ice cracks off the steel', g('combo_shatter', k), at + 0.016, db, start=[0.0, 0.17, 0.62][k % 3],
             dur=0.45, pitch=pitch, role='crack', pan=pan, chain=[HP(400)])


def shards(at, db, k=0, pan=0.0, dur=0.35):
    return L('crystal: ice shards scatter', g('sky_settle', k), at, db, dur=dur, role='sparks', pan=pan,
             chain=[HP(1800), env((0, 0), (dur, -20))], fade_out=0.25)


def rise(at, dur, db, k=0, start=0.3):
    """stylised power-up climbing into the hit, ends on it"""
    return L('anime: power-up rises', a('powerup_rise', k), at, db, start=start, dur=dur, onset=False, role='bed',
             chain=[HP(250), env((0, -14), (dur * 0.8, 0), (dur, -2))], fade_out=0.04)


def burst(hit, db, k=0):
    pk = PK['powerup_burst'][k % 3]
    return L('anime: power-up release burst', a('powerup_burst', k), hit + 0.022, db, start=max(pk - 0.01, 0),
             dur=1.0, role='burst', chain=[HP(120)], fade_out=0.35)


R = {}

# ---------------------------------------------------------------- Z Basic Combo: 3 crystal crescents, ice crown finisher
Z = []
for i, (w, h, f) in enumerate([(0.03, 0.15, 0.33), (0.43, 0.55, 0.65), (0.83, 1.05, 1.09)]):
    fin = i == 2
    pan = [-0.25, 0.25, 0.0][i]
    Z += [rattle(w, -22 + i, k=i),
          whoosh(h, -11 + i, k=i, heavy=fin, pan=pan, lead=0.14 if not fin else 0.2, pitch=-0.5 * i),
          L('crescent: ice slab hisses through the air', g('combo_crescent', i), max(h - 0.07, 0.0), -18 + i,
            start=max([0.20, 0.16, 0.29][i] - 0.07, 0.0), dur=0.3, onset=False, role='swing2', pan=-pan,
            chain=[HP(400)], fade_out=0.12),
          slash(h, -4 if not fin else -3, k=i, pan=pan * 0.5, pitch=-0.5 * i),
          pop(h, -6 + i - (4 if fin else 0), k=i, pitch=0 if fin else -0.7 * i),
          ice_crack(h, -12 + i, k=i, pan=-pan, pitch=-0.5 * i),
          shards(h + 0.04, -20 + i, k=i, pan=pan),
          boom(h, -12 + i * 3, k=i, dur=0.7 if not fin else 1.4)]
    Z += [boot(f, -16, k=i)]
    if fin:
        Z += [L('anime: big crunch impact', a('impact_big', 0), h, -8, dur=0.9, pitch=-1, role='body', chain=[HP(90)],
                fade_out=0.35),
              L('finisher: ice crown bursts from the ground', g('combo_crown', 1), h + 0.03, -8, start=0.15,
                dur=1.1, role='body2', chain=[HP(90)], fade_out=0.4),
              L('finisher: rune band rattles round', g('combo_band', 0), h + 0.08, -20, start=0.06, dur=0.45,
                role='foley2', pan=0.3, chain=[HP(600)]),
              shatter(h, -9, k=0, pitch=-2),
              dissipate(h + 0.4, -22, k=0, dur=0.7)]
R['warrior-z-combo'] = recipe('warrior-z-combo', 2.4, [(0.15, 'hit1'), (0.55, 'hit2'), (1.05, 'finisher')], Z,
                              lufs=-16)

# ---------------------------------------------------------------- X Piercing Lunge: dash zip, chevrons, crystal burst
X = [rise(0.0, 0.2, -18, k=0, start=0.8),
     rattle(0.03, -19, k=1),
     L('dash: anime zip forward', a('dash_zip', 1), 0.03, -9, start=0.0, dur=0.3, onset=False, role='swing',
       chain=[HP(200), env((0, 0), (0.2, 0), (0.3, -14))], fade_out=0.08),
     L('chevrons: steel streaks slide forward', g('lunge_chevron', 1), 0.03, -16, start=0.05, dur=0.28,
       onset=False, role='swing2', chain=[HP(400), env((0, 0), (0.2, 0), (0.28, -18))], fade_out=0.1),
     whoosh(0.25, -11, k=2, lead=0.1),
     slash(0.25, -3, k=1, pitch=-1),
     pop(0.25, -6, k=0, pitch=-1),
     big(0.25, -8, k=1, pitch=-1),
     L('burst: ice blown apart at the point', g('lunge_burst', 1), 0.268, -10, dur=0.6, role='crack',
       chain=[HP(250)]),
     shards(0.29, -17, k=1),
     boom(0.25, -6, k=1, dur=1.0),
     shatter(0.25, -14, k=1, pitch=-1, dur=0.7),
     boot(0.285, -13, k=1),
     dissipate(0.55, -23, k=1, dur=0.5)]
R['warrior-x-lunge'] = recipe('warrior-x-lunge', 1.4, [(0.25, 'hit')], X, lufs=-17)

# ---------------------------------------------------------------- C Charge Spin: power-up gathers, then the release
C1 = [rattle(0.0, -19, k=0, dur=0.3),
      rise(0.0, 0.85, -8, k=1, start=0.6),
      L('charge: crystal grinds as it grows on the blade', g('whirl_saw', 1), 0.15, -20, start=0.4, dur=0.62,
        onset=False, role='bed2', chain=[HP(500), env((0, -18), (0.5, 0), (0.62, -12))], fade_out=0.1),
      L('charge: low pressure under it', a('boom', 2), 0.05, -18, start=0.4, dur=0.75, bus='sub', onset=False,
        role='sub', chain=[env((0, -12), (0.6, 0), (0.75, -10))], fade_out=0.1),
      boot(0.1, -18, k=2)]
R['warrior-c-charge'] = recipe('warrior-c-charge', 0.85, [], C1)
C2 = [L('spin: energy whirl cuts round', a('whirl_spin', 2), 0.0, -9, dur=0.55, onset=False, role='swing',
        chain=[HP(150), {'op': 'pan', 'pos': [[0, -0.5], [0.45, 0.5]]}], fade_out=0.15),
      L('spin: crystal crescent cuts round', g('charge_crescent', 0), 0.0, -17, start=0.04, dur=0.45, onset=False,
        role='swing2', chain=[HP(250)], fade_out=0.12),
      slash(0.1, -3, k=2, pitch=-1.5),
      burst(0.1, -5, k=0),
      pop(0.1, -8, k=2, pitch=-1.5),
      ice_crack(0.1, -10, k=2, pan=-0.3, pitch=-1),
      shards(0.14, -17, k=2, pan=0.4), shards(0.2, -19, k=0, pan=-0.4),
      boom(0.1, -4, k=0),
      shatter(0.1, -11, k=2, pitch=-2),
      dissipate(0.5, -22, k=2, dur=0.6)]
R['warrior-c-release'] = recipe('warrior-c-release', 1.4, [(0.1, 'hit')], C2, lufs=-17)

# ---------------------------------------------------------------- V Whirlwind: saw ring, two pulse waves
V = [rattle(0.03, -19, k=1),
     L('whirl: energy spin winds up', a('whirl_spin', 0), 0.0, -10, start=0.2, dur=0.7, onset=False, role='bed',
       chain=[HP(150), {'op': 'pan', 'pos': [[0, -0.4], [0.35, 0.4], [0.7, -0.3]]}, env((0, -8), (0.3, 0),
                                                                                       (0.7, -10))],
       fade_out=0.15),
     L('saw ring: grinding crystal ring spins up', g('whirl_saw', 2), 0.06, -18, start=0.3, dur=0.3, onset=False,
       role='bed2', chain=[HP(250), env((0, -10), (0.2, 0), (0.3, -20))], fade_out=0.07),
     whoosh(0.133, -12, k=0, pan=-0.3, lead=0.1),
     slash(0.133, -5, k=0, pan=-0.2),
     pop(0.133, -9, k=1),
     L('wave 1: frost gust blasts out', g('whirl_pulse', 0), 0.14, -13, dur=0.6, role='field',
       chain=[HP(120), {'op': 'pan', 'pos': -0.3}]),
     shards(0.17, -19, k=0, pan=-0.3),
     boom(0.133, -11, k=0, dur=0.7),
     whoosh(0.37, -10, k=1, heavy=True, pan=0.3, lead=0.14),
     slash(0.37, -3, k=2, pan=0.2, pitch=-1),
     L('wave 2: shockwave blasts out', a('shockwave', 0), 0.374, -6, dur=1.0, role='field2',
       chain=[HP(100)], fade_out=0.35),
     big(0.37, -8, k=2, pitch=-1.5),
     L('wave 2: ice slabs heave up', g('combo_crown', 2), 0.396, -12, start=0.3, dur=0.8, role='body2',
       chain=[HP(100)]),
     ice_crack(0.37, -13, k=1, pan=-0.2, pitch=-1),
     boom(0.37, -3, k=2),
     shatter(0.37, -10, k=1, pitch=-2.5),
     dissipate(0.75, -21, k=0, dur=0.7)]
R['warrior-v-whirlwind'] = recipe('warrior-v-whirlwind', 1.8, [(0.133, 'wave1'), (0.37, 'wave2')], V, lufs=-14.5)

# ---------------------------------------------------------------- B Battle Cry: crown sigil ignites, spike ring erupts
B = [rise(0.0, 0.2, -14, k=2, start=1.2),
     rattle(0.03, -16, k=2, dur=0.3),
     boot(0.17, -10, k=0),
     L('cry: aura shockwave blasts out', a('shockwave', 1), 0.2, -4, dur=1.2, role='attack',
       chain=[HP(90)], fade_out=0.4),
     burst(0.2, -7, k=2),
     pop(0.2, -10, k=0, pitch=-2),
     L('crown: iron and ice slam down', g('cry_crown', 0), 0.222, -9, dur=0.9, role='body2', chain=[HP(80)]),
     L('spike ring: ice spikes burst outward', g('cry_spikes', 0), 0.24, -10, dur=0.9, role='crack2',
       chain=[HP(300), {'op': 'pan', 'pos': [[0, -0.4], [0.6, 0.4]]}]),
     shards(0.3, -18, k=0, pan=-0.35),
     boom(0.2, -5, k=1, dur=1.2),
     dissipate(0.6, -20, k=1, dur=0.8)]
R['warrior-b-battlecry'] = recipe('warrior-b-battlecry', 1.6, [(0.2, 'cry')], B)

# ---------------------------------------------------------------- G Skyfall: sigil, sword of light falls, red crack
G6 = [rise(0.0, 0.2, -10, k=0, start=0.6),
      L('sigil: glacier ice groans under the sky', g('sky_charge', 1), 0.025, -16, start=0.3, dur=0.45,
        onset=False, role='bed2', chain=[HP(200), env((0, -14), (0.4, 0), (0.45, -6))], fade_out=0.03),
      rattle(0.025, -18, k=0),
      L('sky ring: the sigil snaps open', g('sky_crack', 0), 0.195, -12, dur=0.35, role='crack',
        chain=[HP(400)]),
      L('sword of light dives from the sky', a('sword_dive', 1), 0.22, -6, start=0.6, dur=0.38, onset=False,
        role='fall', chain=[HP(150), env((0, -10), (0.3, 0), (0.38, -16))], fade_out=0.03),
      whoosh(0.6, -10, k=0, heavy=True, lead=0.12),
      L('ultimate: the sword of light slams down', a('ult_impact', 0), 0.6, -5, dur=1.8, role='attack',
        chain=[HP(60)], fade_out=0.6),
      slash(0.6, -3, k=1, pitch=-2),
      L('impact: the ice pillar slams the ground', g('sky_pillar', 1), 0.61, -9, dur=1.4, role='body2',
        chain=[HP(70)], fade_out=0.5),
      L('red peak: ice splits with a snap', g('sky_crack', 2), 0.618, -9, start=0.05, dur=0.45, role='crack2',
        chain=[HP(300)]),
      shards(0.64, -15, k=1, pan=0.45), shards(0.7, -17, k=2, pan=-0.45),
      boom(0.6, -4, k=0, dur=1.6),
      shatter(0.6, -7, k=2, pitch=-3, dur=1.2),
      boot(0.625, -15, k=1),
      L('settle: crushed ice slides and stops', g('sky_settle', 2), 0.95, -18, start=0.1, dur=1.0, onset=False,
        role='tail2', chain=[HP(300), env((0, 0), (1.0, -14))]),
      dissipate(1.1, -20, k=2, dur=0.9)]
R['warrior-g-skyfall'] = recipe('warrior-g-skyfall', 2.2, [(0.6, 'impact')], G6, lufs=-15)

# ---------------------------------------------------------------- F Parry: hex barrier raised, red crack
P = [L('barrier: steel shield plates lock up', g('parry_barrier', 0), 0.0, -16, dur=0.1, role='foley',
       chain=[HP(200)]),
     L('parry: bright steel clang (attack owner)', a('parry_clang', 1), 0.117, -2, start=0.03,
       dur=0.7, role='attack', chain=[HP(150), {'op': 'transient', 'attack_db': 6, 'sustain_db': -3}], fade_out=0.3),
     slash(0.12, -9, k=1, pan=0.2),
     L('red crack: the blow is knocked aside', g('parry_crack', 0), 0.135, -9, dur=0.45, role='crack',
       chain=[HP(250)]),
     pop(0.117, -10, k=2),
     shards(0.14, -17, k=0, pan=-0.3),
     boom(0.117, -12, k=1, dur=0.5),
     dissipate(0.35, -24, k=0, dur=0.4)]
R['warrior-f-parry'] = recipe('warrior-f-parry', 1.0, [(0.117, 'parry')], P, lufs=-17)

# ---------------------------------------------------------------- block
R['warrior-block'] = recipe('warrior-block', 0.9, [(0.02, 'block')], [
    L('block: blow drives into the guard (attack owner)', a('block_thud', 0), 0.02, -2, dur=0.6, role='attack',
      chain=[HP(90)], fade_out=0.25),
    pop(0.02, -11, k=0, pitch=-2),
    ice_crack(0.02, -15, k=2, pan=0.2),
    rattle(0.06, -15, k=1, dur=0.3),
    boot(0.1, -14, k=2),
    boom(0.02, -10, k=2, dur=0.5)], lufs=-17)

for n, r in R.items():
    json.dump(r, open(f'recipes_anime/{n}.json', 'w'), indent=1)
bad = [l['source']['path'] for r in R.values() for l in r['layers'] if not (l['source']['path'].startswith(G) or
                                                                             l['source']['path'].startswith(A))]
print(len(R), 'recipes;', sum(len(r['layers']) for r in R.values()), 'layers; non-ElevenLabs:', len(bad))

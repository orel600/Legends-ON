# Pass 2 (12-09, Orel: every layer has a sound): the remaining VFX layers, weapon/armour motion and beats.
import json, os
S = "C:/Orel claude/tank-overhaul/sfx_v4/src/"
F = "freesound/originals/"
BUSES = {"sub": {"mono": True, "chain": [{"op": "lowpass", "freq": 110, "order": 4}]},
         "main": {"chain": [{"op": "highpass", "freq": 35}]}}
def smp(path, start=0, dur=None, ch=1):
    d = {"gen": "sample", "path": path, "start": start, "channels": ch}
    if dur: d["dur"] = dur
    return d
def L(name, role, at, src, chain=(), gain=0, anchor=None, bus=None, real=True, jitter=None):
    d = {"name": name, "role": role, "at": at, "gain_db": gain, "source": src, "chain": list(chain)}
    if real: d["recording_kind"] = "real"
    if anchor: d["anchor"] = anchor
    if bus: d["bus"] = bus
    if jitter is not None: d["jitter"] = jitter
    return d
fade = lambda i, o: {"op": "fade", "in": i, "out": o}
R = {}
# shock rings: the air thrown out flat (a dull push, then a short whoosh)
R["shock_ring"] = dict(duration=0.8, fade_out=0.25, layers=[
  L("push", "attack", 0.01, smp(F + "fs714257.wav"), [{"op": "pitch", "st": -4}, fade(0.002, 0.2)], 0, "onset", jitter=False),
  L("air", "tail", 0.03, {"gen": "whoosh", "dur": 0.6, "f_start": 2400, "f_end": 700, "peak": 0.15}, [fade(0.004, 0.3), {"op": "widen", "amount": 0.7, "min_hz": 500, "ms": 12}], -9, real=False),
])
# beams of light (cross/X beams, counter blade, chain beam, quake bars): a bright arc cut
R["beam_zap"] = dict(duration=0.7, fade_out=0.2, layers=[
  L("cut", "attack", 0.01, smp("owner-combat/combat_sharp_06.wav"), [{"op": "pitch", "st": 3}], 0, "onset", jitter=False),
  L("arc", "body", 0.02, smp(F + "fs582631.wav", 0.1, 0.5), [{"op": "highpass", "freq": 900}, fade(0.003, 0.25)], -6, "onset"),
  L("shine", "tail", 0.04, smp(S + "acc_rune.mp3", 0, 0.5), [{"op": "highpass", "freq": 1500}, fade(0.003, 0.3)], -10),
])
# sparks thrown off the hit
R["spark_crackle"] = dict(duration=0.8, fade_out=0.3, layers=[
  L("crackle", "body", 0.0, smp(F + "fs582631.wav", 0.1, 0.75), [{"op": "highpass", "freq": 1200}, fade(0.002, 0.3), {"op": "widen", "amount": 0.6, "min_hz": 1500, "ms": 9}], 0),
  L("fizz", "tail", 0.02, smp("owner-charge/charge_crackle_02.wav", 0.3, 0.6), [{"op": "highpass", "freq": 2500}, fade(0.01, 0.3)], -8),
])
# rocks/debris thrown and landing (heavy, not toys)
R["rubble"] = dict(duration=1.4, fade_out=0.35, layers=[
  L("break", "attack", 0.01, smp(F + "fs691985.wav", 0, 0.6), [{"op": "pitch", "st": -3}, fade(0.002, 0.25)], 0, "onset", jitter=False),
  L("fall", "tail", 0.3, smp(F + "fs569745.wav", 1.45, 1.0), [fade(0.01, 0.4)], -5, "onset"),
  L("thud", "sub", 0.02, smp(F + "fs385938.wav", 0.1, 0.5), [{"op": "pitch", "st": -5}, fade(0.002, 0.25)], -6, "onset", bus="sub"),
])
# smoke / dark core drift (the late drifting smoke at +.35)
R["smoke_drift"] = dict(duration=1.3, fade_out=0.45, layers=[
  L("puff", "body", 0.02, smp(F + "fs332602.wav", 0.05, 1.1), [{"op": "pitch", "st": -3}, fade(0.01, 0.5)], 0, "onset"),
  L("breath", "tail", 0.05, smp("owner-impact/impact_tail_01.wav"), [{"op": "highpass", "freq": 200}, fade(0.02, 0.4)], -8),
])
# the toon crown / spikes breaking out of the floor
R["crown_crack"] = dict(duration=1.0, fade_out=0.3, layers=[
  L("crack", "attack", 0.01, smp(F + "fs385938.wav", 0.12, 0.6), [{"op": "pitch", "st": -2}], 0, "onset", jitter=False),
  L("heavy", "body", 0.03, smp("owner-combat/combat_heavy_03.wav", 0, 0.7), [{"op": "pitch", "st": -4}, fade(0.002, 0.3)], -4, "onset"),
  L("roll", "sub", 0.04, smp("owner-impact/impact_roll_01.wav", 0.25, 0.8), [fade(0.01, 0.35)], -6, "onset", bus="sub"),
])
# every rod swing (trails): heavy iron through air + the rods' chains
R["rod_swing"] = dict(duration=0.75, fade_out=0.2, layers=[
  L("whoosh", "body", 0.2, smp(S + "tank_rod_whoosh.mp3", 0.2, 0.5), [{"op": "pitch", "st": -3}, fade(0.04, 0.15)], 0, "peak"),
  L("rod", "body", 0.2, smp(S + "rod_swing.mp3", 0, 0.45), [{"op": "highpass", "freq": 100}, fade(0.01, 0.15)], -4, "peak"),
  L("chain", "tail", 0.12, smp(S + "tank_chain_rattle.mp3", 0.35, 0.45), [fade(0.03, 0.2)], -11),
])
# rod-head glow gathering / rune circles drawn (riser that ends at the strike: played from len - windup)
R["charge_glow"] = dict(duration=1.3, fade_out=0.06, layers=[
  L("riser", "body", 0.0, smp("owner-charge/charge_riser_01.wav", 0.9, 1.3), [fade(0.4, 0.05)], 0),
  L("hum", "bed", 0.0, smp(S + "acc_void.mp3", 0.2, 1.3), [fade(0.5, 0.05), {"op": "highpass", "freq": 120}], -8),
])
# one glyph appearing (Earth Breaker's 8 marks, mark above an enemy)
R["glyph_tick"] = dict(duration=0.45, fade_out=0.2, layers=[
  L("tick", "body", 0.0, smp(S + "stun.mp3", 0.22, 0.35), [{"op": "highpass", "freq": 1500}, fade(0.002, 0.2)], 0),
  L("ping", "tail", 0.01, smp(S + "acc_rune.mp3", 0, 0.35), [{"op": "highpass", "freq": 2000}, fade(0.002, 0.25)], -9),
])
# guard released / shield dropped: plates unlock
R["guard_drop"] = dict(duration=0.7, fade_out=0.25, layers=[
  L("plate", "attack", 0.01, smp("kenney/impact_impactPlate_heavy_003.ogg"), [{"op": "pitch", "st": 2}], -2, "onset", jitter=False),
  L("shift", "body", 0.03, smp(S + "tank_armor_shift.mp3", 0.5, 0.5), [fade(0.01, 0.2)], -2, "onset"),
  L("void", "tail", 0.0, smp(S + "acc_void.mp3", 0.6, 0.6), [{"op": "reverse"}, fade(0.05, 0.1)], -12),
])
# hook pull: the chain dragged back taut
R["chain_pull"] = dict(duration=1.0, fade_out=0.3, layers=[
  L("rattle", "body", 0.0, smp(S + "tank_chain_rattle.mp3", 0.9, 0.9), [fade(0.02, 0.3)], 0),
  L("drag", "body", 0.05, smp(F + "fs448917.wav", 0.4, 0.8), [fade(0.02, 0.3)], -5),
])
# Titan take-off: the giant leaves the floor
R["titan_jump"] = dict(duration=0.9, fade_out=0.3, layers=[
  L("push", "attack", 0.01, smp(F + "fs646661.wav"), [{"op": "pitch", "st": -5}], 0, "onset", jitter=False),
  L("plates", "body", 0.02, smp(S + "tank_armor_shift.mp3", 0.5, 0.6), [fade(0.01, 0.25)], -3, "onset"),
  L("rise", "tail", 0.05, {"gen": "whoosh", "dur": 0.7, "f_start": 400, "f_end": 1600, "peak": 0.35}, [fade(0.05, 0.3)], -12, real=False),
  L("low", "sub", 0.02, smp(F + "fs385938.wav", 0.12, 0.4), [{"op": "pitch", "st": -9}, fade(0.002, 0.2)], -8, "onset", bus="sub"),
])
# locomotion jump: armour clank as he leaves the floor
R["jump_off"] = dict(duration=0.6, fade_out=0.2, layers=[
  L("plates", "attack", 0.01, smp(S + "tank_armor_shift.mp3", 0.55, 0.45), [fade(0.002, 0.2)], 0, "onset", jitter=False),
  L("push", "body", 0.0, smp(F + "fs646661.wav"), [{"op": "pitch", "st": -3}], -6, "onset"),
])
for name, r in R.items():
    r.update(name=name, seed=2, beats=[], variation={"time_ms": 6, "gain_db": 1.5, "pitch_st": 1.2}, buses=BUSES,
             master={"chain": [], "target_lufs": -16, "ceiling_db": -1.0, "mono_lows_hz": 120, "clip": True})
    os.makedirs(name, exist_ok=True)
    json.dump(r, open(f"{name}/recipe.json", "w"), indent=1)
print(" ".join(R))

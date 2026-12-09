import json, os
S = "C:/Orel claude/tank-overhaul/sfx_v4/src/"
BUSES = {"sub": {"mono": True, "chain": [{"op": "lowpass", "freq": 110, "order": 4}]},
         "main": {"chain": [{"op": "highpass", "freq": 35}]}}
def master(lufs=-16):
    return {"chain": [], "target_lufs": lufs, "ceiling_db": -1.0, "mono_lows_hz": 120, "clip": True}
def smp(path, start=0, dur=None, ch=1):
    d = {"gen": "sample", "path": path, "start": start, "channels": ch}
    if dur: d["dur"] = dur
    return d
R = {}
# 1. rune stamp: the seal bites (attack = low metal stamp), the picked rune accent rings after it
R["rune_stamp"] = dict(duration=1.0, fade_out=0.25, beats=[{"t": 0.02, "name": "stamp", "hit": True}], layers=[
  {"name": "stamp", "role": "attack", "recording_kind": "real", "at": 0.02, "anchor": "onset", "gain_db": 0, "jitter": False,
   "source": smp("kenney/impact_impactMetal_heavy_002.ogg"), "chain": [{"op": "pitch", "st": -7}]},
  {"name": "thud", "role": "body", "recording_kind": "real", "at": 0.04, "anchor": "onset", "gain_db": -3,
   "source": smp("owner-impact/impact_stab_03.wav"), "chain": [{"op": "pitch", "st": -3}]},
  {"name": "rune", "role": "tail", "recording_kind": "real", "at": 0.07, "gain_db": -5,
   "source": smp(S + "acc_rune.mp3", 0, 0.9), "chain": [{"op": "fade", "in": 0.004, "out": 0.3},
     {"op": "reverb", "decay": 0.9, "predelay_ms": 12, "damp_hz": 9000, "wet": 0.22}]},
])
# 2. core orb: the void drinks the light
R["core_void"] = dict(duration=1.3, fade_out=0.35, beats=[], layers=[
  {"name": "void", "role": "body", "recording_kind": "real", "at": 0.18, "anchor": "peak", "gain_db": 0,
   "source": smp(S + "acc_void.mp3", 0.1, 1.2), "chain": [{"op": "fade", "in": 0.02, "out": 0.4}]},
  {"name": "boom", "role": "sub", "bus": "sub", "recording_kind": "real", "at": 0.03, "anchor": "onset", "gain_db": -6,
   "source": smp("freesound/fs539968.mp3", 0.2, 1.1), "chain": [{"op": "pitch", "st": -2}, {"op": "fade", "in": 0.005, "out": 0.5}]},
])
# 3. dome: a force bubble swells and settles (darkens only in its tail)
R["dome_swell"] = dict(duration=1.9, fade_out=0.5, beats=[], layers=[
  {"name": "surge", "role": "body", "recording_kind": "real", "at": 0.35, "anchor": "peak", "gain_db": -2,
   "source": smp(S + "tank_bulwark_activate.mp3", 0.9, 1.6, 2), "chain": [{"op": "fade", "in": 0.15, "out": 0.6},
     {"op": "highshelf", "freq": 6000, "db": -3}]},
  {"name": "void", "role": "bed", "recording_kind": "real", "at": 0.45, "anchor": "peak", "gain_db": -6,
   "source": smp(S + "acc_void.mp3", 0, 1.5), "chain": [{"op": "fade", "in": 0.2, "out": 0.6}, {"op": "widen", "amount": 0.6, "min_hz": 300, "ms": 12}]},
  {"name": "air", "role": "tail", "at": 0.1, "gain_db": -16, "source": {"gen": "whoosh", "dur": 1.6, "f_start": 900, "f_end": 2600, "peak": 0.35},
   "chain": [{"op": "lowpass", "freq": [[0, 12000], [0.7, 12000], [1.6, 3000]]}, {"op": "widen", "amount": 0.8, "min_hz": 500, "ms": 14},
     {"op": "reverb", "decay": 1.0, "predelay_ms": 15, "damp_hz": 9000, "wet": 0.3}]},
])
# 4. light pillars and streaks: light escapes upward
R["pillar_rise"] = dict(duration=1.0, fade_out=0.3, beats=[], layers=[
  {"name": "surge", "role": "body", "recording_kind": "real", "at": 0.22, "anchor": "peak", "gain_db": 0,
   "source": smp("owner-charge/charge_surge_01.wav", 1.6, 0.75), "chain": [{"op": "pitch", "st": 5}, {"op": "fade", "in": 0.05, "out": 0.12}]},
  {"name": "burst", "role": "tail", "recording_kind": "real", "at": 0.2, "anchor": "onset", "gain_db": -9,
   "source": smp("owner-charge/charge_burst_01.wav", 0, 0.8), "chain": [{"op": "pitch", "st": 7}, {"op": "highpass", "freq": 400}, {"op": "fade", "in": 0.003, "out": 0.4}]},
])
# 5. glyphs: runes scatter (the picked stun clip's dry ticks)
R["glyph_scatter"] = dict(duration=1.0, fade_out=0.3, beats=[], layers=[
  {"name": "ticks", "role": "body", "recording_kind": "real", "at": 0.0, "gain_db": 0,
   "source": smp(S + "stun.mp3", 0.2, 0.95), "chain": [{"op": "highpass", "freq": 1500}, {"op": "fade", "in": 0.003, "out": 0.3},
     {"op": "widen", "amount": 0.7, "min_hz": 1500, "ms": 9}]},
])
# 6. inverted frames: the world flinches (dry, first frame only)
R["invert_snap"] = dict(duration=0.4, fade_out=0.15, beats=[{"t": 0.01, "name": "snap", "hit": True}], layers=[
  {"name": "snap", "role": "attack", "recording_kind": "real", "at": 0.01, "anchor": "onset", "gain_db": 0, "jitter": False,
   "source": smp("owner-combat/combat_snap_09.wav")},
  {"name": "crack", "role": "body", "at": 0.012, "gain_db": -8, "source": {"gen": "crack", "dur": 0.2, "decay": 30, "brightness": 0.8}},
])
# 7. Titan lash: the rod whips the air
R["titan_lash"] = dict(duration=0.75, fade_out=0.2, beats=[], layers=[
  {"name": "whoosh", "role": "body", "recording_kind": "real", "at": 0.16, "anchor": "peak", "gain_db": 0,
   "source": smp(S + "tank_rod_whoosh.mp3", 0.15, 0.6), "chain": [{"op": "fade", "in": 0.03, "out": 0.2}]},
  {"name": "swing", "role": "tail", "recording_kind": "real", "at": 0.17, "anchor": "peak", "gain_db": -6,
   "source": smp(S + "rod_swing.mp3", 0, 0.5), "chain": [{"op": "pitch", "st": 2}, {"op": "highpass", "freq": 120}, {"op": "fade", "in": 0.01, "out": 0.2}]},
  {"name": "chain", "role": "tail", "recording_kind": "real", "at": 0.2, "anchor": "onset", "gain_db": -12,
   "source": smp(S + "chain_throw.mp3", 0.55, 0.3), "chain": [{"op": "fade", "in": 0.005, "out": 0.15}]},
])
# 8/9. held circles: a steady void hum loop (rendered long, looped seamlessly after render)
def hum(bright):
    L = [
      {"name": "rumble", "role": "bed", "recording_kind": "real", "at": 0, "gain_db": 0,
       "source": smp("owner-charge/charge_rumble_01.wav", 0.4, 2.6), "chain": [{"op": "granulate", "dur": 3.2, "grain_ms": 600, "density": 40, "spread": 1.8, "pitch_st": -3},
         {"op": "highpass", "freq": 60}, {"op": "widen", "amount": 0.5, "min_hz": 250, "ms": 12}]},
      {"name": "void", "role": "bed", "recording_kind": "real", "at": 0, "gain_db": -4,
       "source": smp(S + "acc_void.mp3", 0.3, 1.0), "chain": [{"op": "granulate", "dur": 3.2, "grain_ms": 400, "density": 36, "spread": 0.55, "pitch_st": 0}]},
    ]
    if bright:
        L.append({"name": "shine", "role": "bed", "recording_kind": "real", "at": 0, "gain_db": -15,
          "source": smp(S + "acc_rune.mp3", 0.0, 0.5), "chain": [{"op": "granulate", "dur": 3.2, "grain_ms": 300, "density": 30, "spread": 0.2, "pitch_st": 0},
            {"op": "highpass", "freq": 1200}, {"op": "widen", "amount": 0.8, "min_hz": 1200, "ms": 9}]})
    return dict(duration=3.2, fade_out=0.0, beats=[], layers=L)
R["guard_hum"] = hum(False)
R["shield_hum"] = hum(True)
for name, r in R.items():
    r.update(name=name, seed=1, variation={"time_ms": 4, "gain_db": 1.0, "pitch_st": 0.5}, buses=BUSES,
             master=master(-18 if name.endswith("hum") else -16))
    os.makedirs(name, exist_ok=True)
    json.dump(r, open(f"{name}/recipe.json", "w"), indent=1)
print(list(R))

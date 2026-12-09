"""Assassin sound, AS1-AS7 style C (razor glint), real recordings only (Orel 12-09: "more realistic"; the rule from
the Warrior / Mage passes: no synth beds, risers, whooshes made by code, glass pings or toy debris). Every visual
layer of AssassinRune gets a physical sound: steel (knives drawn, stabbing, slicing, thrown and landing), cloth and
feet, real glass breaking for the style's glass shards and frozen white cuts, a real firecracker for the flashbang,
recorded body hits and a recorded low hit on the sub. One windup cue (ends on the move's hit) and one hit cue
(starts on it) per move, as AssassinFX plays them. Sources: the sfx-designer CC0 library (Freesound, Kenney) and
the owner-* recordings. Run: python make_a.py -> recipes/<name>.json
"""
import json
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recipes")
os.makedirs(OUT, exist_ok=True)


def S(path, start=0.0, dur=None, ch=1):
    s = {"gen": "sample", "path": path, "start": start}
    if dur:
        s["dur"] = dur
    if ch == 2:
        s["channels"] = 2
    return s


def F(i, start=0.0, dur=None, ch=1):
    return S("freesound/fs{}.mp3".format(i), start, dur, ch)


def L(name, at, src, role="body", bus="main", gain=0.0, chain=None, anchor=None, pan=None, **kw):
    chain = list(chain or [])
    chain.append({"op": "fade", "in": 0.001, "out": 0.25})  # every layer ends on a long fade, last (seams)
    d = {"name": name, "role": role, "bus": bus, "at": at, "gain_db": gain, "source": src, "chain": chain}
    if src.get("gen") == "sample":
        d["recording_kind"] = "real"
    if anchor:
        d["anchor"] = anchor
    if pan is not None:
        d["pan"] = pan
    d.update(kw)
    return d


def recipe(name, dur, layers, beats, lufs=-14, tags=("organic", "big"), fade=0.25):
    return {
        "name": name, "duration": dur, "seed": 21, "fade_out": fade, "tags": list(tags),
        "variation": {"time_ms": 5, "gain_db": 1.5, "pitch_st": 0.9},
        "beats": beats,
        "buses": {
            "sub": {"mono": True, "chain": [{"op": "lowpass", "freq": 110, "order": 4}]},
            "main": {"chain": [{"op": "highpass", "freq": 38},
                               {"op": "reverb", "decay": 0.6, "predelay_ms": 8, "damp_hz": 9000, "wet": 0.1,
                                "early": 0.7, "lowcut_hz": 250}]},
            "magic": {"chain": [{"op": "highpass", "freq": 250}, {"op": "gain", "db": -2}]},
        },
        "master": {"chain": [], "target_lufs": lufs, "ceiling_db": -1.0, "mono_lows_hz": 120, "clip": True},
        "layers": layers,
    }


LOCK = {"time_ms": 0}

# physical sources -----------------------------------------------------------------------------------------
SLASH = F(370204, 0, 0.6)  # samurai slash (blade through air, close)
SLASH2 = F(512785, 0.08, 0.6)  # samurai slash 2 (heavier)
STAB = F(395373, 0.12, 0.5)  # sword stab
DRAW = F(423935, 0.0, 1.0)  # draw sword: steel along steel
FRICT = F(585245, 0.15, 0.6)  # metal blade friction
CLASH = F(326795, 0, 0.9)
CLASH2 = F(326787, 0, 1.0)
CLASH3 = F(326862, 0, 1.2)
HILT = F(439540, 0.1, 0.4)
UNSH = F(788532, 0.12, 0.8)
MEAT = F(779805, 0, 0.6)  # meaty damage impact
CARNE = F(429226, 0, 0.55)
BODYFALL = F(614064, 0, 1.2)
STONECRASH = F(711657, 0, 1.6, ch=2)
RUBBLE = F(691985, 0, 0.95)
STEP = F(517124, 0, 0.44)
STEP2 = F(517136, 0, 0.54)
SKID = F(584322, 0.95, 1.2, ch=2)
GRAVEL = F(691985, 0, 2.0)  # rubble, pitched down below (gravel read as toy debris)
HITREV = F(701309, 0, 2.5, ch=2)
HEAVYMETAL = F(614062, 0, 2.2)
SHOVEL = F(718749, 0.1, 1.2)
SWOOSH = F(475133, 0, 0.85)
SWISH = F(475132, 0, 0.7)
STAFF = F(422495, 0, 0.29)
ROAR = F(410343, 0, 1.6)
CLOTH = F(494790, 0, 0.9, ch=2)
CLOTH2 = F(494791, 0, 1.1, ch=2)
BELT = S("kenney/rpg_clothBelt.ogg")
BELT2 = S("kenney/rpg_clothBelt2.ogg")
ARM1 = S("kenney/impact_impactMetal_medium_001.ogg")
ARM2 = S("kenney/impact_impactMetal_heavy_002.ogg")
SCRAPE = F(530075, 0, 1.1)
# owner recordings (bodies, weight)
BODY = S("owner-combat/combat_body_02.wav")
BODY2 = S("owner-combat/combat_body_16.wav")
HEAVY = S("owner-combat/combat_heavy_04.wav")
HEAVY2 = S("owner-combat/combat_heavy_22.wav")
SNAP = S("kenney/impact_impactMetal_medium_003.ogg")  # gauntlet on the hilt (real metal), was a combat snap
IBIG = S("owner-impact/impact_big_01.wav", 0, 1.0)
IBODY = S("owner-impact/impact_body_01.wav", 0, 0.8)
ITAIL = S("owner-impact/impact_tail_01.wav", 0, 1.6, ch=2)
CROAR = F(410343, 0, 1.6)  # the same real roar, an octave down for the chest
# magic, always under
STATIC = F(582631, 0.0, 1.2)  # real crackle (sparks), was a static hiss
CRACK = F(582631, 0.1, 1.1)  # real crackle
RISER = F(222521, 0.3, 1.2)  # cracking earth under the stance: the gather (a sword draw pinged like glitter)
AURA = F(738085, 0.4, 2.4)  # a real wind gust: the fury aura's rushing air
RUMBLE = F(222521, 0, 1.6)  # cracking earth


def magic(name, at, src, gain, dur=None, hp=900):
    ch = [{"op": "highpass", "freq": hp}]
    if dur:
        ch += [{"op": "trim", "start": 0, "dur": dur}]
    ch += [{"op": "fade", "in": 0.01, "out": min(0.3, (dur or 0.6) * 0.6)}]
    return L(name, at, src, bus="magic", gain=gain, chain=ch)


def armour(at, gain=-12, heavy=False):
    # the armoured body moving: cloth/leather swish and a small plate clank, every move
    return [L("body: armour + cloth move", at, BELT2 if heavy else BELT, gain=gain, chain=[{"op": "highshelf", "freq": 4500, "db": -8}]),
            L("body: plate clank", at + 0.05, ARM2 if heavy else ARM1, gain=gain - 4, chain=[{"op": "highpass", "freq": 400}])]


def foot(at, gain=-10, pan=0.0, n=""):
    return L("feet: boot plants" + n, at, STEP, gain=gain, anchor="onset", pan=pan, chain=[{"op": "highshelf", "freq": 5000, "db": -4}])


def smoke(at, gain=-14, dur=0.5):
    return L("smoke puffs (air)", at, F(449994, 0.9, dur + 0.3), gain=gain + 2,
             chain=[{"op": "pitch", "st": -3}, {"op": "trim", "start": 0, "dur": dur}, {"op": "fade", "in": 0.04, "out": 0.2}])


def stars(at, gain=-12):
    # stagger stars: a dazed ringing (a struck helmet left to ring), three soft tings orbiting
    return [L("stun stars (struck-helmet ring)", at, CLASH, gain=gain, chain=[{"op": "trim", "start": 0.02, "dur": 0.8}, {"op": "highpass", "freq": 800}, {"op": "tremolo", "rate_hz": 6, "depth": 0.5}, {"op": "fade", "in": 0.04, "out": 0.5}]),
            L("stun stars (orbit tings)", [at + 0.05, at + 0.25, at + 0.45], HILT, gain=gain - 4,
              copy_pan=[-0.6, 0.0, 0.6], copy_gain_db=[0, -2, -4], copy_pitch=[3, 5, 7], chain=[{"op": "highpass", "freq": 700}])]



KNIFE1 = S("kenney/rpg_drawKnife1.ogg")
KNIFE2 = S("kenney/rpg_drawKnife2.ogg")
KNIFE3 = S("kenney/rpg_drawKnife3.ogg")
SLICE = S("kenney/rpg_knifeSlice.ogg")
SLICE2 = S("kenney/rpg_knifeSlice2.ogg")
KSLASH = F(118797, 0, 0.8)  # knife slash
GL0 = S("kenney/impact_impactGlass_heavy_000.ogg")
GL2 = S("kenney/impact_impactGlass_heavy_002.ogg")
GL3 = S("kenney/impact_impactGlass_heavy_003.ogg")
GL4 = S("kenney/impact_impactGlass_heavy_004.ogg")
GBREAK = F(566448, 0, 1.2)
GSHAT = F(554564, 0, 2.0, ch=2)
GSMASH = F(848312, 0, 2.2, ch=2)
GBREAK3 = F(521342, 0, 1.8)
GDEBRIS = F(521345, 0.3, 2.2)
BANG = F(559842, 0, 2.0)  # a real firecracker: the flashbang
SHEATH = F(107590, 0, 0.6)


def cloth(at, gain=-12, big=False):
    return L("body: leather + cloth move", at, CLOTH2 if big else CLOTH, gain=gain, chain=[{"op": "trim", "start": 0, "dur": 0.6}, {"op": "highshelf", "freq": 6000, "db": -4}, {"op": "fade", "in": 0.03, "out": 0.25}])


def swish(name, at, gain=-10, st=0.0, dur=0.4):
    return L(name, at, SWISH, gain=gain, anchor="peak", chain=[{"op": "pitch", "st": st}, {"op": "trim", "start": 0, "dur": dur}, {"op": "fade", "in": 0.02, "out": 0.15}])


def glass(name, at, src, gain=-8, hp=500, dur=0.35):
    # real glass, but only its crunch: the ringing tail is cut and its top shelved down (no pings, no glitter)
    return L(name, at, src, gain=gain - 5, anchor="onset", chain=[{"op": "highpass", "freq": hp}, {"op": "trim", "start": 0, "dur": dur},
             {"op": "highshelf", "freq": 3000, "db": -12}, {"op": "fade", "in": 0.002, "out": dur * 0.6}])


R = {}

# AS1 four stabs ------------------------------------------------------------------------------------------------
R["as1-windup"] = recipe("as1-windup", 0.55, [
    cloth(0.0, -12),
    L("blades turn in the hands (steel)", 0.05, KNIFE1, gain=-9, chain=[{"op": "highshelf", "freq": 7000, "db": -3}]),
    foot(0.12, -12, -0.2),
    swish("the first stab's air", 0.24, -14, 2, 0.3),
], [{"t": 0.3, "name": "stab 1", "hit": False}], lufs=-19, tags=("organic", "small"), fade=0.08)

R["as1-hit"] = recipe("as1-hit", 0.9, [
    L("stab: steel in (the X cut lands)", 0.0, STAB, role="attack", anchor="onset", jitter=LOCK),
    L("stab: into flesh", 0.01, MEAT, gain=-6, anchor="onset"),
    L("crunch: body thump", 0.02, BODY, gain=-7, anchor="onset"),
    L("toon spike: weight", 0.02, IBODY, bus="sub", gain=-12, anchor="onset"),
], [{"t": 0.0, "name": "stab", "hit": False}], lufs=-15)

# AS2 backstab: charge, three glass blinks, the stab in the back ------------------------------------------------
R["as2-windup"] = recipe("as2-windup", 1.1, [
    cloth(0.0, -10, True),
    L("charge glow on the blades: leather grip creaks", 0.02, CLOTH2, gain=-10, chain=[{"op": "env", "points": [[0, -12], [0.5, -2], [0.62, -14]]}, {"op": "highpass", "freq": 300}, {"op": "highshelf", "freq": 3000, "db": -12}]),
    L("charge: grip tightens (leather)", 0.45, BELT, gain=-12),
    swish("blink 1: white line", 0.71, -12, 3, 0.18),
    swish("blink 2: white line", 0.81, -12, 4, 0.18),
    swish("blink 3: white line", 0.91, -12, 5, 0.18),
    foot(0.74, -16, -0.5, " (1)"),
    foot(0.84, -16, 0.5, " (2)"),
    foot(0.94, -15, 0.0, " (3)"),
], [{"t": 1.05, "name": "stab", "hit": False}], lufs=-20, fade=0.08)

R["as2-hit"] = recipe("as2-hit", 1.5, [
    L("stab in the back: steel", 0.0, STAB, role="attack", anchor="onset", jitter=LOCK),
    L("stab: flesh and bone", 0.01, CARNE, gain=-3, anchor="onset"),
    glass("white pop + X crescents: glass breaks", 0.022, GBREAK, -6, 600),
    L("dark core: heavy body", 0.02, HEAVY, gain=-5, anchor="onset"),
    L("toon crown: ground weight", 0.02, IBIG, bus="sub", gain=-6, anchor="onset"),
    L("weak-point mark: blade rings", 0.2, HILT, gain=-16, chain=[{"op": "highpass", "freq": 900}, {"op": "fade", "in": 0.02, "out": 0.4}]),
    L("ring tail (room)", 0.05, ITAIL, gain=-18),
], [{"t": 0.0, "name": "stab", "hit": True}], lufs=-13)

# AS3 flashbang ---------------------------------------------------------------------------------------------------
R["as3-windup"] = recipe("as3-windup", 0.45, [
    cloth(0.0, -6),
    L("the charge pulled from the belt (metal)", 0.08, ARM1, gain=-22, chain=[{"op": "highpass", "freq": 800}]),
    L("crouch: boots grip", 0.18, STEP2, gain=-16),
], [{"t": 0.32, "name": "bang", "hit": False}], lufs=-22, tags=("organic", "small"), fade=0.08)

R["as3-hit"] = recipe("as3-hit", 2.4, [
    L("white flash: the bang (firecracker)", 0.0, BANG, role="attack", anchor="onset", jitter=LOCK, channels=1, chain=[{"op": "trim", "start": 0, "dur": 1.4}]),
    L("shards land: rubble crumble", 0.06, RUBBLE, gain=-12, chain=[{"op": "pitch", "st": -3}, {"op": "highshelf", "freq": 4000, "db": -6}]),
    L("white shock ring: the room thumps", 0.01, IBIG, bus="sub", gain=-5, anchor="onset"),
    L("smoke: black smoke kick", 0.06, F(449994, 0.9, 0.9), gain=-16, chain=[{"op": "pitch", "st": -4}, {"op": "fade", "in": 0.05, "out": 0.3}]),
    L("stun stars: struck steel left ringing", 0.25, CLASH, gain=-20, chain=[{"op": "trim", "start": 0.02, "dur": 1.0}, {"op": "highpass", "freq": 900}, {"op": "fade", "in": 0.1, "out": 0.6}]),
    L("he comes back: cloth + feet", 2.15, CLOTH, gain=-14, chain=[{"op": "trim", "start": 0, "dur": 0.4}, {"op": "fade", "in": 0.02, "out": 0.2}]),
    foot(2.18, -12, -0.3, " (return)"),
], [{"t": 0.0, "name": "bang", "hit": True}], lufs=-13)

# AS4 dash ----------------------------------------------------------------------------------------------------------
R["as4-windup"] = recipe("as4-windup", 0.7, [
    cloth(0.0, -11, True),
    L("dash smoke: a push-off scuff", 0.04, SKID, gain=-12, chain=[{"op": "trim", "start": 0, "dur": 0.35}, {"op": "fade", "in": 0.01, "out": 0.2}]),
    foot(0.06, -12, -0.3, " (1)"),
    foot(0.18, -13, 0.0, " (2)"),
    foot(0.36, -13, 0.3, " (3)"),
    swish("afterimages: body through air", 0.3, -12, -2, 0.4),
    L("white streak: blade drawn", 0.4, KNIFE2, gain=-10),
], [{"t": 0.62, "name": "cut", "hit": False}], lufs=-20, fade=0.08)

R["as4-hit"] = recipe("as4-hit", 1.0, [
    L("the cut: knife slash", 0.0, KSLASH, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "trim", "start": 0, "dur": 0.6}]),
    L("the cut: flesh", 0.01, MEAT, gain=-8, anchor="onset"),
    foot(0.12, -9, 0.2, " (landing)"),
    L("toon spike: body", 0.02, BODY2, gain=-9, anchor="onset"),
    L("frozen X: steel rings", 0.33, HILT, gain=-17, chain=[{"op": "highpass", "freq": 900}]),
], [{"t": 0.0, "name": "cut", "hit": True}], lufs=-15)

# AS5 shadow step: the dash through (windup cue) and the ambush (hit cue) ----------------------------------------------
R["as5-windup"] = recipe("as5-windup", 0.8, [
    cloth(0.0, -10, True),
    foot(0.02, -9, -0.4),
    swish("afterimages + crimson streak: through the air", 0.12, -8, -3, 0.45),
    L("the cut going through: knife slice", 0.3, SLICE, role="attack", anchor="onset", jitter=LOCK),
    L("the cut: flesh", 0.31, MEAT, gain=-9, anchor="onset"),
    foot(0.42, -9, 0.4, " (past)"),
    L("the white afterimage waits: blade turned", 0.5, KNIFE3, gain=-15),
], [{"t": 0.3, "name": "through", "hit": False}], lufs=-16, fade=0.08)

R["as5-hit"] = recipe("as5-hit", 1.6, [
    L("ambush: blade from behind", 0.0, STAB, role="attack", anchor="onset", jitter=LOCK),
    L("ambush: the other side's slash", 0.035, SLASH, gain=-4, anchor="onset"),
    L("ambush: flesh and bone", 0.01, CARNE, gain=-3, anchor="onset"),
    glass("white flash + X: glass smashes", 0.025, GSMASH, -7, 500),
    L("dark cores: heavy body", 0.03, HEAVY2, gain=-5, anchor="onset"),
    L("toon crown: ground weight", 0.02, IBIG, bus="sub", gain=-5, anchor="onset"),
    L("ring tail (room)", 0.06, ITAIL, gain=-18),
], [{"t": 0.0, "name": "ambush", "hit": True}], lufs=-13)

# AS6 venom fan: nine knives up, a ring in the sky, the rain ------------------------------------------------------------
R["as6-windup"] = recipe("as6-windup", 0.7, [
    cloth(0.0, -9, True),
    L("flip: body turns in the air", 0.1, SWOOSH, gain=-12, chain=[{"op": "pitch", "st": -2}, {"op": "trim", "start": 0, "dur": 0.5}, {"op": "fade", "in": 0.05, "out": 0.2}]),
    L("knives drawn (1)", 0.05, KNIFE1, gain=-9, pan=-0.3),
    L("knives drawn (2)", 0.14, KNIFE2, gain=-10, pan=0.3),
    L("knives drawn (3)", 0.22, KNIFE3, gain=-11),
    swish("knives thrown up", 0.3, -9, 4, 0.25),
    swish("knives thrown up (2)", 0.34, -12, 6, 0.22),
], [{"t": 0.62, "name": "rain", "hit": False}], lufs=-17, fade=0.08)

R["as6-hit"] = recipe("as6-hit", 1.8, [
    L("knives land: slice (1)", 0.0, SLICE, role="attack", anchor="onset", jitter=LOCK),
    L("knives land: stab (2)", 0.04, STAB, gain=-5, anchor="onset", pan=-0.4),
    L("knives land: slice (3)", 0.05, SLICE2, gain=-6, anchor="onset", pan=0.4),
    L("knives land: stab (4)", 0.075, STAB, gain=-8, anchor="onset", pan=0.2, chain=[{"op": "pitch", "st": 1.5}]),
    L("knives land: flesh", 0.02, MEAT, gain=-7, anchor="onset"),
    L("toon crown: ground weight", 0.02, IBIG, bus="sub", gain=-8, anchor="onset"),
], [{"t": 0.0, "name": "rain", "hit": True}], lufs=-14)

# AS7 death mark: the mark, six blinks drawing the star, the shatter, the ring, a last crunch ----------------------------
R["as7-windup"] = recipe("as7-windup", 0.85, [
    L("hex mark over the target: steel left ringing", 0.0, CLASH2, gain=-18, chain=[{"op": "highpass", "freq": 700}, {"op": "trim", "start": 0.05, "dur": 0.7}, {"op": "fade", "in": 0.1, "out": 0.3}]),
    cloth(0.25, -11, True),
] + [swish("blink {}: star line".format(i + 1), 0.4 + i * 0.05, -15 - (i % 2), 3 + i, 0.12) for i in range(6)] + [
    L("star lines fire: blades drawn", 0.68, KNIFE3, gain=-9),
], [{"t": 0.75, "name": "shatter", "hit": False}], lufs=-17, fade=0.08)

R["as7-hit"] = recipe("as7-hit", 2.2, [
    L("the strike: steel", 0.0, STAB, role="attack", anchor="onset", jitter=LOCK),
    glass("he shatters: glass smash", 0.022, GSMASH, -3, 400),
    L("strike: flesh", 0.01, CARNE, gain=-5, anchor="onset"),
    L("glowing chips: rubble", 0.05, RUBBLE, gain=-12, chain=[{"op": "highpass", "freq": 300}]),
    L("toon crown: ground weight", 0.02, IBIG, bus="sub", gain=-4, anchor="onset"),
    L("ring collapses: blade sheathed", 1.15, SHEATH, gain=-10),
    L("last crunch: body", 1.45, BODY, gain=-10, anchor="onset"),
    L("ring tail (room)", 0.06, ITAIL, gain=-17),
], [{"t": 0.0, "name": "shatter", "hit": True}], lufs=-13)

for name, r in R.items():
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(r, f, indent=1)
print(len(R), "recipes")

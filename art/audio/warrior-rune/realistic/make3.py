"""Warrior sound rebuild v3, realistic (Orel 12-09: "the sound sounds very bad, more realistic"). v3 removes every
synth or processed layer: no generated whoosh, no owner-charge riser/aura/crackle/roar/rumble, no combat snap, no gravel
(toy debris). Replacements are real recordings: whoosh_med_mid fs449994, Long Crackle fs582631 (sparks), a slow sword draw
fs423935 (gathers), earthquake fs222521 (rumble), wind gust fs738085, a blow torch fs668375 (fury), rubble fs691985.
Was: Warrior sound rebuild v2 (sfx-designer full workflow, Orel 12-09: "far more realistic").

Direction: every beat is first a PHYSICAL event (real steel, armour and cloth moving, feet on stone, a blade
into flesh, stone breaking) recorded, layered transient / body / tail, in one short shared room. The magic
(electric edge, red force, charge) sits 10-16 dB under the physical layers and never owns an attack.
Every layer is named after the visual layer or body motion it voices; times are the event clock of
WarriorFXConfig.Rune.Beats. Sources: the skill's CC0 library (Freesound originals, Kenney) and the
owner-* recordings; synthesis only for air under the smoke.  Run: python make2.py -> recipes/<name>.json
"""

import json
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recipes3")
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


R = {}

R["w2-hit-small"] = recipe("w2-hit-small", 0.8, [
    L("slash flipbook: blade bites (steel)", 0.0, STAB, role="attack", anchor="onset", jitter=LOCK),
    L("slash flipbook: into flesh", 0.008, MEAT, gain=-3, anchor="onset"),
    L("spikes + ring: body thump", 0.02, BODY, gain=-4, anchor="onset"),
    L("spikes + ring: weight", 0.02, IBODY, bus="sub", gain=-8, anchor="onset"),
    magic("sparks + embers (edge static)", 0.01, STATIC, -16, 0.25),
    smoke(0.05, -18, 0.35),
], [{"t": 0.0, "name": "contact", "hit": True}], lufs=-15)

R["w2-hit-big"] = recipe("w2-hit-big", 1.5, [
    L("crunch + invert frames: blade into armour", 0.0, CLASH3, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "peak", "freq": 3300, "db": -6, "q": 5}, {"op": "fade", "in": 0, "out": 0.5}]),
    L("dark cores + slash: flesh and bone", 0.01, CARNE, gain=-2, anchor="onset"),
    L("dark cores: heavy body", 0.02, HEAVY, gain=-3, anchor="onset"),
    L("toon crown / rings: ground weight", 0.02, IBIG, bus="sub", gain=-4, anchor="onset", chain=[{"op": "subharmonic", "mix": 0.4}]),
    L("toon crown / rings: body thud", 0.03, BODYFALL, gain=-8, anchor="onset", chain=[{"op": "highpass", "freq": 90}]),
    magic("spark crackle + light", 0.03, CRACK, -15, 0.45),
    L("ring tail (room)", 0.06, ITAIL, gain=-16, chain=[{"op": "fade", "in": 0.02, "out": 0.6}]),
], [{"t": 0.0, "name": "crunch", "hit": True}], lufs=-13)

R["w3-charge"] = recipe("w3-charge", 1.2, armour(0.0, -10, True) + [
    foot(0.02, -8, -0.2),
    L("drag sparks: blade tip on stone", 0.06, SCRAPE, gain=-5, chain=[{"op": "highpass", "freq": 250}, {"op": "env", "points": [[0, 0], [0.44, 0], [0.48, -10]]}, {"op": "fade", "in": 0.04, "out": 0.25}]),
    L("cyan tip glow: steel ring", 0.1, UNSH, gain=-12, chain=[{"op": "highshelf", "freq": 3500, "db": -9}, {"op": "fade", "in": 0.1, "out": 0.2}]),
    magic("shrinking red ring (gather)", 0.0, RISER, -16, 0.5, hp=300),
    L("full charge: gauntlet clamps the hilt", 0.55, SNAP, role="attack", anchor="onset", gain=7),
    L("full charge: hilt rings", 0.58, HILT, gain=-8, anchor="onset"),
    L("full charge: armour settles", 0.59, ARM2, gain=-6, anchor="onset"),
    magic("full charge spark", 0.57, CRACK, -16, 0.3),
], [{"t": 0.55, "name": "full charge", "hit": True}], lufs=-16, fade=0.3)

R["w3-drag"] = recipe("w3-drag", 0.95, [
    L("drag sparks: blade tip on stone", 0.0, F(530075, 0.3, 0.9), gain=-4, chain=[{"op": "highpass", "freq": 250}, {"op": "fade", "in": 0.12, "out": 0.3}]),
    L("drag: grit under the tip", 0.05, GRAVEL, gain=-16, chain=[{"op": "trim", "start": 0.4, "dur": 0.8}, {"op": "pitch", "st": -4}, {"op": "highshelf", "freq": 4000, "db": -6}, {"op": "fade", "in": 0.1, "out": 0.3}]),
    magic("held edge static", 0.05, STATIC, -20, 0.8),
], [], lufs=-19, fade=0.25)


def spin(t0, gather):
    out = ([] if not gather else [magic("whirl gather (surge)", 0.0, RISER, -14, 0.12, hp=300)]) + armour(t0 - 0.04, -8, True) + [
        foot(t0 - 0.02, -6, -0.3),
        L("swoosh: the heavy blade's arc", t0, SWOOSH, gain=-4, anchor="peak", chain=[{"op": "pitch", "st": -3}, {"op": "env", "points": [[0, 0], [0.12, 0], [0.2, -16]]}]),
        L("swoosh: cyan edge cuts", t0 + 0.04, SLASH2, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "env", "points": [[0, 0], [0.09, 0], [0.18, -22]]}]),
        foot(t0 + 0.2, -9, 0.3, " (2)"),
        L("prings on the floor: stone cracks", 0.37, RUBBLE, gain=-1, anchor="onset"),
        L("prings: ground thud", 0.37, IBODY, bus="sub", gain=0, anchor="onset", chain=[{"op": "subharmonic", "mix": 0.4}]),
        L("prings: body", 0.38, HEAVY, gain=-5, anchor="onset"),
        magic("waist rings (red force)", t0 + 0.03, CRACK, -17, 0.18),
        smoke(0.42, -15),
        L("dust settles", 0.45, GRAVEL, gain=-17, chain=[{"op": "trim", "start": 0.3, "dur": 0.7}, {"op": "pitch", "st": -5}, {"op": "highshelf", "freq": 4000, "db": -6}, {"op": "fade", "in": 0.05, "out": 0.35}]),
    ]
    return out


B_SPIN = [{"t": 0.16, "name": "cut"}, {"t": 0.37, "name": "prings", "hit": True, "dropout_before": True}]
R["w3-release"] = recipe("w3-release", 1.4, spin(0.12, False), B_SPIN, lufs=-13)
R["w-whirl"] = recipe("w-whirl", 1.5, spin(0.12, True), B_SPIN, lufs=-13)

R["w4-windup"] = recipe("w4-windup", 0.6, armour(0.0, -8) + [
    foot(0.0, -6, -0.2),
    L("tip glow: blade turned (steel)", 0.02, UNSH, gain=-9, jitter={"time_ms": 15, "pitch_st": 1.2, "gain_db": 2}, chain=[{"op": "fade", "in": 0.04, "out": 0.25}]),
    magic("shrinking ring (gather)", 0.0, RISER, -15, 0.45, hp=300),
], [], lufs=-18, fade=0.12)

R["w4-strike"] = recipe("w4-strike", 1.2, [
    foot(0.0, -3, -0.1),
    L("push-off: armour lurch", 0.0, ARM2, gain=-7, anchor="onset"),
    L("streak beam: the thrust cuts air", 0.01, SLASH, role="attack", anchor="onset", jitter=LOCK),
    L("afterimages: body rushes", 0.0, SHOVEL, gain=-9, chain=[{"op": "trim", "start": 0, "dur": 0.3}, {"op": "fade", "in": 0.02, "out": 0.12}]),
    L("cloth whips", 0.03, CLOTH, gain=-12, chain=[{"op": "trim", "start": 0.2, "dur": 0.4}, {"op": "fade", "in": 0.02, "out": 0.15}]),
    magic("streak beam (edge static)", 0.02, STATIC, -18, 0.25),
    L("skid: boots grind to a stop", 0.25, SKID, gain=-4, chain=[{"op": "highpass", "freq": 120}, {"op": "fade", "in": 0.01, "out": 0.35}]),
    smoke(0.27, -16),
], [{"t": 0.01, "name": "launch", "hit": True}], lufs=-14)

R["w4-stars"] = recipe("w4-stars", 1.0, stars(0.0, -6), [], lufs=-20, tags=(), fade=0.3)
R["w4-stars"]["master"]["chain"] = [{"op": "highpass", "freq": 250}]
R["w4-stars"]["master"]["mono_lows_hz"] = 400

R["w-cut"] = recipe("w-cut", 0.7, armour(0.0, -10) + [
    L("swoosh: the cut", 0.02, SLASH2, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "fade", "in": 0, "out": 0.25}]),
    L("swoosh: weight", 0.0, SWOOSH, gain=-6, anchor="peak", chain=[{"op": "pitch", "st": -4}]),
], [{"t": 0.02, "name": "cut", "hit": True}], lufs=-15)

R["w5-guard"] = recipe("w5-guard", 0.8, [
    L("body: arms + cloth rise", 0.07, CLOTH, gain=-10, chain=[{"op": "trim", "start": 0.15, "dur": 0.4}, {"op": "fade", "in": 0.03, "out": 0.2}]),
    foot(0.08, -9, 0.1),
    L("blade raised: guard locks (gauntlet on hilt)", 0.0, SNAP, role="attack", anchor="onset", gain=4, chain=[{"op": "highpass", "freq": 200}]),
    L("blade raised: armour plate", 0.006, ARM1, anchor="onset", gain=-5),
    L("blade raised: hilt rings", 0.02, HILT, gain=-8, anchor="onset"),
    L("cyan edge beam: steel hums", 0.05, UNSH, gain=-11, chain=[{"op": "fade", "in": 0.02, "out": 0.3}]),
    magic("cyan edge beam (static)", 0.06, STATIC, -20, 0.6),
], [{"t": 0.0, "name": "raise", "hit": True}], lufs=-15.5)

R["w5-blocked"] = recipe("w5-blocked", 1.2, [
    L("crunch at the blade: steel on steel", 0.0, CLASH, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "peak", "freq": 3318, "db": -8, "q": 6}, {"op": "fade", "in": 0, "out": 0.5}]),
    L("crunch: the blow's weight on his arms", 0.01, HEAVY2, gain=-4, anchor="onset"),
    L("hex sigil + red ring: armour shudders", 0.02, ARM2, gain=-7, anchor="onset"),
    L("hex sigil + red ring: weight", 0.02, IBODY, bus="sub", gain=-6, anchor="onset"),
    L("black shards: grit", 0.04, RUBBLE, gain=-16, anchor="onset", chain=[{"op": "highpass", "freq": 300}, {"op": "fade", "in": 0, "out": 0.25}]),
    L("skid trail: boots pushed back", 0.1, SKID, gain=-7, chain=[{"op": "highpass", "freq": 120}, {"op": "fade", "in": 0.01, "out": 0.3}]),
    smoke(0.06, -17),
], [{"t": 0.0, "name": "block", "hit": True}], lufs=-14)

R["w6-parry"] = recipe("w6-parry", 1.5, armour(0.0, -10) + [
    L("white + red rings, flash: the blades meet", 0.0, CLASH2, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "peak", "freq": 1912, "db": -6, "q": 6}, {"op": "fade", "in": 0, "out": 0.6}]),
    L("crunch: the attacker's blade thrown off", 0.03, DRAW, gain=-8, chain=[{"op": "trim", "start": 0.15, "dur": 0.4}, {"op": "fade", "in": 0, "out": 0.2}]),
    L("pring: weight", 0.02, IBODY, bus="sub", gain=-5, anchor="onset"),
    L("pring: body", 0.02, BODY2, gain=-6, anchor="onset"),
    magic("sparks", 0.01, STATIC, -16, 0.4),
] + stars(0.3, -14), [{"t": 0.0, "name": "parry", "hit": True}], lufs=-13)

R["w-cry-windup"] = recipe("w-cry-windup", 0.6, armour(0.0, -8, True) + [
    L("deep breath in (chest)", 0.02, CLOTH2, gain=-10, chain=[{"op": "trim", "start": 0.1, "dur": 0.5}, {"op": "fade", "in": 0.1, "out": 0.08}]),
    smoke(0.05, -14, 0.45),
    magic("power gathers", 0.0, RUMBLE, -16, 0.5, hp=150),
], [], lufs=-18, fade=0.08)

R["w-cry"] = recipe("w-cry", 2.4, [
    L("roar (zoom, tint, shake)", 0.0, ROAR, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "distort", "drive_db": 4, "mix": 0.2}, {"op": "fade", "in": 0, "out": 0.5}]),
    L("roar: chest", 0.0, CROAR, gain=-9, chain=[{"op": "pitch", "st": -12}, {"op": "fade", "in": 0.01, "out": 0.5}]),
    L("stamp: boot plants", 0.0, STEP2, gain=-4, anchor="onset", chain=[{"op": "highshelf", "freq": 5000, "db": -4}]),
    L("crunch at the chest: armour flexes", 0.01, ARM2, gain=-8, anchor="onset"),
    L("roar wave 1-3 (floor rings): ground thumps", [0.0, 0.14, 0.28], IBODY, bus="sub", gain=-3, anchor="onset", copy_gain_db=[0, -2, -4], chain=[{"op": "subharmonic", "mix": 0.4}]),
    L("roar wave 1-3: dust lifts", [0.02, 0.16, 0.30], RUBBLE, gain=-14, anchor="onset", copy_gain_db=[0, -2, -4], copy_pan=[-0.4, 0.4, 0.0]),
    L("roar waves (air rings): air push", [0.0, 0.14, 0.28], STAFF, gain=-12, copy_pan=[-0.4, 0.4, 0.0], chain=[{"op": "pitch", "st": -2}]),
    magic("fury embers + aura", 0.1, AURA, -14, 2.1, hp=200),
], [{"t": 0.0, "name": "roar", "hit": True}], lufs=-12, fade=0.6)

R["w-sky-windup"] = recipe("w-sky-windup", 0.75, [
    L("takeoff: legs drive off (boots)", 0.0, STEP2, role="attack", anchor="onset", gain=-2),
    L("takeoff: armour + body lift", 0.0, ARM2, gain=-7, anchor="onset"),
    L("takeoff: air", 0.02, SWOOSH, gain=-5, chain=[{"op": "pitch", "st": -5}]),
    L("takeoff smoke: grit kicked up", 0.05, GRAVEL, gain=-12, chain=[{"op": "trim", "start": 0.0, "dur": 0.4}, {"op": "pitch", "st": -4}, {"op": "highshelf", "freq": 4000, "db": -6}, {"op": "fade", "in": 0, "out": 0.25}]),
    L("blade of light: blade raised overhead (steel)", 0.21, F(530075, 0.2, 0.32), gain=-12, chain=[{"op": "highpass", "freq": 300}, {"op": "fade", "in": 0.05, "out": 0.2}]),
    magic("blade of light (rising)", 0.21, RISER, -14, 0.45, hp=300),
], [{"t": 0.0, "name": "takeoff", "hit": True}], lufs=-15, fade=0.05)

R["w-sky-land"] = recipe("w-sky-land", 2.2, [
    L("swoosh: the drop", 0.0, SHOVEL, gain=-8, chain=[{"op": "trim", "start": 0, "dur": 0.18}, {"op": "fade", "in": 0.03, "out": 0.03}]),
    L("hit 1.5: invert frames (stone crash)", 0.0, STONECRASH, role="attack", anchor="onset", jitter=LOCK, chain=[{"op": "pitch", "st": -4}]),
    L("hit 1.5: blade + body slam into stone", 0.005, RUBBLE, gain=-1, anchor="onset", chain=[{"op": "pitch", "st": -5}]),
    L("hit 1.5: armoured body lands", 0.01, HEAVYMETAL, gain=-6, anchor="onset", chain=[{"op": "fade", "in": 0, "out": 0.8}]),
    L("prings + cyan ring: ground weight", 0.01, IBIG, bus="sub", gain=-1, anchor="onset", chain=[{"op": "subharmonic", "mix": 0.6}]),
    L("crack decal: ground splits", 0.03, HITREV, gain=-8, anchor="onset", chain=[{"op": "trim", "start": 0, "dur": 1.2}, {"op": "fade", "in": 0, "out": 0.6}]),
    L("14 rocks: rubble falls", 0.18, RUBBLE, gain=-6, anchor="onset", chain=[{"op": "pitch", "st": -3}]),
    L("14 rocks: dirt rains down", 0.3, S("owner-impact/impact_roll_01.wav", 0, 1.6, ch=2), gain=-12, chain=[{"op": "highshelf", "freq": 3000, "db": -6}, {"op": "fade", "in": 0.05, "out": 0.6}]),
    magic("light + sparks", 0.02, STATIC, -16, 0.5),
    L("smoke column (room tail)", 0.08, ITAIL, gain=-14, chain=[{"op": "fade", "in": 0.02, "out": 0.8}]),
], [{"t": 0.0, "name": "landing", "hit": True}], lufs=-11, fade=0.6)

for name, r in R.items():
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(r, f, indent=1)
print(len(R), "recipes")

"""V4 Mage combat moves, written by hand as motion sheets (rig-animator motion-sheet.md + craft.md), staff poses as
grip + direction (resolve.py turns them into fists on the shaft). Lengths and Hit times are the game's own
(SampleMovePaths FM3_*), so combat timing is unchanged. Writes src/FM4_<Move>.json.
    python author.py
"""
import copy, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
TS = json.load(open(os.path.join(HERE, "src", "FM4_Tsunami.json"), encoding="utf-8"))
STANCE = TS["poses"]["stance"]
LEGS = {"lLeg": STANCE["lLeg"], "rLeg": STANCE["rLeg"]}


def P(root=None, chest=None, head=None, staff=None, lArm=None, toe=None):
    p = {"root": dict(STANCE["root"], **(root or {}))}
    p["chest"] = chest or STANCE["chest"]
    p["head"] = head or STANCE["head"]
    p["staff"] = staff or STANCE["staff"]
    p["lArm"] = lArm or STANCE["lArm"]
    p.update(copy.deepcopy(LEGS))
    if toe is not None:
        p["rLeg"]["toe"] = toe
    return p


def sheet(name, length, about, poses, keys, events, loop=False, weight="medium", hitstop=None):
    merged = []
    for k in keys:  # a held strike is one key with a drifting `hold`, never a bare repeated key
        if merged and merged[-1]["pose"] == k["pose"]:
            prev = merged[-1]
            prev["hold"] = round(k["t"] - prev["t"] + k.get("hold", 0), 3)
            continue
        merged.append(k)
    keys = merged
    s = {"name": name, "about": about, "feel": "snap", "role": "player", "weight": weight, "fps": 60,
         "length": length, "loop": loop, "priority": "Idle" if loop else "Action",
         "lag": TS["lag"], "cascade": TS["cascade"], "poses": dict(poses, stance=STANCE), "keys": keys,
         "events": events}
    if hitstop:
        s["hitstop"] = hitstop
    json.dump(s, open(os.path.join(HERE, "src", name + ".json"), "w", encoding="utf-8"), indent=1)
    print("wrote", name)


def K(t, pose, ease=None, hold=None, **parts):
    k = {"t": t, "pose": pose}
    if ease:
        k["ease"] = ease
    if hold:
        k["hold"] = hold
    if parts:
        k["parts"] = parts
    return k


PALM = lambda reach, end=(-40, 0, -10), pole=(-0.8, -0.6, 0.2): {"reach": list(reach), "pole": list(pole), "end": list(end)}

# Bolt 1: a short right-hand jab, staff head punched at chest height (0.1 s startup is the game's).
sheet("FM4_Bolt1", 0.6, "Firebolt 1: staff jab. Cock (hips back) -> crystal punched forward at chest height -> hold -> stance.",
      {"cock": P({"turn": -22, "lift": -0.1}, [2, -14, 0], [0, 16, 0], {"grip": [0.45, -0.28, 0.22], "dir": [0.25, 0.6, -0.75], "rpole": [0.9, -0.6, 0.3]}),
       "thru": P({"turn": 13, "lift": -0.11, "lean": [-9, 0], "move": [0, 0, -0.07]}, [-5, 12, 0], [-2, -5, 0], {"grip": [0.37, -0.19, -0.88], "dir": [0.02, 0.3, -0.95], "rpole": [1, -0.4, 0.1]}, PALM([-0.35, -0.5, -0.4]), toe=-11),
       "jab": P({"turn": 10, "lift": -0.11, "lean": [-8, 0], "move": [0, 0, -0.06]}, [-4, 10, 0], [-2, -4, 0], {"grip": [0.38, -0.2, -0.78], "dir": [0.02, 0.3, -0.95], "rpole": [1, -0.4, 0.1]}, PALM([-0.35, -0.5, -0.4]), toe=-10)},
      [K(0, "stance"), K(0.045, "cock", "out"), K(0.1, "jab", "flow"), K(0.15, "thru", "over", 0.06), K(0.3, "jab", "inout"), K(0.6, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.1}, {"name": "Cast", "t": 0.1}], hitstop=[{"t": 0.1, "frames": 0}])

# Bolt 2: backhand sweep right-to-left, the left palm follows the bolt out.
sheet("FM4_Bolt2", 0.6, "Firebolt 2: backhand sweep. Staff carried out to the right -> swept across to the front-left -> left palm follows -> stance.",
      {"out": P({"turn": -30, "lift": -0.1}, [2, -22, -4], [0, 22, 0], {"grip": [0.65, -0.35, -0.2], "dir": [0.65, 0.45, -0.6], "rpole": [1, -0.5, 0.3]}),
       "sweep": P({"turn": 24, "lift": -0.12, "lean": [-6, 0]}, [-2, 20, 4], [0, -10, 0], {"grip": [0.05, -0.25, -0.72], "dir": [-0.75, 0.3, -0.6], "rpole": [0.8, -0.8, 0.2]}, PALM([-0.45, -0.25, -0.75]), toe=-14)},
      [K(0, "stance"), K(0.05, "out", "flow"), K(0.1, "sweep", "in"), K(0.18, "sweep", "over", 0.12), K(0.6, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.1}, {"name": "Cast", "t": 0.1}], hitstop=[{"t": 0.1, "frames": 0}])

# Bolt 3: finisher, two-handed overhead slam.
sheet("FM4_Bolt3", 0.95, "Firebolt 3 finisher: both fists on the shaft, staff raised over the head (weight back) -> slammed down to the front -> held -> recovery.",
      {"raise": P({"turn": -10, "lift": -0.04, "lean": [8, 0]}, [8, -6, 0], [6, 6, 0], {"grip": [0.25, 0.5, -0.05], "dir": [0.05, 0.55, 0.83], "two": -0.45, "rpole": [0.9, -0.3, 0.3], "lpole": [-0.9, -0.3, 0.3]}),
       "mid": P({"turn": 2, "lift": -0.12, "lean": [-4, 0]}, [0, 0, 0], [0, 2, 0], {"grip": [0.22, 0.25, -0.55], "dir": [0.02, 0.6, -0.8], "two": -0.43, "rpole": [0.9, -0.4, 0.2], "lpole": [-0.9, -0.5, 0.2]}),
       "slam": P({"turn": 6, "lift": -0.22, "lean": [-16, 0], "move": [0, 0, -0.1]}, [-10, 6, 0], [-6, 0, 0], {"grip": [0.2, -0.35, -0.7], "dir": [0.0, -0.3, -0.95], "two": -0.42, "rpole": [0.9, -0.6, 0.2], "lpole": [-0.8, -0.8, 0.2]}, toe=-24)},
      [K(0, "stance"), K(0.16, "raise", "out", 0.03), K(0.205, "mid", "flow"), K(0.24, "slam", "in"), K(0.34, "slam", "over", 0.2), K(0.95, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.24}, {"name": "Cast", "t": 0.24}], weight="heavy", hitstop=[{"t": 0.24, "frames": 0}])

# Eruption charge (loop): crouched over the staff planted upright, both fists on it, gathering.
CH_A = P({"lift": -0.16, "turn": -6, "lean": [-6, 0]}, [-6, 0, 0], [-8, 4, 0], {"grip": [0.15, -0.35, -0.5], "dir": [0.05, 1, -0.1], "two": -0.35, "rpole": [0.9, -0.6, 0.2], "lpole": [-0.9, -0.6, 0.2]})
CH_B = P({"lift": -0.2, "turn": -6, "lean": [-9, 0]}, [-9, 2, 0], [-10, 2, 0], {"grip": [0.15, -0.4, -0.52], "dir": [0.05, 1, -0.12], "two": -0.35, "rpole": [0.9, -0.6, 0.2], "lpole": [-0.9, -0.6, 0.2]})
sheet("FM4_Eruption_Charge", 1.2, "Volcanic Eruption charge loop: crouched over the upright staff, both fists on it, breathing down into it.",
      {"a": CH_A, "b": CH_B}, [K(0, "a"), K(0.6, "b", "inout"), K(1.2, "a", "inout")], [], loop=True)
del json  # keep names tidy
import json
sheet("FM4_Eruption", 0.75, "Volcanic Eruption release: from the charge crouch the staff butt is driven into the ground, left palm slaps down beside it -> held -> rise to stance.",
      {"a": CH_A, "up": P({"lift": -0.1, "turn": -18, "lean": [2, 0]}, [-2, 0, 0], [-6, 4, 0], {"grip": [0.15, -0.25, -0.5], "dir": [0.05, 1, -0.1], "rpole": [0.9, -0.6, 0.2]}, PALM([-0.4, 0.1, -0.3], (-40, 0, 0))), "drive": P({"lift": -0.28, "turn": 8, "lean": [-12, 0]}, [-12, 0, 0], [-12, 0, 0], {"grip": [0.2, -0.72, -0.42], "dir": [0.05, 1, -0.12], "rpole": [0.9, -0.6, 0.2]}, PALM([-0.35, -0.9, -0.35], (-80, 0, 0)), toe=-8)},
      [K(0, "a"), K(0.045, "up", "out"), K(0.09, "drive", "over"), K(0.16, "drive", "over", 0.2), K(0.75, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.09}, {"name": "Cast", "t": 0.09}], weight="heavy", hitstop=[{"t": 0.09, "frames": 0}])

# Vortex: staff whirled from low behind-right up over to front-left, left arm flung wide.
sheet("FM4_Vortex", 0.85, "Fire Vortex: staff dropped low behind the right hip -> whirled up and over to high front-left -> left arm flung wide -> stance.",
      {"low": P({"turn": -34, "lift": -0.16}, [4, -28, -6], [0, 26, 0], {"grip": [0.5, -0.55, 0.2], "dir": [0.6, -0.35, 0.72], "rpole": [0.9, -0.6, 0.3]}),
       "whirl": P({"turn": 26, "lift": -0.1, "lean": [-4, -3]}, [-6, 22, 6], [-6, -8, 0], {"grip": [0.15, 0.4, -0.55], "dir": [-0.5, 0.6, -0.62], "rpole": [1, -0.3, 0.1]}, PALM([-0.95, -0.1, -0.2], (0, 0, -60)), toe=-12)},
      [K(0, "stance"), K(0.14, "low", "out", 0.03), K(0.24, "whirl", "in"), K(0.34, "whirl", "over", 0.15, lArm={"dt": 0.03}), K(0.85, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.24}, {"name": "Cast", "t": 0.24}])

# Barrier: staff planted upright at the right, left palm pushed out flat.
sheet("FM4_Barrier", 0.85, "Inferno Barrier: staff lifted -> planted upright at the right side, weight down, left palm pushed flat forward -> held -> stance.",
      {"lift": P({"turn": -26, "lift": -0.03}, [2, -22, 0], [0, 10, 0], {"grip": [0.35, -0.3, -0.3], "dir": [0.05, 1, -0.05], "rpole": [0.8, -0.8, 0.3]}, PALM([-0.12, -0.3, 0.02], (-20, 0, 0))),
       "plant": P({"turn": 14, "lift": -0.2, "lean": [-6, 0]}, [-6, 20, 0], [-4, -4, 0], {"grip": [0.38, -0.5, -0.35], "dir": [0.03, 1, -0.06], "rpole": [0.8, -0.8, 0.3]}, PALM([-0.1, -0.05, -1.0], (-80, 0, 0)), toe=-6),
       "brace": P({"turn": 20, "lift": -0.26, "lean": [-10, 0]}, [-6, 20, 0], [-4, -4, 0], {"grip": [0.38, -0.5, -0.35], "dir": [0.03, 1, -0.06], "rpole": [0.8, -0.8, 0.3]}, PALM([-0.1, -0.05, -1.0], (-80, 0, 0)), toe=-6)},
      [K(0, "stance"), K(0.12, "lift", "out", 0.05), K(0.24, "plant", "flow"), K(0.32, "brace", "over", 0.25), K(0.85, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.24}, {"name": "Cast", "t": 0.24}])

# Meteors: coil low, then the staff thrust straight at the sky, left hand raised, head up.
sheet("FM4_Meteors", 1.1, "Meteor Barrage: crouch with the staff low -> staff thrust straight up to the sky, left hand up with it, head tilted up -> held -> stance.",
      {"coil": P({"turn": -18, "lift": -0.2, "lean": [-6, 0]}, [-6, -12, 0], [-4, 10, 0], {"grip": [0.3, -0.7, -0.2], "dir": [0.1, 0.9, -0.4], "two": -0.4, "rpole": [0.9, -0.6, 0.3], "lpole": [-1, -0.3, 0.3]}),
       "call": P({"turn": 4, "lift": -0.02, "lean": [8, 0]}, [10, 2, 0], [22, 0, 0], {"grip": [0.3, 0.85, -0.1], "dir": [0.05, 1, 0.02], "rpole": [1, -0.2, 0.2]}, PALM([-0.35, 0.8, -0.25], (0, 0, -20), (-1, -0.3, 0.3)), toe=-16)},
      [K(0, "stance"), K(0.3, "coil", "out", 0.06), K(0.44, "call", "in"), K(0.56, "call", "over", 0.3), K(1.1, "stance", "inout")],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.44}, {"name": "Cast", "t": 0.44}], weight="heavy")

# Solar charge (loop): staff held overhead crosswise in both fists, gathering the sun.
SO_A = P({"lift": -0.1, "lean": [6, 0]}, [8, 0, 0], [16, 0, 0], {"grip": [0.4, 0.62, -0.2], "dir": [-0.95, 0.2, -0.1], "two": 0.85, "rpole": [1, -0.2, 0.2], "lpole": [-1, -0.2, 0.2]})
SO_B = P({"lift": -0.13, "lean": [8, 0]}, [10, 0, 0], [18, 0, 0], {"grip": [0.4, 0.68, -0.22], "dir": [-0.95, 0.2, -0.1], "two": 0.85, "rpole": [1, -0.2, 0.2], "lpole": [-1, -0.2, 0.2]})
sheet("FM4_Solar_Charge", 1.6, "Solar Cataclysm charge loop: staff held crosswise over the head in both fists, chest open to the sky, breathing.",
      {"a": SO_A, "b": SO_B}, [K(0, "a"), K(0.8, "b", "inout"), K(1.6, "a", "inout")], [], loop=True)
sheet("FM4_Solar", 1.25, "Solar Cataclysm release: from overhead the staff is brought down two-handed to the front (Cast 0.1) -> held while the sun falls (impact 0.65) -> recovery.",
      {"a": SO_A, "back": P({"lift": -0.06, "lean": [12, 0]}, [14, 0, 0], [20, 0, 0], {"grip": [0.35, 0.6, 0.05], "dir": [-0.9, 0.25, 0.35], "two": 0.85, "rpole": [1, -0.2, 0.2], "lpole": [-1, -0.2, 0.2]}), "slam": P({"turn": 6, "lift": -0.24, "lean": [-18, 0], "move": [0, 0, -0.1]}, [-12, 4, 0], [-8, 0, 0], {"grip": [0.25, -0.3, -0.72], "dir": [0.0, -0.2, -0.98], "two": -0.42, "rpole": [0.9, -0.6, 0.2], "lpole": [-0.8, -0.8, 0.2]}, toe=-24)},
      [K(0, "a"), K(0.04, "back", "out"), K(0.1, "slam", "in"), K(0.2, "slam", "over", 0.45), K(1.25, "stance", "inout")],
      [{"name": "Hit", "t": 0.1}, {"name": "Cast", "t": 0.1}, {"name": "Impact", "t": 0.65}], weight="heavy", hitstop=[{"t": 0.1, "frames": 0}])

# Step: quick evasive lean, staff trailing behind.
sheet("FM4_Step", 0.45, "Flame Step: body tips low and forward, staff swept back to trail behind, left arm back -> stance.",
      {"go": P({"lift": -0.16, "lean": [-20, 0], "turn": -6}, [-10, 0, 0], [-4, 0, 0], {"grip": [0.42, -0.5, 0.25], "dir": [0.12, 0.25, 0.96], "rpole": [0.9, -0.5, 0.3]}, PALM([-0.35, -0.6, 0.45], (0, 0, -20)))},
      [K(0, "stance"), K(0.08, "go", "out"), K(0.15, "go", "flow"), K(0.22, "go", "over", 0.04), K(0.4, "stance", "out", 0.05)],
      [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.15}])

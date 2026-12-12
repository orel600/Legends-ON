"""Meteor Barrage casting animation (2026-12-12 benchmark), a rig-animator motion sheet written by hand
(motion-sheet.md + craft.md). Staff poses are grip + direction, resolved to fists by ../v4 resolve (../v3/staff.py).
Refs: Flow 209 (charge / cast / release / peak / impact / aftermath), 211-214 (staff upright in the right fist, the
left palm open to the sky, then flung at the ground where the rocks land).
Beats: settle -> GATHER (sink, coil away, staff dragged low and back, left palm low) -> SUMMON (weight drives onto the
front foot, staff thrust straight at the sky, chest open, head up; Cast) -> hold that still breathes -> COMMAND (the
left arm hurls the barrage down at the target, staff comes down to upright at the side; Direct) -> recovery.
    python author.py && python ../v4/resolve.py  (run from here; resolve reads src/ next to it: see make.sh)
"""
import copy, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
TS = json.load(open(os.path.join(HERE, "..", "v4", "src", "FM4_Tsunami.json"), encoding="utf-8"))
STANCE = TS["poses"]["stance"]
LEGS = {"lLeg": STANCE["lLeg"], "rLeg": STANCE["rLeg"]}


def P(root=None, chest=None, head=None, staff=None, lArm=None, toe=None, lLeg=None, rLeg=None):
    p = {"root": dict(STANCE["root"], **(root or {}))}
    p["chest"] = chest or STANCE["chest"]
    p["head"] = head or STANCE["head"]
    p["staff"] = staff or STANCE["staff"]
    p["lArm"] = lArm or STANCE["lArm"]
    p.update(copy.deepcopy(LEGS))
    if lLeg:
        p["lLeg"] = dict(p["lLeg"], **lLeg)
    if rLeg:
        p["rLeg"] = dict(p["rLeg"], **rLeg)
    if toe is not None:
        p["rLeg"]["toe"] = toe
    return p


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

poses = {
    # gather (v2): a deeper coil. Weight rocks back onto the rear (right) foot, hips sink and wind away, the chest
    # twists further than the hips, the staff dragged low and back across the body, left palm low and open
    "gather": P({"turn": -34, "lift": -0.3, "lean": [-12, 0], "move": [0, 0, 0.09]}, [-10, -26, 0], [-8, 18, 0],
                {"grip": [0.36, -0.66, 0.32], "dir": [0.4, 0.5, 0.78], "rpole": [0.9, -0.6, 0.3]},
                PALM([-0.58, -0.74, 0.0], (12, 0, -30), (-1, -0.4, 0.2))),
    # summon (v2): the whole body drives forward onto the front foot and up, hips first, the chest uncoils past them,
    # the staff thrust straight at the sky, head thrown back, rear heel off the ground
    "summon": P({"turn": 14, "lift": 0.05, "lean": [12, 0], "move": [0, 0, -0.15]}, [18, 12, 0], [30, -4, 0],
                {"grip": [0.32, 0.96, -0.1], "dir": [0.03, 1, 0.05], "rpole": [1, -0.2, 0.2]},
                PALM([-0.52, 0.66, -0.3], (0, 0, -30), (-1, -0.3, 0.3)), toe=-26),
    # summon held: still rising, chest opening, crystal pressed higher (a hold that lives)
    "summon_b": P({"turn": 16, "lift": 0.03, "lean": [14, 0], "move": [0, 0, -0.16]}, [21, 13, 0], [34, -6, 0],
                  {"grip": [0.32, 0.99, -0.08], "dir": [0.02, 1, 0.09], "rpole": [1, -0.2, 0.2]},
                  PALM([-0.54, 0.74, -0.26], (5, 0, -35), (-1, -0.3, 0.3)), toe=-26),
    # command (v2): the left arm hurls the barrage down at the target while the staff is driven down and planted
    # at the side (its weight lands with the body), torso turned into the throw, body leaning in over the front foot
    "command": P({"turn": 24, "lift": -0.16, "lean": [-10, 0], "move": [0, 0, -0.18]}, [-6, 20, 0], [-10, -8, 0],
                 {"grip": [0.44, -0.2, -0.16], "dir": [0.06, 1, -0.12], "rpole": [1, -0.5, 0.2]},
                 PALM([-0.18, 0.02, -0.98], (-62, 0, -10), (-0.9, -0.5, 0.1)), toe=-14),
    # settle: the body comes back over both feet, the staff stays planted, the left hand drops, breath out
    "settle": P({"turn": 2, "lift": -0.1, "lean": [0, 0], "move": [0, 0, -0.05]}, [0, 8, 0], [-4, 4, 0],
                {"grip": [0.36, -0.42, -0.24], "dir": [0.08, 1, -0.15], "rpole": [0.8, -0.8, 0.25]},
                PALM([-0.3, -0.6, -0.3], (0, 0, -12), (-0.6, -1, 0.4))),
}
keys = [K(0, "stance"), K(0.28, "gather", "out", 0.08),  # the held coil (still sinking while held)
        K(0.42, "summon", "in"), K(0.5, "summon", "over"), K(0.78, "summon_b", "inout"),  # snap up, overshoot, a living hold
        K(0.92, "command", "in"), K(1.0, "command", "over", 0.2),  # the hurl, staff planted
        K(1.4, "settle", "inout"), K(1.8, "stance", "inout")]
s = {"name": "FM5_Meteors", "about": "Meteor Barrage cast: gather -> summon (Cast 0.42) -> command (Direct 0.92) -> recovery.",
     "feel": "snap", "role": "player", "weight": "heavy", "fps": 60, "length": 1.8, "loop": False,
     "priority": "Action", "lag": TS["lag"], "cascade": TS["cascade"], "poses": dict(poses, stance=STANCE),
     "keys": keys, "hitstop": [{"t": 0.42, "frames": 0}], "events": [{"name": "Windup", "t": 0}, {"name": "Hit", "t": 0.42}, {"name": "Cast", "t": 0.42},
                              {"name": "Direct", "t": 0.92}]}
json.dump(s, open(os.path.join(HERE, "src", "FM5_Meteors.json"), "w", encoding="utf-8"), indent=1)
print("wrote FM5_Meteors")

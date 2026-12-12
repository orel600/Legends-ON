"""V4: hand-written motion sheets (src/*.json) -> rig-animator sheets (sheets/*.json).

Complements rig-animator only where it has no word for a held prop: a pose's "staff" entry (grip + direction, and
"two" for the left fist on the shaft) is turned into ordinary rArm / lArm reach + pole + end with rig-animator's own
solver (../v3/staff.py, the fist frame measured on the MageRig hand mesh = ModelSwapConfig.RigGripFrame). Everything
else in the sheet is passed through untouched; bake / motion / push / still / film are rig-animator's.
    python resolve.py [NAME ...]
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "v3"))
from staff import Staff  # noqa: E402

STAFF = Staff(os.path.join(HERE, "..", "magerig.json"))
_rp = STAFF.resolve_pose
STAFF.resolve_pose = lambda pose, limit=28.0: _rp(pose, limit)  # V4: a natural wrist, nudge past 28 deg
only = set(sys.argv[1:])
for path in sorted(glob.glob(os.path.join(HERE, "src", "*.json"))):
    src = json.load(open(path, encoding="utf-8"))
    if only and src["name"] not in only:
        continue
    sheet, report = STAFF.resolve(src)
    sheet.pop("about", None)
    out = os.path.join(HERE, "sheets", os.path.basename(path))
    with open(out, "w", encoding="utf-8") as f:
        json.dump(sheet, f, indent=1)
    print(src["name"], "wrist bend (deg) per staff pose:", report)

"""Staff-first posing for rig-animator sheets (Fire Mage V2).

A pose may say where the STAFF is instead of where the hands are:
    "staff": {"grip": [x, y, z],   # the right fist on the handle, in right-arm limb lengths from the shoulder (char frame)
              "dir": [x, y, z],    # handle -> crystal, char frame (x right, y up, -z forward)
              "two": 0.55 | None,  # the left fist this many studs up (+) / down (-) the shaft from the right one
              "rpole": [...], "lpole": [...]}
resolve(sheet) turns each such pose into ordinary rArm / lArm specs (reach + pole + end) using rig-animator's own
solver (ra.sheet.solve_key, the rig's rest frames), so the right hand's turn puts the staff exactly on `dir` and the
left fist closes on the shaft. The hand-to-staff transform is the one measured in Studio on the real MageRig after the
grip fix (12-11): staff axis in RightHand bone space, grip 0.142 studs up the palm.
"""
import copy
import math
import sys

sys.path.insert(0, r"C:/Users/orel6/.claude/skills/rig-animator/scripts")
from ra import m3  # noqa: E402
from ra.rig import Rig  # noqa: E402
from ra.sheet import Ctx, solve_key, resolve_poses  # noqa: E402

# V3: the fist frame measured on the MageRig's skinned hands (each hand bone's 470 vertices, weight > 0.6, in the
# bone's own space; ModelSwapConfig.RigGripFrame): the fist's centre and its longest axis (the knuckle row, the line a
# closed hand holds a shaft along). The left hand is the mirror image, measured the same way.
GRIP_LOCAL = (0.034, 0.177, 0.016)
AXIS_LOCAL = m3.norm((0.278, -0.066, 0.958))
LEFT_GRIP_LOCAL = (-0.034, 0.177, 0.016)
LEFT_AXIS_LOCAL = m3.norm((-0.278, -0.066, 0.958))


def to_euler(q):
    """Inverse of m3.euler (yaw * pitch * roll), degrees."""
    w, x, y, z = q
    # rotation matrix
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
         [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
         [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)]]
    # R = Ry(yaw) Rx(pitch) Rz(roll): r[1][2] = -sin(pitch)
    pitch = math.asin(max(-1.0, min(1.0, -r[1][2])))
    yaw = math.atan2(r[0][2], r[2][2])
    roll = math.atan2(r[1][0], r[1][1])
    return [round(math.degrees(pitch), 2), round(math.degrees(yaw), 2), round(math.degrees(roll), 2)]


def _twisted(axis_rest, D, twist_deg):
    return m3.qmul(m3.axis_angle(D, math.radians(twist_deg)), m3.between(axis_rest, D))


class Staff:
    def __init__(self, rig_path):
        self.rig = Rig.load(rig_path)
        self.ctx = Ctx(self.rig)
        self.rh = self.rig.nodes["RightHand"]
        self.lh = self.rig.nodes["LeftHand"]
        self.a_rest = m3.qrot(self.rh.rest[1], AXIS_LOCAL)
        self.g_rest = m3.qrot(self.rh.rest[1], GRIP_LOCAL)
        self.la_rest = m3.qrot(self.lh.rest[1], LEFT_AXIS_LOCAL)
        self.lg_rest = m3.qrot(self.lh.rest[1], LEFT_GRIP_LOCAL)

    def _hand(self, pose, key, spec_base, axis_rest, grip_rest, G, D, pole):
        """Best wrist: the elbow direction and the twist about the shaft that leave the least turn between forearm and
        hand (a fist holds the shaft across it, so the forearm must cross the staff: the elbow finds where)."""
        best = None
        side = 1 if key == "rArm" else -1
        poles = [pole] + [[side * 0.9, -0.6, 0.4], [side * 0.6, -1, -0.4], [side * 1, 0, 0], [side * 0.6, 0.4, 0.6],
                          [side * 0.3, -1, 0.8], [side * 1, -0.3, -0.6], [0, -1, 0.2], [side * 0.8, 0.6, -0.2]]
        axes = [axis_rest] if key == "rArm" else [axis_rest, m3.mul(axis_rest, -1)]
        for pl in poles:
            for ax in axes:
                r = self._hand_one(pose, key, ax, grip_rest, G, D, pl)
                if best is None or r[1] < best[1]:
                    best = r
        return best

    def _hand_one(self, pose, key, axis_rest, grip_rest, G, D, pole):
        ctx = self.ctx
        limb = ctx.limbs[key]
        best = None
        for tw in range(-180, 180, 15):
            Dh = _twisted(axis_rest, D, tw)
            W = m3.sub(G, m3.qrot(Dh, grip_rest))
            p = copy.deepcopy(pose)
            p[key] = {"reach": [0, -1, 0], "pole": pole}
            st = solve_key(ctx, p)
            base = st.bases[key]
            frame = st.frames["char"]
            reach = m3.mul(m3.qrot(m3.qinv(frame), m3.sub(W, base)), 1.0 / limb["len"])
            reach = m3.qrot(m3.qinv(ctx.B), reach)
            p[key] = {"reach": [round(c, 4) for c in reach], "pole": pole}
            st = solve_key(ctx, p)
            fore = st.turn[limb["segs"][-1].name]
            rel = m3.qmul(m3.qinv(fore), Dh)
            # V3: the wrist's BEND (swing of the hand off the forearm's line) is what reads as broken; the roll about
            # the forearm is pronation / supination, which a real forearm turns up to ~80 deg. Cost = bend, plus the
            # roll only past 70 deg.
            pts = limb["rest"]
            fdir = m3.norm(m3.sub(pts[-1], pts[-2]))
            bend = math.acos(max(-1.0, min(1.0, m3.dot(m3.qrot(rel, fdir), fdir))))
            roll = max(0.0, m3.qangle(rel) - bend)
            ang = bend + 0.5 * max(0.0, roll - math.radians(70))
            if best is None or ang < best[0]:
                best = (ang, reach, rel, tw)
        ang, reach, rel, tw = best
        end = to_euler(m3.qmul(m3.qmul(m3.qinv(ctx.B), rel), ctx.B))
        return {"reach": [round(c, 4) for c in reach], "pole": pole, "end": end}, math.degrees(ang)

    def resolve_pose(self, pose, limit=50.0):
        """As asked; when a wrist would bend past `limit` the grip and the staff's angle are nudged (at most 0.18
        limb lengths and 24 degrees) to the nearest hold a real wrist can make."""
        out, info = self._resolve_pose(pose)
        if not info or max(info.values()) <= limit:
            return out, info
        s0 = pose["staff"]
        best = (sum(info.values()), out, info)
        import itertools
        g, d = s0["grip"], m3.norm(tuple(s0["dir"]))
        perp1 = m3.norm(m3.cross(d, (0, 1, 0)) if abs(d[1]) < 0.9 else m3.cross(d, (1, 0, 0)))
        perp2 = m3.cross(d, perp1)
        for dg in itertools.product((-0.12, 0, 0.12), repeat=3):
            for a1, a2 in ((0, 0), (22, 0), (-22, 0), (0, 22), (0, -22)):
                nd = m3.qrot(m3.axis_angle(perp1, math.radians(a1)), d)
                nd = m3.qrot(m3.axis_angle(perp2, math.radians(a2)), nd)
                p = copy.deepcopy(pose)
                p["staff"] = dict(s0, grip=[g[i] + dg[i] for i in range(3)], dir=list(nd))
                o, inf = self._resolve_pose(p)
                cost = sum(inf.values()) + 40 * sum(abs(x) for x in dg) + 0.6 * (abs(a1) + abs(a2))
                if cost < best[0]:
                    best = (cost, o, dict(inf, nudged=True))
        return best[1], best[2]

    def _resolve_pose(self, pose):
        s = pose.get("staff")
        if not s:
            return pose, None
        pose = {k: v for k, v in pose.items() if k != "staff"}
        ctx = self.ctx
        probe = copy.deepcopy(pose)
        probe["rArm"] = {"reach": [0, -1, 0]}
        probe["lArm"] = {"reach": [0, -1, 0]}
        st = solve_key(ctx, probe)
        frame = st.frames["char"]
        rbase = st.bases["rArm"]
        G = m3.add(rbase, m3.mul(m3.qrot(frame, ctx.vec(s["grip"])), ctx.limbs["rArm"]["len"]))
        D = m3.norm(m3.qrot(frame, ctx.vec(s["dir"])))
        rspec, rerr = self._hand(pose, "rArm", None, self.a_rest, self.g_rest, G, D, s.get("rpole", [0.55, -1, 0.35]))
        pose["rArm"] = rspec
        info = {"wrist_r": round(rerr, 1)}
        if s.get("two") is not None:
            L = m3.add(G, m3.mul(D, s["two"]))
            lspec, lerr = self._hand(pose, "lArm", None, self.la_rest, self.lg_rest, L, D, s.get("lpole", [-0.55, -1, 0.35]))
            pose["lArm"] = lspec
            info["wrist_l"] = round(lerr, 1)
        return pose, info

    def resolve(self, sheet):
        """Every pose with a staff spec becomes plain limb specs; other poses pass through. Bases are merged first."""
        sheet = copy.deepcopy(sheet)
        flat = resolve_poses(sheet)
        report = {}
        for name, pose in flat.items():
            if pose.get("staff"):
                p, info = self.resolve_pose(pose)
                p.pop("base", None)
                sheet["poses"][name] = p
                report[name] = info
        return sheet, report

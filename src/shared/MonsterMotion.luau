--!strict
-- Heavy-monster motion written in code, for any Meshy humanoid rig (24 bones, the names below).
-- A pose is a rotation DELTA per bone in MODEL space (front +Z, up +Y, the monster's left +X), in
-- degrees as Vector3(pitch, yaw, roll), plus a Hips offset in body heights:
--   pitch > 0: the top of the part tips forward (a hanging limb swings back)
--   yaw   > 0: turns to its left
--   roll  > 0: raises the LEFT arm, lowers the RIGHT arm
-- The client turns a pose into Bone.Transform (ZoneMonsterAnimator). Previewed frame by frame on
-- both zone monsters before the port; every number below is from that preview.

export type Pose = { hips: Vector3, r: { [string]: Vector3 } }

local MonsterMotion = {}

MonsterMotion.Bones = {
	"Hips",
	"Spine02",
	"Spine01",
	"Spine",
	"neck",
	"Head",
	"LeftArm",
	"RightArm",
	"LeftForeArm",
	"RightForeArm",
	"LeftUpLeg",
	"RightUpLeg",
	"LeftLeg",
	"RightLeg",
	"LeftFoot",
	"RightFoot",
}
MonsterMotion.HipsBone = "Hips"

-- The moment the blow lands, as a part of the whole attack (0..1).
MonsterMotion.HitAt = { Slam = 0.62, Swipe = 0.6 }

local SPINE = { "Spine02", "Spine01", "Spine" }
local TAU = math.pi * 2

local function v(pitch: number, yaw: number, roll: number): Vector3
	return Vector3.new(pitch, yaw, roll)
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function easeIn(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- The rest stance: a little crouched, arms hanging forward, head low.
local function stance(): Pose
	return {
		hips = Vector3.new(0, -0.012, 0),
		r = {
			Hips = v(0, 0, 0),
			Spine02 = v(3, 0, 0),
			Spine01 = v(3, 0, 0),
			Spine = v(3, 0, 0),
			neck = v(-3, 0, 0),
			Head = v(-4, 0, 0),
			LeftArm = v(0, 0, -4),
			RightArm = v(0, 0, 4),
			LeftForeArm = v(-28, 0, 0),
			RightForeArm = v(-28, 0, 0),
			LeftUpLeg = v(-10, 0, 5),
			RightUpLeg = v(-10, 0, -5),
			LeftLeg = v(20, 0, 0),
			RightLeg = v(20, 0, 0),
			LeftFoot = v(-10, 0, -5),
			RightFoot = v(-10, 0, 5),
		},
	}
end

local function add(p: Pose, bone: string, delta: Vector3)
	p.r[bone] += delta
end

local function spine(p: Pose, delta: Vector3)
	for _, bone in SPINE do
		add(p, bone, delta / 3)
	end
end

-- Deep breathing, a slow weight shift from foot to foot and a slow look around. t = seconds.
function MonsterMotion.idle(t: number): Pose
	-- Round 3 (30.11): bigger, slower moves so the idle reads at phone size.
	-- Deep breath, upper-body sway, a slow look around and a shoulder "huff" every ~4 s.
	local p = stance()
	local b = math.sin(TAU * 0.28 * t)
	local l = math.sin(TAU * 0.09 * t)
	local w = math.sin(TAU * 0.16 * t)
	local huff = math.max(0, math.sin(TAU * 0.25 * t)) ^ 6
	-- Legs and hips stay exactly in the stance (verified planted), so the feet never lift, sink or
	-- slide. All idle life is in the upper body: breath, sway, look-around and the huff.
	spine(p, v(11 * b - 6 * huff, 14 * l, -6 * w))
	add(p, "LeftArm", v(7 * b - 4 * huff, 0, -7 * b + 10 * huff))
	add(p, "RightArm", v(7 * b - 4 * huff, 0, 7 * b - 10 * huff))
	add(p, "Head", v(-7 * b + 8 * huff, 24 * l, 3 * w))
	add(p, "LeftForeArm", v(-14 * b, 0, 0))
	add(p, "RightForeArm", v(-14 * b, 0, 0))
	return p
end

-- A heavy, swaying walk. phase = radians, one full cycle per 2 pi.
function MonsterMotion.walk(phase: number): Pose
	local p = stance()
	local s = math.sin(phase)
	local c = math.cos(phase)
	add(p, "LeftUpLeg", v(26 * s, 0, 0))
	add(p, "RightUpLeg", v(-26 * s, 0, 0))
	add(p, "LeftLeg", v(42 * math.max(0, -c), 0, 0))
	add(p, "RightLeg", v(42 * math.max(0, c), 0, 0))
	add(p, "LeftFoot", v(-8 * s, 0, 0))
	add(p, "RightFoot", v(8 * s, 0, 0))
	p.hips += Vector3.new(0.02 * s, -0.02 + 0.03 * math.cos(2 * phase), 0)
	add(p, "Hips", v(3, 6 * s, 4 * s))
	spine(p, v(9, -12 * s, -5 * s))
	add(p, "Head", v(-4 + 2 * math.cos(2 * phase), 5 * s, 0))
	add(p, "LeftArm", v(-15 * s, 0, 0))
	add(p, "RightArm", v(15 * s, 0, 0))
	add(p, "LeftForeArm", v(-8 * math.max(0, s), 0, 0))
	add(p, "RightForeArm", v(-8 * math.max(0, -s), 0, 0))
	return p
end

-- Overhead two-fist slam. u = 0..1 over the whole attack; the hit lands at HitAt.Slam.
local function slam(u: number): Pose
	local p = stance()
	local arm, sp, hy, leg, knee, fore
	if u < 0.5 then
		local k = ease(u / 0.5)
		arm, sp, hy = lerp(0, -165, k), lerp(0, -20, k), lerp(0, 0.02, k)
		leg, knee, fore = lerp(0, 4, k), 0, lerp(0, -20, k)
	elseif u < 0.62 then
		local k = easeIn((u - 0.5) / 0.12)
		arm, sp, hy = lerp(-165, -70, k), lerp(-20, 58, k), lerp(0.02, -0.15, k)
		leg, knee, fore = lerp(4, -40, k), lerp(0, 70, k), lerp(-20, 8, k)
	elseif u < 0.78 then
		arm, sp, hy, leg, knee, fore = -70, 58, -0.15, -40, 70, 8
	else
		local k = ease((u - 0.78) / 0.22)
		arm, sp, hy = lerp(-70, 0, k), lerp(58, 0, k), lerp(-0.15, 0, k)
		leg, knee, fore = lerp(-40, 0, k), lerp(70, 0, k), lerp(8, 0, k)
	end
	local up = math.min(1, math.abs(arm) / 120)
	add(p, "LeftArm", v(arm, 0, 10 * up))
	add(p, "RightArm", v(arm, 0, -10 * up))
	add(p, "LeftForeArm", v(fore, 0, 0))
	add(p, "RightForeArm", v(fore, 0, 0))
	spine(p, v(sp, 0, 0))
	add(p, "Hips", v(sp * 0.2, 0, 0))
	p.hips += Vector3.new(0, hy, 0)
	add(p, "Head", v(-sp * 0.8, 0, 0)) -- the face stays on its target
	add(p, "LeftUpLeg", v(leg, 0, 0))
	add(p, "RightUpLeg", v(leg, 0, 0))
	add(p, "LeftLeg", v(knee, 0, 0))
	add(p, "RightLeg", v(knee, 0, 0))
	local foot = -(sp * 0.2 + leg + knee) -- feet stay flat on the ground
	add(p, "LeftFoot", v(foot, 0, 0))
	add(p, "RightFoot", v(foot, 0, 0))
	return p
end

-- One-arm claw swipe with the right arm. The hit lands at HitAt.Swipe.
local function swipe(u: number): Pose
	local p = stance()
	local tw, back, side, sp, hy, fore, la, ay
	if u < 0.48 then
		local k = ease(u / 0.48)
		tw, back, side, sp = lerp(0, -42, k), lerp(0, 55, k), lerp(0, -62, k), lerp(0, -8, k)
		hy, fore, la, ay = lerp(0, 0.015, k), lerp(0, -30, k), lerp(0, 18, k), lerp(0, -25, k)
	elseif u < 0.6 then
		local k = easeIn((u - 0.48) / 0.12)
		tw, back, side, sp = lerp(-42, 34, k), lerp(55, -100, k), lerp(-62, -8, k), lerp(-8, 12, k)
		hy, fore, la, ay = lerp(0.015, -0.04, k), lerp(-30, -6, k), lerp(18, 34, k), lerp(-25, 60, k)
	elseif u < 0.76 then
		tw, back, side, sp, hy, fore, la, ay = 34, -100, -8, 12, -0.04, -6, 34, 60
	else
		local k = ease((u - 0.76) / 0.24)
		tw, back, side, sp = lerp(34, 0, k), lerp(-100, 0, k), lerp(-8, 0, k), lerp(12, 0, k)
		hy, fore, la, ay = lerp(-0.04, 0, k), lerp(-6, 0, k), lerp(34, 0, k), lerp(60, 0, k)
	end
	spine(p, v(sp, tw, 0))
	add(p, "Hips", v(sp * 0.25, tw * 0.25, 0))
	p.hips += Vector3.new(0, hy, 0)
	add(p, "Head", v(-sp * 0.9, -tw * 0.55, 0))
	add(p, "RightArm", v(back, ay, side)) -- ay sweeps the claw across the front
	add(p, "RightForeArm", v(fore, 0, 0))
	add(p, "LeftArm", v(la, 0, -6))
	add(p, "LeftForeArm", v(-15, 0, 0))
	local kn = math.max(0, -hy) * 420
	add(p, "LeftUpLeg", v(-kn * 0.6, 0, 0))
	add(p, "RightUpLeg", v(-kn * 0.6, 0, 0))
	add(p, "LeftLeg", v(kn, 0, 0))
	add(p, "RightLeg", v(kn, 0, 0))
	add(p, "LeftFoot", v(-kn * 0.4, 0, 0))
	add(p, "RightFoot", v(-kn * 0.4, 0, 0))
	return p
end

function MonsterMotion.attack(kind: "Slam" | "Swipe", u: number): Pose
	return if kind == "Slam" then slam(u) else swipe(u)
end

-- A roar (Magna 8: boss intro / rage, a pack leader's war cry): it rears back, chest up, head
-- thrown back, arms flung wide, shakes with the cry, then settles. u = 0..1.
function MonsterMotion.roar(u: number): Pose
	local p = stance()
	local k
	if u < 0.22 then
		k = ease(u / 0.22)
	elseif u < 0.8 then
		k = 1
	else
		k = 1 - ease((u - 0.8) / 0.2)
	end
	local shake = if u >= 0.22 and u < 0.8 then math.sin(u * 90) * 2.5 else 0
	spine(p, v(-24 * k, 0, shake))
	add(p, "Hips", v(-6 * k, 0, 0))
	p.hips += Vector3.new(0, -0.02 * k, 0)
	add(p, "neck", v(-10 * k, 0, 0))
	add(p, "Head", v(-26 * k + shake, 0, 0))
	add(p, "LeftArm", v(-35 * k, 0, 62 * k))
	add(p, "RightArm", v(-35 * k, 0, -62 * k))
	add(p, "LeftForeArm", v(10 * k, 0, 0))
	add(p, "RightForeArm", v(10 * k, 0, 0))
	add(p, "LeftUpLeg", v(-8 * k, 0, 6 * k))
	add(p, "RightUpLeg", v(-8 * k, 0, -6 * k))
	add(p, "LeftLeg", v(14 * k, 0, 0))
	add(p, "RightLeg", v(14 * k, 0, 0))
	return p
end

-- Knees buckle, arms flail forward, then it topples onto its back. u = 0..1.
function MonsterMotion.death(u: number): Pose
	local p = stance()
	local k = easeIn(u)
	local j = ease(math.min(1, u * 1.6))
	add(p, "Hips", v(-84 * k, 0, 0))
	p.hips += Vector3.new(0, -0.27 * k, -0.20 * k)
	spine(p, v(-14 * j + 10 * k, 0, 0))
	add(p, "Head", v(-22 * j, 0, 0))
	add(p, "LeftArm", v(-55 * j + 15 * k, 0, 8 * j))
	add(p, "RightArm", v(-40 * j + 10 * k, 0, -8 * j))
	add(p, "LeftForeArm", v(-25 * j, 0, 0))
	add(p, "RightForeArm", v(-35 * j, 0, 0))
	add(p, "LeftUpLeg", v(-40 * j + 48 * k, 0, 0))
	add(p, "RightUpLeg", v(-28 * j + 34 * k, 0, 0))
	add(p, "LeftLeg", v(60 * j - 25 * k, 0, 0))
	add(p, "RightLeg", v(45 * j - 20 * k, 0, 0))
	return p
end

-- Jerks back from a blow (Magna 7): ADDED on top of whatever plays (walk, attack), so legs keep
-- walking and a swing keeps swinging. Upper body only: leans back, head snaps back, arms fling up.
-- Degrees come from the caller (KillJuiceConfig.Flinch). Returns bone -> extra rotation (degrees).
function MonsterMotion.flinch(d: {
	HipsDegrees: number,
	SpineDegrees: number,
	HeadDegrees: number,
	ArmDegrees: number,
}): { [string]: Vector3 }
	local deltas: { [string]: Vector3 } = {
		Hips = v(d.HipsDegrees, 0, 0),
		Head = v(d.HeadDegrees, 0, 0),
		LeftArm = v(d.ArmDegrees, 0, 6),
		RightArm = v(d.ArmDegrees, 0, -6),
	}
	for _, bone in SPINE do
		deltas[bone] = v(d.SpineDegrees / #SPINE, 0, 0)
	end
	return deltas
end

-- a at k = 0, b at k = 1.
function MonsterMotion.blend(a: Pose, b: Pose, k: number): Pose
	if k <= 0 then
		return a
	elseif k >= 1 then
		return b
	end
	local r: { [string]: Vector3 } = {}
	for bone, value in a.r do
		r[bone] = value:Lerp(b.r[bone], k)
	end
	return { hips = a.hips:Lerp(b.hips, k), r = r }
end

return MonsterMotion

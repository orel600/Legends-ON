--!strict
-- Motion written in code for the free CC0 wild creatures (Quaternius rigs: Thornfang wolf, Bog Toad,
-- the two rot blobs). Pure math, no Instances: the client (WildCreatureAnimator) feeds it the rest
-- skeleton and a state, and writes the Bone.Transform values it returns. Lune previews use it too.
--
-- MODEL SPACE = the creature root's frame: front -Z, up +Y, the creature's right +X. Angles are
-- degrees as Vector3(pitch, yaw, roll), applied about the bone's own origin, in model axes:
--   pitch > 0: rotation about +X. A hanging leg swings FORWARD; an upright chain leans BACK; a
--              forward-pointing neck tips its nose UP.
--   yaw   > 0: turns to its LEFT.
--   roll  > 0: the top tips to its LEFT.
-- A child's angle is added on top of its parent's (parent first), like a hand-made animation.
-- Feet are separate root-level bones on these rigs (IK controls), so feet get TARGETS: a planted foot
-- moves back exactly as fast as the body moves forward (no sliding), and each leg is bent with a
-- two-bone solve so the leg always ends at its foot.
--
-- Bone.Transform from a model-space pose: with R the bone's rest rotation in the model, A its posed
-- rotation and Ap its parent's, Transform = (R^-1 Ap^-1 m) translation * R^-1 Ap^-1 A R, where m is
-- how far the bone's origin moved beyond where its parent carries it.

local WildMotionConfig = require(script.Parent.Config.WildMotionConfig)

export type RestBone = {
	name: string,
	parent: string?, -- nil = the rig's root part (never moved)
	rot: CFrame, -- rest rotation in model space (no position)
	pos: Vector3, -- rest origin in model space
	rotInverse: CFrame?, -- filled by build
	offset: Vector3?, -- filled by build: rest origin from the parent's
}

export type Leg = {
	upper: string,
	lower: string,
	foot: string, -- root-level bone at the ankle
	l1: number,
	l2: number,
	bend: Vector3, -- rest direction the knee sticks out (off the hip-to-ankle line)
	front: boolean,
	side: number, -- -1 left, 1 right
}

export type Rig = {
	kind: string, -- "Wolf" | "Toad" | "Blob" | "Bird"
	bones: { RestBone }, -- parents before children; the driven bones and their ancestors (all written)
	byName: { [string]: RestBone },
	drive: { string }, -- bones the motion moves (their ancestors are written too: see bones)
	legs: { Leg },
	unit: number, -- skeleton height (studs): every distance below is in units
	ground: number, -- model Y of the feet
	pivot: Vector3, -- body centre: turning lag, hits and falls rotate about it
}

export type Pose = {
	rot: { [string]: Vector3 },
	move: { [string]: Vector3 }, -- extra model-space shift (units) of a bone's origin
	feet: { [string]: Vector3 }, -- foot target offset from its rest (units), placed in model space
	about: { [string]: Vector3 }, -- turn this bone about the pivot + offset (units) instead of its origin
	whole: CFrame, -- the whole creature about the pivot (position part in units)
}

export type State = {
	t: number, -- seconds (with the creature's own seed)
	phase: number, -- locomotion cycle 0..1 (wraps)
	speed: number, -- units / second along the ground
	moving: number, -- 0 standing .. 1 moving (blended)
	turn: number, -- degrees / second the root turns (left > 0)
	lag: number, -- degrees the body still trails behind the root's turn (left > 0)
	attack: number?, -- 0..1 through the attack, nil = none
	flinch: number?, -- 0..1
	death: number?, -- 0..1
	roar: number?, -- 0..1 (pack leader's war cry / boss roar)
	side: number, -- -1 or 1: which side it falls on
	beat: number?, -- 0..1 wing-beat cycle (Bird), advanced by the animator at the current flap rate
	drop: number?, -- units the body falls by the end of the death (Bird): measured to the ground by the animator
}

local WildMotion = {}

local TAU = math.pi * 2
local V = Vector3.new
local ZERO = Vector3.zero

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- 0 -> 1 -> 0 over [a, b] with eased ramps of `edge` at both ends.
local function window(x: number, a: number, b: number, edge: number): number
	if x <= a or x >= b then
		return 0
	end
	return math.min(1, ease((x - a) / edge), ease((b - x) / edge))
end

-- Smooth wandering value in about -1..1 (sum of three sines).
local function wander(t: number, seed: number): number
	return (math.sin(t * 0.71 + seed) + math.sin(t * 0.37 + seed * 2.3) * 0.6 + math.sin(t * 1.13 + seed * 0.7) * 0.3)
		/ 1.9
end

local function euler(d: Vector3): CFrame
	return CFrame.fromEulerAnglesYXZ(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
end

-- The shortest rotation that turns direction a into direction b.
local function fromTo(a: Vector3, b: Vector3): CFrame
	local ua, ub = a.Unit, b.Unit
	local axis = ua:Cross(ub)
	local s = axis.Magnitude
	local c = ua:Dot(ub)
	if s < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, c))
end

local function add(map: { [string]: Vector3 }, name: string, value: Vector3)
	map[name] = (map[name] or ZERO) + value
end

-- ── building a rig from its rest skeleton ─────────────────────────────

local LEGS: { [string]: { { upper: string, lower: string, foot: string, front: boolean, side: number } } } = {
	Wolf = {
		{ upper = "FrontUpperLeg.L", lower = "FrontLowerLeg.L", foot = "IKFrontLeg.L", front = true, side = -1 },
		{ upper = "FrontUpperLeg.R", lower = "FrontLowerLeg.R", foot = "IKFrontLeg.R", front = true, side = 1 },
		{ upper = "BackUpperLeg.L", lower = "BackLowerLeg.L", foot = "IKBackLeg.L", front = false, side = -1 },
		{ upper = "BackUpperLeg.R", lower = "BackLowerLeg.R", foot = "IKBackLeg.R", front = false, side = 1 },
	},
	Toad = {
		{ upper = "FrontUpLeg.L", lower = "FrontLowLeg.L", foot = "FrontFoot.L", front = true, side = -1 },
		{ upper = "FrontUpLeg.R", lower = "FrontLowLeg.R", foot = "FrontFoot.R", front = true, side = 1 },
		{ upper = "BackUpLeg.L", lower = "BackLowLeg.L", foot = "BackFoot.L", front = false, side = -1 },
		{ upper = "BackUpLeg.R", lower = "BackLowLeg.R", foot = "BackFoot.R", front = false, side = 1 },
	},
	Blob = {},
	Bird = {}, -- it flies: no feet on the ground
}

local DRIVE: { [string]: { string } } = {
	Wolf = {
		"Body",
		"Back",
		"Torso",
		"Torso2",
		"Torso3",
		"Neck1",
		"Neck2",
		"Head",
		"Ear1.L",
		"Ear1.R",
		"Tail1",
		"Tail2",
		"Tail3",
		"Tail4",
		"Tail5",
		"FrontUpperLeg.L",
		"FrontLowerLeg.L",
		"FrontUpperLeg.R",
		"FrontLowerLeg.R",
		"BackUpperLeg.L",
		"BackLowerLeg.L",
		"BackUpperLeg.R",
		"BackLowerLeg.R",
		"IKFrontLeg.L",
		"IKFrontLeg.R",
		"IKBackLeg.L",
		"IKBackLeg.R",
	},
	Toad = {
		"Body",
		"Shoulders",
		"Neck",
		"Head",
		"Hips",
		"FrontUpLeg.L",
		"FrontLowLeg.L",
		"FrontUpLeg.R",
		"FrontLowLeg.R",
		"BackUpLeg.L",
		"BackLowLeg.L",
		"BackUpLeg.R",
		"BackLowLeg.R",
		"FrontFoot.L",
		"FrontFoot.R",
		"BackFoot.L",
		"BackFoot.R",
	},
	Blob = { "Body", "Head", "Head2", "Head3" },
	-- the Swooper (hyper3d-lowpoly bird rig, 4.12): wings are the arm chains
	Bird = {
		"Hips",
		"Spine2",
		"Neck",
		"Head",
		"LeftArm",
		"LeftForeArm",
		"RightArm",
		"RightForeArm",
		"Tail1",
		"Tail2",
		"LeftUpLeg",
		"RightUpLeg",
	},
}

-- Which rig a skeleton is, from its bone names (nil = not one of ours).
function WildMotion.kindOf(names: { [string]: boolean }): string?
	if names["Tail1"] and names["IKFrontLeg.L"] and names["FrontUpperLeg.L"] then
		return "Wolf"
	elseif names["BackUpLeg.L"] and names["FrontFoot.L"] and names["root"] then
		return "Toad"
	elseif names["Head2"] and names["Head3"] and names["Body"] then
		return "Blob"
	elseif names["LeftForeArm"] and names["LeftFrontToeBase"] and names["Tail1"] then
		return "Bird"
	end
	return nil
end

-- `all`: every bone of the skeleton (any order). Returns nil when a bone the motion needs is missing.
function WildMotion.build(kind: string, all: { RestBone }): Rig?
	local byName: { [string]: RestBone } = {}
	for _, bone in all do
		byName[bone.name] = bone
	end
	local drive = DRIVE[kind]
	if not drive then
		return nil
	end
	-- Needed = the driven bones, the leg chains and everything above them.
	local needed: { [string]: boolean } = {}
	local function need(name: string): boolean
		local bone = byName[name]
		if not bone then
			return false
		end
		while bone do
			needed[bone.name] = true
			bone = if bone.parent then byName[bone.parent] else nil
		end
		return true
	end
	for _, name in drive do
		if not need(name) then
			return nil
		end
	end
	-- Parents before children: sort by depth.
	local function depth(bone: RestBone): number
		local n = 0
		local parent = bone.parent
		while parent and byName[parent] do
			n += 1
			parent = byName[parent].parent
		end
		return n
	end
	local bones: { RestBone } = {}
	for name in needed do
		local bone = table.clone(byName[name])
		local parentBone = if bone.parent then byName[bone.parent] else nil
		bone.rotInverse = bone.rot:Inverse()
		bone.offset = if parentBone then bone.pos - parentBone.pos else bone.pos
		byName[name] = bone
		table.insert(bones, bone)
	end
	table.sort(bones, function(a: RestBone, b: RestBone): boolean
		local da, db = depth(a), depth(b)
		if da ~= db then
			return da < db
		end
		return a.name < b.name
	end)
	local low, high = math.huge, -math.huge
	for _, bone in all do
		low = math.min(low, bone.pos.Y)
		high = math.max(high, bone.pos.Y)
	end
	local unit = math.max(high - low, 0.05)
	local legs: { Leg } = {}
	local ground = low
	for _, spec in LEGS[kind] do
		local upper, lower, foot = byName[spec.upper], byName[spec.lower], byName[spec.foot]
		if not upper or not lower or not foot then
			return nil
		end
		table.insert(legs, {
			upper = spec.upper,
			lower = spec.lower,
			foot = spec.foot,
			l1 = (lower.pos - upper.pos).Magnitude,
			l2 = (foot.pos - lower.pos).Magnitude,
			bend = (function(): Vector3
				local line = (foot.pos - upper.pos).Unit
				local out = lower.pos - upper.pos
				out -= line * out:Dot(line)
				-- a knee folded flat (the toad) is told to stay up off the ground
				local up = ((WildMotionConfig :: any)[kind] or {}).KneeUp or 0
				return out + V(0, out.Magnitude * up, 0)
			end)(),
			front = spec.front,
			side = spec.side,
		})
	end
	if #legs > 0 then
		ground = 0
		for _, leg in legs do
			ground += byName[leg.foot].pos.Y
		end
		ground /= #legs
	end
	-- The pivot: middle of the body (driven bones' box), a little above the ground.
	local minV, maxV = V(math.huge, math.huge, math.huge), V(-math.huge, -math.huge, -math.huge)
	for _, name in drive do
		local p = byName[name].pos
		minV = minV:Min(p)
		maxV = maxV:Max(p)
	end
	local centre = (minV + maxV) / 2
	return {
		kind = kind,
		bones = bones,
		byName = byName,
		drive = table.clone(drive),
		legs = legs,
		unit = unit,
		ground = ground,
		pivot = V(centre.X, lerp(ground, centre.Y, 0.8), centre.Z),
	}
end

-- ── pose -> Bone.Transform ────────────────────────────────────────────

-- Two-bone solve: the hip stays, the ankle goes to `target`, the knee bends on the side it already
-- bends to. Returns the knee and the ankle actually reached (a target out of reach is pulled in).
local function solveLeg(hip: Vector3, pole: Vector3, target: Vector3, l1: number, l2: number): (Vector3, Vector3)
	local toTarget = target - hip
	local distance = toTarget.Magnitude
	local reach = math.clamp(distance, math.abs(l1 - l2) + 1e-3, l1 + l2 - 1e-3)
	local dir = if distance > 1e-5 then toTarget / distance else V(0, -1, 0)
	local bend = pole
	bend -= dir * bend:Dot(dir)
	if bend.Magnitude < 1e-5 then
		bend = V(0, 0, 1) - dir * dir.Z
	end
	local cosA = math.clamp((l1 * l1 + reach * reach - l2 * l2) / (2 * l1 * reach), -1, 1)
	local along = l1 * cosA
	local across = l1 * math.sqrt(1 - cosA * cosA)
	return hip + dir * along + bend.Unit * across, hip + dir * reach
end

-- Returns Bone.Transform for every driven bone.
function WildMotion.solve(rig: Rig, pose: Pose): ({ [string]: CFrame }, { [string]: Vector3 })
	local unit = rig.unit
	local rotOf: { [string]: CFrame } = {}
	local posOf: { [string]: Vector3 } = {}
	local whole = pose.whole.Rotation
	local shift = pose.whole.Position * unit
	local pivot = rig.pivot
	for _, bone in rig.bones do
		local name = bone.name
		local delta = pose.rot[name]
		local turn = if delta then euler(delta) else CFrame.identity
		local extra = pose.move[name]
		local foot = pose.feet[name]
		local parent = bone.parent
		local parentBone = if parent then rig.byName[parent] else nil
		local parentRot = if parent and rotOf[parent] then rotOf[parent] else whole
		rotOf[name] = parentRot * turn
		if foot then
			-- a foot goes where it is told, whatever its parent does (whole-body turns included)
			posOf[name] = pivot + whole * (bone.pos + foot * unit - pivot) + shift
		elseif parentBone and parent and posOf[parent] then
			posOf[name] = posOf[parent] + parentRot * (bone.offset :: Vector3)
		else
			posOf[name] = pivot + whole * (bone.pos - pivot) + shift
		end
		local around = pose.about[name]
		if around and delta then
			local centre = pivot + whole * (around * unit) + shift
			-- the turn is in the parent's posed axes (its rotation is parentRot * turn)
			posOf[name] = centre + (parentRot * turn * parentRot:Inverse()) * (posOf[name] - centre)
		end
		if extra then
			posOf[name] += extra * unit
		end
	end
	-- Legs end at their feet.
	for _, leg in rig.legs do
		local hip, kneeNow, ankle = posOf[leg.upper], posOf[leg.lower], posOf[leg.foot]
		if hip and kneeNow and ankle then
			-- the knee bends the way it bends at rest, turned with the body (steady, never flips)
			local upperBone = rig.byName[leg.upper]
			local parentRot = if upperBone.parent and rotOf[upperBone.parent] then rotOf[upperBone.parent] else whole
			local knee, reached = solveLeg(hip, parentRot * leg.bend, ankle, leg.l1, leg.l2)
			local fixUpper = fromTo(kneeNow - hip, knee - hip)
			rotOf[leg.upper] = fixUpper * rotOf[leg.upper]
			posOf[leg.lower] = knee
			local lowerRot = fixUpper * rotOf[leg.lower]
			local lowerAxis = lowerRot * (rig.byName[leg.foot].pos - rig.byName[leg.lower].pos)
			rotOf[leg.lower] = fromTo(lowerAxis, reached - knee) * lowerRot
			posOf[leg.foot] = reached
		end
	end
	local out: { [string]: CFrame } = {}
	local inverseOf: { [string]: CFrame } = {}
	for _, bone in rig.bones do
		local name = bone.name
		local parent = bone.parent
		local parentRot = if parent and rotOf[parent] then rotOf[parent] else CFrame.identity
		local natural = if parent and posOf[parent]
			then posOf[parent] + parentRot * (bone.offset :: Vector3)
			else bone.pos
		local parentInverse = if parent then inverseOf[parent] else nil
		if not parentInverse then
			parentInverse = parentRot:Inverse()
			if parent then
				inverseOf[parent] = parentInverse
			end
		end
		local toLocal = (bone.rotInverse :: CFrame) * parentInverse
		local turn = toLocal * rotOf[name] * bone.rot
		out[name] = CFrame.new(toLocal * (posOf[name] - natural)) * turn
	end
	return out, posOf
end

-- ── the motions ───────────────────────────────────────────────────────

local function newPose(): Pose
	return { rot = {}, move = {}, feet = {}, about = {}, whole = CFrame.identity }
end

-- A foot's offset along the ground for a gait: planted feet slide back as fast as the body goes on,
-- lifted feet swing forward. `p` 0..1 in this foot's cycle; `duty` = part of the cycle on the ground.
-- Returns (forward offset in units, lift in units). +forward = towards the head (-Z).
local function step(p: number, duty: number, stride: number, lift: number): (number, number)
	p = p % 1
	local half = duty * stride / 2
	if p < duty then
		return lerp(half, -half, p / duty), 0
	end
	local s = (p - duty) / (1 - duty)
	local swing = ease(s)
	return lerp(-half, half, swing), lift * math.sin(math.pi * s)
end

local WOLF_TAIL = { "Tail1", "Tail2", "Tail3", "Tail4", "Tail5" }

local function wolf(rig: Rig, s: State): Pose
	local c = WildMotionConfig.Wolf
	local pose = newPose()
	local rot, move, feet = pose.rot, pose.move, pose.feet
	pose.about["Body"] = ZERO -- the body rocks about its middle, not about its root bone at the belly
	local t = s.t
	local w = s.moving
	local run = math.clamp((s.speed - c.TrotSpeed) / (c.GallopSpeed - c.TrotSpeed), 0, 1) -- 0 trot, 1 gallop
	local stride = WildMotion.stride(c, s.speed)
	local duty = lerp(c.TrotDuty, c.GallopDuty, run)
	local p = s.phase

	-- Idle: breathing, a looking head, a lazy tail, an ear that flicks now and then.
	local breathe = math.sin(t * TAU * c.BreathHz)
	add(rot, "Torso2", V(breathe * 1.2, 0, 0))
	add(move, "Body", V(0, breathe * 0.006, 0))
	local idle = 1 - w
	add(rot, "Neck1", V(wander(t * 0.5, 1) * 6 * idle - 4 * idle, wander(t * 0.4, 7) * 22 * idle, 0))
	add(rot, "Head", V(0, wander(t * 0.6, 3) * 10 * idle, wander(t * 0.5, 5) * 6 * idle))
	local flick = window((t * 0.31) % 1, 0, 0.05, 0.02)
	add(rot, "Ear1.L", V(0, 0, flick * 14))
	add(rot, "Ear1.R", V(0, 0, -window((t * 0.27 + 0.5) % 1, 0, 0.05, 0.02) * 14))

	-- Tail: wags slowly standing, swings with the stride walking, streams out running.
	for index, name in WOLF_TAIL do
		local lagged = (p - index * 0.07) * TAU
		local sway = math.sin(lagged) * lerp(8, 4, run) * w
		local wave = math.cos(lagged * 2) * 5 * run * w
		local lift = if index == 1 then lerp(0, 12, run) * w else 0
		add(rot, name, V(lift + wave, sway + math.sin(t * TAU * 0.45 - index * 0.5) * 7 * idle, 0))
	end

	-- Gait: trot (diagonal pairs) blends into a gallop (hind pair, then fore pair).
	local offsets = {
		["IKFrontLeg.L"] = lerp(0, 0.55, run),
		["IKFrontLeg.R"] = lerp(0.5, 0.65, run),
		["IKBackLeg.L"] = lerp(0.5, 0.0, run),
		["IKBackLeg.R"] = lerp(0, 0.1, run),
	}
	for _, leg in rig.legs do
		local ahead, up = step(p + offsets[leg.foot], duty, stride, lerp(c.TrotLift, c.GallopLift, run))
		feet[leg.foot] = V(0, up, -ahead) * w
		-- the paw curls as it lifts
		add(rot, leg.foot, V(up / math.max(c.GallopLift, 0.01) * 35 * (if leg.front then -1 else 1), 0, 0))
	end

	-- Body: a small double bob at the trot; at the gallop it rocks and the spine bunches and stretches.
	local bob = -math.cos(p * TAU * 2) * c.TrotBob * (1 - run) + math.sin(p * TAU - 0.6) * c.GallopBob * run
	add(move, "Body", V(0, bob * w, 0))
	local rock = math.sin(p * TAU + 0.9) * c.GallopRock * run * w
	add(rot, "Body", V(rock, 0, 0))
	add(rot, "Back", V(-rock * 0.6, 0, 0))
	add(rot, "Torso2", V(-math.sin(p * TAU + 0.4) * c.GallopFlex * run * w, 0, 0))
	-- Head steadies against the body, a little nod with the steps, and reaches forward when running.
	add(rot, "Neck1", V(-rock * 0.8 - 6 * run * w + math.cos(p * TAU * 2) * 2.5 * (1 - run) * w, 0, 0))
	add(rot, "Ear1.L", V(-18 * run * w, 0, 0))
	add(rot, "Ear1.R", V(-18 * run * w, 0, 0))

	-- Turning: the body trails the root's turn and leans into it.
	local lean = math.clamp(-s.turn * c.TurnLean, -c.TurnLeanMax, c.TurnLeanMax) * math.max(w, 0.3)
	pose.whole = CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(lean))
	add(rot, "Neck1", V(0, math.clamp(s.lag * -0.6, -25, 25), 0)) -- the head leads the turn

	-- Attack: gather back and low (feet stay, so the legs bend), then the lunge and bite.
	local a = s.attack
	if a then
		local hit = WildMotionConfig.HitAt.Wolf
		local gather = if a < hit then ease(a / hit) else 1 - ease((a - hit) / 0.12)
		local lunge = window(a, hit - 0.08, 1, 0.12) * (if a < hit then (a - (hit - 0.08)) / 0.08 else 1)
		lunge = math.clamp(lunge, 0, 1) * (1 - ease((a - hit - 0.12) / (1 - hit - 0.12)))
		add(move, "Body", V(0, -0.07 * gather + 0.04 * lunge, 0.12 * gather - 0.22 * lunge))
		add(rot, "Body", V(-6 * gather + 8 * lunge, 0, 0))
		add(rot, "Neck1", V(-18 * gather + 10 * lunge, 0, 0))
		add(rot, "Head", V(-8 * gather + 6 * lunge, 0, 0))
		add(rot, "Ear1.L", V(-25 * gather, 0, 0))
		add(rot, "Ear1.R", V(-25 * gather, 0, 0))
		for _, leg in rig.legs do
			if leg.front then
				feet[leg.foot] = (feet[leg.foot] or ZERO) + V(0, 0.12 * lunge, -0.2 * lunge)
			end
		end
	end

	-- War cry: sits back and howls.
	local r = s.roar
	if r then
		local k = window(r, 0, 1, 0.18)
		add(move, "Body", V(0, -0.06 * k, 0.06 * k))
		add(rot, "Body", V(10 * k, 0, 0))
		add(rot, "Neck1", V(38 * k, 0, 0))
		add(rot, "Head", V(14 * k, 0, 0))
		add(rot, "Tail1", V(-10 * k, 0, 0))
	end

	-- Hit: jerks back and up for a moment.
	local f = s.flinch
	if f then
		local k = if f < 0.2 then f / 0.2 else 1 - ease((f - 0.2) / 0.8)
		add(move, "Body", V(0, 0.02 * k, 0.08 * k))
		add(rot, "Body", V(7 * k, 0, 0))
		add(rot, "Neck1", V(12 * k, 0, 0))
		add(rot, "Ear1.L", V(-20 * k, 0, 0))
		add(rot, "Ear1.R", V(-20 * k, 0, 0))
	end

	-- Death: the legs give, then it rolls onto its side; the head drops.
	local d = s.death
	if d then
		local buckle = ease(d / 0.35)
		local fall = ease((d - 0.2) / 0.8)
		for name, value in pose.feet do
			feet[name] = value * (1 - buckle)
		end
		add(move, "Body", V(0, -0.12 * buckle, 0))
		pose.whole = CFrame.new(V(s.side * 0.18 * fall, -0.12 * fall, 0))
			* CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(-s.side * 82 * fall))
		add(rot, "Neck1", V(-25 * fall, 0, 0))
		add(rot, "Head", V(-10 * fall, 0, 0))
		for _, leg in rig.legs do
			add(rot, leg.upper, V((if leg.front then 20 else -20) * fall, 0, 0))
		end
		add(rot, "Tail1", V(-15 * fall, 0, 0))
	end
	return pose
end

local function toad(rig: Rig, s: State): Pose
	local c = WildMotionConfig.Toad
	local pose = newPose()
	local rot, move, feet = pose.rot, pose.move, pose.feet
	pose.about["Body"] = V(0, -0.3, 0.15) -- the Body bone sits on top of the toad: tip it about its haunches
	local t = s.t
	local w = s.moving
	local p = s.phase % 1
	local hop = WildMotion.stride(c, s.speed)

	-- Idle: the throat-breath (body swells and sinks), a slow look around.
	local idle = 1 - w
	local breathe = math.sin(t * TAU * c.BreathHz)
	add(move, "Body", V(0, breathe * 0.008, 0))
	add(rot, "Shoulders", V(breathe * 2, 0, 0))
	add(rot, "Neck", V(wander(t * 0.4, 2) * 5 * idle, wander(t * 0.35, 9) * 14 * idle, 0))

	-- Hop: on the ground the feet stay planted while the body crouches and pushes; in the air the back
	-- legs trail, the front legs reach for the landing.
	local ground = c.GroundPart
	local air = if p >= ground then (p - ground) / (1 - ground) else 0
	local arc = math.sin(math.pi * air)
	local crouch = if p < ground then math.sin(math.pi * p / ground) else 0
	for _, leg in rig.legs do
		local ahead, _ = step(p, ground, hop, 0)
		if not leg.front then
			ahead *= c.BackFootTravel
		end
		local trail = if leg.front then -0.12 * ease(air * 2) + 0.12 * ease((air - 0.5) * 2) else 0.18 * arc
		-- (the whole toad rises below; feet tuck up a little on top of that)
		feet[leg.foot] = V(0, arc * c.HopHeight * (if leg.front then 0.1 else -0.15), -ahead + trail) * w
	end
	add(move, "Body", V(0, -crouch * 0.06 * w, 0))
	add(rot, "Body", V((math.sin(TAU * air) * c.HopPitch + crouch * 4) * w, 0, 0))
	add(rot, "Neck", V(-math.sin(TAU * air) * c.HopPitch * 0.5 * w, 0, 0))

	-- Turning: trails the turn, a small lean.
	pose.whole = CFrame.new(V(0, arc * c.HopHeight * w, 0))
		* CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(math.clamp(-s.turn * 0.02, -8, 8)))

	-- Spit: rears up with a swelling throat, then snaps the head down at the blow.
	local a = s.attack
	if a then
		local hit = WildMotionConfig.HitAt.Toad
		local rear = if a < hit then ease(a / hit) else 1 - ease((a - hit) / 0.1)
		local snap = if a < hit then 0 else math.sin(math.pi * math.clamp((a - hit) / (1 - hit), 0, 1))
		add(move, "Body", V(0, 0.07 * rear, 0.04 * rear - 0.06 * snap))
		add(rot, "Body", V(16 * rear - 8 * snap, 0, 0))
		add(rot, "Neck", V(10 * rear - 18 * snap, 0, 0))
		add(rot, "Head", V(6 * rear - 10 * snap, 0, 0))
		add(rot, "Shoulders", V(4 * rear, 0, 0))
	end

	local r = s.roar
	if r then
		local k = window(r, 0, 1, 0.15)
		local pulse = 0.5 + 0.5 * math.sin(r * TAU * 3)
		add(move, "Body", V(0, 0.06 * k * pulse, 0))
		add(rot, "Body", V(12 * k, 0, 0))
		add(rot, "Neck", V(14 * k, 0, 0))
	end

	local f = s.flinch
	if f then
		local k = if f < 0.2 then f / 0.2 else 1 - ease((f - 0.2) / 0.8)
		add(move, "Body", V(0, 0.03 * k, 0.07 * k))
		add(rot, "Body", V(8 * k, 0, 0))
	end

	-- Death: a last little hop and it flips onto its back, legs up.
	local d = s.death
	if d then
		local jump = math.sin(math.pi * math.clamp(d / 0.6, 0, 1))
		local flip = ease(d / 0.7)
		for name in pose.feet do
			feet[name] = (feet[name] :: Vector3) * (1 - flip)
		end
		pose.whole = CFrame.new(V(0, 0.22 * jump + 0.08 * flip, 0))
			* CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(s.side * 175 * flip))
		local twitch = if d > 0.7 then math.sin(d * 60) * (1 - d) * 3 else 0
		for _, leg in rig.legs do
			add(rot, leg.upper, V((if leg.front then 25 else -25) * flip + twitch * 5, 0, 0))
		end
		add(rot, "Neck", V(-15 * flip, 0, 0))
	end
	return pose
end

local function blob(_rig: Rig, s: State): Pose
	local c = WildMotionConfig.Blob
	local pose = newPose()
	local rot, move = pose.rot, pose.move
	local t = s.t
	local w = s.moving
	local p = s.phase % 1

	-- Idle: breathes (squash and stretch) and wobbles like jelly.
	local idle = 1 - w
	local breathe = math.sin(t * TAU * c.BreathHz)
	add(move, "Head", V(0, breathe * 0.025 * idle, 0))
	add(move, "Head2", V(0, breathe * 0.02 * idle, 0))
	add(rot, "Head", V(math.sin(t * 2.1) * 3 * idle, 0, math.sin(t * 1.7 + 1) * 3 * idle))

	-- Hop: squash on the ground, stretch as it leaves, round in the air, squash on landing.
	local ground = c.GroundPart
	local air = if p >= ground then (p - ground) / (1 - ground) else 0
	local arc = math.sin(math.pi * air)
	local squash = if p < ground then math.sin(math.pi * p / ground) else 0
	local stretch = if p >= ground then math.max(0, 1 - air * 2.5) else 0
	local hopHeight = c.HopHeight * math.clamp(s.speed / c.FullHopSpeed, 0.4, 1)
	local squeeze = (-squash * c.Squash + stretch * c.Stretch) * w
	add(move, "Head", V(0, squeeze * 0.5, 0))
	add(move, "Head2", V(0, squeeze * 0.35, 0))
	add(move, "Head3", V(0, squeeze * 0.15, 0))
	-- leans into the hop on the way up, back on the way down; the top lags behind
	local tilt = -math.sin(TAU * air) * 10 * w
	add(rot, "Head", V(-tilt * 0.4, 0, 0))
	add(rot, "Head2", V(-tilt * 0.6 - squash * 6 * w, 0, 0))
	pose.whole = CFrame.new(V(0, arc * hopHeight * w, 0))
		* CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(math.clamp(-s.turn * 0.02, -8, 8)))

	-- Attack: sinks low and leans back, then lunges up and forward.
	local a = s.attack
	if a then
		local hit = WildMotionConfig.HitAt.Blob
		local sink = if a < hit then ease(a / hit) else 1 - ease((a - hit) / 0.12)
		local lunge = if a < hit - 0.05
			then 0
			else math.sin(math.pi * math.clamp((a - hit + 0.05) / (1 - hit + 0.05), 0, 1))
		add(move, "Head", V(0, -0.1 * sink + 0.06 * lunge, 0))
		add(move, "Head2", V(0, -0.06 * sink + 0.04 * lunge, 0))
		add(rot, "Head", V(10 * sink - 16 * lunge, 0, 0))
		add(rot, "Head2", V(8 * sink - 10 * lunge, 0, 0))
		pose.whole = pose.whole * CFrame.new(V(0, 0.1 * lunge, -0.15 * lunge))
	end

	local r = s.roar
	if r then
		local k = window(r, 0, 1, 0.15)
		add(move, "Head", V(0, 0.08 * k, 0))
		add(move, "Head2", V(0, 0.06 * k, 0))
		add(rot, "Head2", V(math.sin(r * TAU * 4) * 6 * k, 0, 0))
	end

	local f = s.flinch
	if f then
		local k = if f < 0.2 then f / 0.2 else 1 - ease((f - 0.2) / 0.8)
		local jiggle = math.sin(f * TAU * 2.5) * (1 - f)
		add(move, "Head", V(0, -0.07 * k, 0.04 * k))
		add(rot, "Head", V(12 * k, 0, 0))
		add(rot, "Head2", V(jiggle * 10, 0, 0))
	end

	-- Death: splats flat and sinks a little.
	local d = s.death
	if d then
		local splat = ease(d / 0.45)
		local wobble = math.sin(d * TAU * 3) * (1 - d) * 0.03
		add(move, "Head", V(0, -0.22 * splat + wobble, 0))
		add(move, "Head2", V(0, -0.14 * splat, 0))
		add(move, "Head3", V(0, -0.08 * splat, 0))
		pose.whole = CFrame.new(V(0, -0.06 * ease(d), 0))
			* CFrame.fromEulerAnglesYXZ(0, math.rad(s.lag), math.rad(s.side * 8 * splat))
	end
	return pose
end

-- The rest body's nose-up angle (degrees), from the Hips -> Neck line: the bird rig rests tilted.
local function restPitch(rig: Rig): number
	local hips, neck = rig.byName["Hips"], rig.byName["Neck"]
	local d = neck.pos - hips.pos
	return math.deg(math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z)))
end

-- A wing chain's "up" turn: about the model's forward axis, towards +Y on its own side.
local function wingUp(rig: Rig, name: string, degrees: number): Vector3
	local side = if rig.byName[name].pos.X >= 0 then 1 else -1
	return V(0, 0, degrees * side)
end

local BIRD_WINGS = { { "LeftArm", "LeftForeArm" }, { "RightArm", "RightForeArm" } }

local function bird(rig: Rig, s: State): Pose
	local c = WildMotionConfig.Bird
	local pose = newPose()
	local rot = pose.rot
	local t = s.t
	local w = s.moving

	-- Always flying: the wings beat (faster on the move), the body rises a little on each downstroke.
	-- The beat is a running cycle (s.beat), not sin(t * hz): with a changing hz and a large t the
	-- wings jumped many cycles a frame (Asta 4.12: 1133 of 1500 frames had a bone turn over 25 deg).
	local flap = (s.beat or 0) * TAU
	local beat = math.sin(flap)
	local amp = lerp(c.FlapDegrees, c.FlapDegreesMoving, w)
	local fold = 0 -- 0 open .. 1 swept back (the dive)
	local a = s.attack
	local pitchExtra = 0
	if a then
		-- the dive: wings sweep back, nose drops, then it pulls up after the hit and beats hard
		local hit = WildMotionConfig.HitAt.Bird
		local dive = if a < hit then ease(a / hit) else 1 - ease((a - hit) / (1 - hit))
		fold = dive
		pitchExtra = -c.DivePitch * dive
		amp *= 1 - 0.85 * dive
	end
	for _, wing in BIRD_WINGS do
		local arm, fore = wing[1], wing[2]
		add(rot, arm, wingUp(rig, arm, beat * amp + c.FoldUp * fold))
		-- the dive swings the wing back about the up axis (model front = -Z: the tip goes to +Z)
		local side = if rig.byName[arm].pos.X >= 0 then 1 else -1
		add(rot, arm, V(0, -side * c.DiveSweep * fold, 0))
		-- the outer wing trails the beat a little, so it bends like a real wing
		local lagged = math.sin(flap - 0.9)
		add(rot, fore, wingUp(rig, fore, lagged * amp * 0.55 - c.FoldDown * fold))
	end
	-- head looks around; tail steers
	add(rot, "Head", V(wander(t * 0.5, 2) * 8, wander(t * 0.4, 6) * 20 * (1 - w * 0.6), 0))
	add(rot, "Tail1", V(beat * 4, math.clamp(-s.turn * 0.05, -15, 15), 0))
	add(rot, "Tail2", V(beat * 3, 0, 0))
	add(rot, "LeftUpLeg", V(c.LegsBack * w, 0, 0))
	add(rot, "RightUpLeg", V(c.LegsBack * w, 0, 0))

	local level = c.BodyPitch - restPitch(rig)
	local bank = math.clamp(s.turn * c.BankPerTurn, -c.BankMax, c.BankMax) -- leans into the turn (Asta 4.12)
	local bob = -beat * c.Bob
	pose.whole = CFrame.new(V(0, bob, 0))
		* CFrame.fromEulerAnglesYXZ(math.rad(level + pitchExtra), math.rad(s.lag), math.rad(bank))

	local f = s.flinch
	if f then
		local k = if f < 0.2 then f / 0.2 else 1 - ease((f - 0.2) / 0.8)
		add(rot, "Spine2", V(10 * k, 0, 0))
		for _, wing in BIRD_WINGS do
			add(rot, wing[1], wingUp(rig, wing[1], 25 * k))
		end
	end

	-- Death: wings go limp and up, it rolls over and drops nose first.
	local d = s.death
	if d then
		local k = ease(d)
		for _, wing in BIRD_WINGS do
			rot[wing[1]] = wingUp(rig, wing[1], 50 * k)
			rot[wing[2]] = wingUp(rig, wing[2], -30 * k)
		end
		-- it falls to the ground (gravity-like: slow start), not only tips over in the air
		local drop = d * d
		pose.whole = CFrame.new(V(0, -(s.drop or c.DeathDrop) * drop, 0))
			* CFrame.fromEulerAnglesYXZ(math.rad(level - 50 * k), math.rad(s.lag), math.rad(s.side * 70 * k))
	end
	return pose
end

local MOTIONS: { [string]: (Rig, State) -> Pose } = { Wolf = wolf, Toad = toad, Blob = blob, Bird = bird }

-- Locomotion cycle length (units of ground per full cycle) at this speed (units / second).
function WildMotion.stride(c: { [string]: any }, speed: number): number
	return math.clamp(c.StrideBase + c.StridePerSpeed * speed, c.StrideMin, c.StrideMax)
end

function WildMotion.config(kind: string): { [string]: any }
	return (WildMotionConfig :: any)[kind]
end

function WildMotion.pose(rig: Rig, state: State): Pose
	return MOTIONS[rig.kind](rig, state)
end

-- The whole motion length of an attack whose blow must land `windup` seconds after it starts.
function WildMotion.attackSeconds(kind: string, windup: number): number
	return math.max(WildMotionConfig.AttackMinSeconds, windup / (WildMotionConfig.HitAt :: any)[kind])
end

return WildMotion

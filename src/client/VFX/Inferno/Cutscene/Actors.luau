--!strict
-- Cutscene Designer, client: the cast of a scene. Finds each actor's body parts for the camera to follow, and plays
-- each actor's clips locked to the scene's clock: a track is started with speed 0 and its TimePosition is set every
-- frame, so the acting and the camera can never drift apart, and a skipped or late-joined scene lands on the right
-- pose. Works on Humanoids and on AnimationController rigs (creatures), with Motor6D or AnimationConstraint joints.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Timeline = require(script.Parent.Timeline)

local Actors = {}
Actors.__index = Actors

-- Acting without any uploaded animation: key poses written in the scene file, as joint turns in degrees.
--   poses = { { t = 0, joints = { Neck1 = { 30, 0, 0 } } }, { t = 1.2, ease = "out", joints = { Neck1 = { -10, 0, 0 } } } }
-- A joint is a Bone, a Motor6D or an AnimationConstraint, found by name. Each joint blends between the keys that
-- name it, so a key may move one joint and leave the rest alone. fps (say 12) steps the acting like stop-motion.
export type Pose = { t: number, ease: string?, joints: { [string]: { number } } }

-- Life on top of the poses: a layer swings its joints by these turns, as a slow wave (breathing, a swaying tail) or,
-- with noise = true, as a tremble. `amount` keys fade it in and out over the scene; `delay` (seconds per joint, in
-- the order of `chain`) makes the wave travel down a tail or a neck.
--   layers = { { rate = 0.3, joints = { Chest = { 0, 1.5, 0 } }, amount = { { t = 0, v = 0 }, { t = 3, v = 1 } } } }
export type Layer = {
	rate: number?,
	noise: boolean?,
	joints: { [string]: { number } },
	amount: { any }?,
	chain: { string }?,
	delay: number?,
}

export type Clip =
	{ t: number, clip: string | Animation, speed: number?, loop: boolean?, fade: number?, weight: number? }

-- Friendly part names, so one scene file works on R6, R15 and creatures. Anything else is looked up by its own name.
local ALIASES: { [string]: { string } } = {
	head = { "Head" },
	chest = { "UpperTorso", "Torso", "Chest" },
	pelvis = { "LowerTorso", "HumanoidRootPart", "Hips" },
	root = { "HumanoidRootPart" },
	rHand = { "RightHand", "Right Arm" },
	lHand = { "LeftHand", "Left Arm" },
	rFoot = { "RightFoot", "Right Leg" },
	lFoot = { "LeftFoot", "Left Leg" },
}

local function animatorOf(model: Model): Animator?
	local host = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController")
	if not host then
		return nil
	end
	local animator = host:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = host
	end
	return animator
end

-- A clip made by the Rig Animator skill: its module (ReplicatedStorage.RigAnimator) turns a clip name into an asset
-- id: the published id from its Ids list, or in Studio a temporary id for the KeyframeSequence it keeps in
-- ReplicatedStorage.RigAnimations. "set/clip" names the set; a bare name uses the actor's own set (r6, r15 or its name).
local function fromRigAnimator(model: Model, text: string): Animation?
	local module = ReplicatedStorage:FindFirstChild("RigAnimator")
	if not (module and module:IsA("ModuleScript")) then
		return nil
	end
	local ok, RigAnimator = pcall(require, module)
	if not ok or type(RigAnimator) ~= "table" or type(RigAnimator.id) ~= "function" then
		return nil
	end
	local set, clip = text:match("^([^/]+)/(.+)$")
	if not set then
		set = if type(RigAnimator.setOf) == "function" then RigAnimator.setOf(model) else model.Name
		clip = text
	end
	local found, id = pcall(RigAnimator.id, set, clip)
	if not found or type(id) ~= "string" then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	return animation
end

-- A clip is an Animation instance, an asset id ("rbxassetid://123" or a number as text), the name of an Animation
-- kept in the scene's own folder or ReplicatedStorage.CutsceneClips, or the name of a Rig Animator clip.
local function animationFor(clip: string | Animation, folder: Instance?, model: Model): Animation?
	if typeof(clip) == "Instance" then
		return clip
	end
	local text = clip :: string
	if text:match("^rbxassetid://") or text:match("^%d+$") then
		local animation = Instance.new("Animation")
		animation.AnimationId = if text:match("^%d+$") then "rbxassetid://" .. text else text
		return animation
	end
	for _, place in
		{ folder, ReplicatedStorage:FindFirstChild("CutsceneClips"), ReplicatedStorage:FindFirstChild("RigAnimations") }
	do
		local found = place and place:FindFirstChild(text, true)
		if found and found:IsA("Animation") then
			return found
		end
	end
	return fromRigAnimator(model, text)
end

function Actors.new(models: { [string]: Model }, cast: { [string]: any }?, clipFolder: Instance?)
	local self = setmetatable({}, Actors)
	self.models = models
	self.parts = {} :: { [string]: Instance }
	self.tracks = {} :: { { clip: Clip, track: AnimationTrack, model: Model } }
	self.missing = {} :: { string }
	self.posed = {} :: { { joint: Instance, keys: { any }, fps: number? } }
	self.layered = {} :: { { joint: Instance, turn: { number }, layer: any, lag: number, seed: number } }
	self.extra = {} :: { [Instance]: Vector3 }
	for name, def in cast or {} do
		local model = models[name]
		if not model then
			table.insert(self.missing, `actor "{name}" was not given to the scene`)
			continue
		end
		local byJoint: { [string]: { any } } = {}
		for _, pose in def.poses or {} do
			for joint, turn in pose.joints do
				byJoint[joint] = byJoint[joint] or {}
				local cf = CFrame.Angles(math.rad(turn[1] or 0), math.rad(turn[2] or 0), math.rad(turn[3] or 0))
				if turn[4] then
					cf += Vector3.new(turn[4], turn[5] or 0, turn[6] or 0)
				end
				table.insert(byJoint[joint], { t = pose.t, ease = pose.ease, cf = cf })
			end
		end
		for joint, keys in byJoint do
			local found = model:FindFirstChild(joint, true)
			if found and (found:IsA("Bone") or found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
				table.sort(keys, function(a, b)
					return a.t < b.t
				end)
				table.insert(self.posed, { joint = found, keys = keys, fps = def.fps })
			else
				table.insert(self.missing, `actor "{name}": no joint named "{joint}"`)
			end
		end
		for index, layer in def.layers or {} do
			for joint, turn in layer.joints do
				local found = model:FindFirstChild(joint, true)
				if found and (found:IsA("Bone") or found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
					local place = if layer.chain then (table.find(layer.chain, joint) or 1) - 1 else 0
					table.insert(self.layered, {
						joint = found,
						turn = turn,
						layer = layer,
						lag = place * (layer.delay or 0),
						seed = index * 17.3 + #self.layered * 3.1,
					})
				else
					table.insert(self.missing, `actor "{name}": no joint named "{joint}"`)
				end
			end
		end
		local animator = animatorOf(model)
		for _, clip in def.clips or {} do
			local animation = animationFor(clip.clip, clipFolder, model)
			if not animator or not animation then
				table.insert(self.missing, `actor "{name}": clip "{tostring(clip.clip)}" was not found`)
				continue
			end
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok and track then
				track.Priority = Enum.AnimationPriority.Action4
				track.Looped = clip.loop == true
				table.insert(self.tracks, { clip = clip, track = track, model = model })
			else
				table.insert(self.missing, `actor "{name}": clip "{tostring(clip.clip)}" would not load`)
			end
		end
	end
	return self
end

-- A world position for "this actor's head". Falls back to the model's pivot, so a typo moves the camera to the actor
-- and not to the origin.
function Actors:point(actor: string, part: string?, offset: Vector3?): Vector3?
	local model = self.models[actor]
	if not model then
		return nil
	end
	local key = actor .. "/" .. (part or "")
	local found = self.parts[key]
	if not found or not found.Parent then
		found = nil
		for _, name in ALIASES[part or "root"] or { part or "HumanoidRootPart" } do
			local candidate = model:FindFirstChild(name, true)
			if candidate and (candidate:IsA("BasePart") or candidate:IsA("Attachment")) then
				found = candidate
				break
			end
		end
		if found then
			self.parts[key] = found
		end
	end
	local base: CFrame
	if not found then
		base = model:GetPivot()
	elseif found:IsA("Bone") then
		base = found.TransformedWorldCFrame -- where the bone is now, acting included
	elseif found:IsA("Attachment") then
		base = found.WorldCFrame
	else
		base = (found :: BasePart).CFrame
	end
	if offset then
		-- offsets are in the actor's own facing, so "one stud in front of the face" stays in front as it turns
		local facing = model:GetPivot().Rotation
		return base.Position + facing:VectorToWorldSpace(offset)
	end
	return base.Position
end

-- Puts every clip and every posed joint on the pose it has at scene time t.
function Actors:step(t: number)
	local extra = self.extra
	table.clear(extra)
	for _, entry in self.layered do
		local layer = entry.layer
		local amount = Timeline.value(layer.amount, t, 1)
		if amount ~= 0 then
			local time = t - entry.lag
			local wave = if layer.noise
				then math.noise(time * (layer.rate or 8), entry.seed, 0.5) * 2
				else math.sin(time * (layer.rate or 0.3) * math.pi * 2)
			local turn = entry.turn
			extra[entry.joint] = (extra[entry.joint] or Vector3.zero)
				+ Vector3.new(turn[1] or 0, turn[2] or 0, turn[3] or 0) * (wave * amount)
		end
	end
	for _, entry in self.posed do
		local time = if entry.fps then math.floor(t * entry.fps) / entry.fps else t
		local a, b, u = Timeline.span(entry.keys, time)
		local cf = a.cf:Lerp(b.cf, u)
		local more = extra[entry.joint]
		if more then
			cf *= CFrame.Angles(math.rad(more.X), math.rad(more.Y), math.rad(more.Z))
			extra[entry.joint] = nil
		end
		entry.joint.Transform = cf
	end
	for joint, more in extra do
		(joint :: any).Transform = CFrame.Angles(math.rad(more.X), math.rad(more.Y), math.rad(more.Z))
	end
	for _, entry in self.tracks do
		local clip, track = entry.clip, entry.track
		local length = track.Length
		local age = (t - clip.t) * (clip.speed or 1)
		-- Length is 0 until the animation has loaded; the clip starts on the first frame after that.
		-- Past its end a clip holds its last pose until the scene ends (also when a late join or a skip lands
		-- after the end before the clip ever played).
		if age >= 0 and length > 0 then
			if not track.IsPlaying then
				-- TimePosition can only be set on a playing track: play it frozen, then place it
				track:Play(clip.fade or 0.1, clip.weight or 1, 0)
			end
			track.TimePosition = if clip.loop then age % length else math.min(age, length - 1 / 240)
		elseif age < 0 and track.IsPlaying then
			track:Stop(0)
		end
	end
end

function Actors:stop(fade: number?)
	for _, entry in self.tracks do
		entry.track:Stop(fade or 0.2)
		entry.track:Destroy()
	end
	table.clear(self.tracks)
end

-- Lets go of the posed joints. keep = true leaves them on their last pose (the game's own motion takes over from
-- there); otherwise they go back to rest.
function Actors:release(keep: boolean?)
	if not keep then
		for _, entry in self.posed do
			entry.joint.Transform = CFrame.identity
		end
		for _, entry in self.layered do
			(entry.joint :: any).Transform = CFrame.identity
		end
	end
	table.clear(self.posed)
	table.clear(self.layered)
end

return Actors

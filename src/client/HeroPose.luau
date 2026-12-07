--!strict
-- How heroes on the PLAIN R15 avatar hold and swing their weapons (HeroPoseConfig). Replaces the old
-- shoulder-only R15AttackPose: a carry pose that keeps the weapon in front of the body at rest and
-- while walking, and full-body attacks (chest twist, shoulder, elbow, wrist) with a windup, a fast
-- strike and a follow-through. Every client, purely visual: it overwrites joint Transforms right
-- after the stock animations each frame (RunService.Stepped). Driven by the server's AttackStarted
-- events and the replicated ActionState.
--
-- RIGGED visuals (Orel's heroes): their bones carry R15 part names and play the same stock tracks
-- (CharacterAnimator mirrors them), so the same pose values work on Bone.Transform. HeroPose poses
-- those bones for every attack that has NO playable clip (live: nothing is uploaded yet; Archer,
-- Mage and Assassin have no clips at all), and steps aside while a clip or a state clip plays.
-- While the kit's own idle clip loops (CharacterAnimator.ownsRestPose) the Hold carry is not
-- written at all: the clip is the rest pose, so combo clips start from where the bones already are.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HeroPoseConfig = require(ReplicatedStorage.Shared.Config.HeroPoseConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local HeroPose = {}

-- joint name -> the part that holds it
local JOINT_PART = {
	Waist = "UpperTorso",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	-- Nir 3.12 ("an animation for the character itself"): the legs and hips too, for kits whose
	-- swings step into the cast (a pose that leaves them out keeps the stock walk).
	Root = "LowerTorso",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
}

type Joint = Motor6D | AnimationConstraint | Bone
type Resolved = { [string]: CFrame } -- a pose as CFrames; a missing joint = the stock animation
type Segment = { pose: Resolved, seconds: number, ease: (number) -> number }

type Hero = {
	kit: HeroPoseConfig.KitPoses,
	joints: { [string]: Joint },
	written: { [string]: CFrame }, -- what we wrote last frame (the pose we blend from)
	from: { [string]: CFrame }, -- the pose at the start of the current segment
	segments: { Segment }, -- the queue (an attack); empty = hold / state
	index: number,
	startedAt: number,
	busyUntil: number, -- an attack plays until then
	state: string?,
	token: number,
	actionId: string?, -- the attack being swung (impact timing)
	rigged: boolean, -- posing the rigged visual's bones (not the hidden R15's joints)
	yieldUntil: number, -- a clip plays this attack until then: hands off
	gatherYieldUntil: number, -- the yieldUntil a GATHER clip set (a new swing may cut it short)
	frozenUntil: number, -- hit-stop: the pose holds still until then
	yielded: boolean, -- a clip had the bones last frame (blend back in when it lets go)
	clipAction: string?, -- the attack a CLIP plays now (impact timing while HeroPose yields)
	clipStrikeAt: number, -- os.clock() when that clip's strike phase starts
	clipActive: number, -- its strike phase seconds
	stoppedToken: number, -- the swing that already froze (one freeze per swing)
	legWeight: number, -- 1 = the pose has the legs and hips, 0 = the walk has them (moving)
	legAt: number, -- os.clock() of the last legWeight update
	clipIdle: boolean, -- the rigged visual loops its kit's idle clip: no Hold under it (base = that clip)
}

local heroes: { [Model]: Hero } = {}

local function quadOut(t: number): number
	return 1 - (1 - t) * (1 - t)
end
local function cubicInOut(t: number): number
	return if t < 0.5 then 4 * t * t * t else 1 - (-2 * t + 2) ^ 3 / 2
end
local function sineInOut(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

local function toCFrame(v: Vector3): CFrame
	return CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
end

local function mirrored(pose: HeroPoseConfig.Pose): HeroPoseConfig.Pose
	local out = {}
	for name, v in pose do
		local other = if string.sub(name, 1, 5) == "Right"
			then "Left" .. string.sub(name, 6)
			elseif string.sub(name, 1, 4) == "Left" then "Right" .. string.sub(name, 5)
			else name
		out[other] = Vector3.new(v.X, -v.Y, -v.Z)
	end
	return out
end

-- The hold pose with `pose` laid over it, as CFrames. While the kit's own idle clip plays (clipIdle)
-- the hold is left out: joints `pose` does not name keep that clip (no fists-era carry over it).
local function resolve(hero: Hero, pose: HeroPoseConfig.Pose?): Resolved
	local out: Resolved = {}
	if not hero.clipIdle then
		for name, v in hero.kit.Hold do
			out[name] = toCFrame(v)
		end
	end
	if pose then
		for name, v in pose do
			out[name] = toCFrame(v)
		end
	end
	return out
end

local function rigged(character: Model): boolean
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	return visual ~= nil and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true
end

local function findJoints(character: Model): { [string]: Joint }
	local joints = {}
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if visual and rigged(character) then
		-- bones are named after the R15 part they stand for (LeftUpperArm, ...)
		for name, partName in JOINT_PART do
			local bone = visual:FindFirstChild(partName, true)
			if bone and bone:IsA("Bone") then
				joints[name] = bone
			end
		end
		return joints
	end
	for name, partName in JOINT_PART do
		local part = character:FindFirstChild(partName)
		local joint = if part then part:FindFirstChild(name) else nil
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			joints[name] = joint :: Joint
		end
	end
	return joints
end

-- The hero entry for a character that should be posed, else nil.
local function heroOf(character: Model): Hero?
	local existing = heroes[character]
	if existing then
		if existing.rigged ~= rigged(character) then
			-- the rigged visual arrived (or left) after the entry was made: pose the other skeleton
			existing.rigged = rigged(character)
			existing.joints = findJoints(character)
			existing.written = {}
			existing.from = {}
			-- (Asta, PR 285: the spawn blend queued for the plain avatar still targeted the Hold carry,
			-- so the new rigged Warrior's arm sat in it ~0.3 s, then snapped 118 deg to its idle clip.
			-- Restart it on this skeleton: from the clip's pose into the hold it should have now, which
			-- is nothing at all for a kit whose own idle is the rest pose.)
			existing.clipIdle = CharacterAnimator.ownsRestPose(character)
			local states = existing.kit.HoldStates
			local statePose = if existing.state and states then states[existing.state] else nil
			existing.segments =
				{ { pose = resolve(existing, statePose), seconds = HeroPoseConfig.SpawnBlendSeconds, ease = quadOut } }
			existing.index = 1
			existing.startedAt = os.clock()
		end
		return existing
	end
	local kitName = character:GetAttribute("Kit")
	if type(kitName) ~= "string" then
		return nil
	end
	local kit = (HeroPoseConfig.Kits :: { [string]: HeroPoseConfig.KitPoses })[kitName]
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not kit or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local hero: Hero = {
		kit = kit,
		joints = findJoints(character),
		written = {},
		from = {},
		segments = {},
		index = 0,
		startedAt = os.clock(),
		busyUntil = 0,
		state = nil,
		token = 0,
		actionId = nil,
		rigged = rigged(character),
		yieldUntil = 0,
		gatherYieldUntil = -1,
		frozenUntil = 0,
		yielded = false,
		stoppedToken = -1,
		clipAction = nil,
		clipStrikeAt = 0,
		clipActive = 0,
		legWeight = 1,
		legAt = os.clock(),
		clipIdle = CharacterAnimator.ownsRestPose(character),
	}
	heroes[character] = hero
	return hero
end

-- The live stock value of a joint (what the Animator wrote this frame), or identity when the
-- Animator left our own last write in place (it does not animate that joint right now).
local function stockOf(hero: Hero, name: string): CFrame
	local joint = hero.joints[name]
	if not joint or not joint.Parent then
		return CFrame.identity
	end
	local live = joint.Transform
	local mine = hero.written[name]
	if mine and live == mine then
		return CFrame.identity
	end
	return live
end

-- Starts a new queue from wherever the joints are now.
local function play(hero: Hero, segments: { Segment })
	hero.from = table.clone(hero.written)
	hero.segments = segments
	hero.index = 1
	hero.startedAt = os.clock()
end

local function heldPose(hero: Hero): Resolved
	local states = hero.kit.HoldStates
	local statePose = if hero.state and states then states[hero.state] else nil
	return resolve(hero, statePose)
end

local function swingFor(hero: Hero, actionId: string): (HeroPoseConfig.Swing?, boolean)
	for _, pattern in HeroPoseConfig.SkipPatterns do
		if string.match(actionId, pattern) then
			return nil, false
		end
	end
	local kit = hero.kit
	local action = Actions.get(actionId)
	local step = tonumber(string.match(actionId, "(%d+)$"))
	local name: string? = nil
	if kit.Finisher and action and step and step > 1 and action.ComboNext == nil then
		name = kit.Finisher
	end
	if not name then
		for _, rule in kit.Actions do
			if string.match(actionId, rule.Pattern) then
				name = rule.Swing
				break
			end
		end
	end
	local swing = kit.Swings[name or kit.Default]
	local mirror = swing ~= nil and swing.Mirror == true and step ~= nil and step % 2 == 0
	return swing, mirror
end

local function onAttack(character: Model, actionId: string)
	local hero = heroOf(character)
	local action = Actions.get(actionId)
	if not hero or not action then
		return
	end
	local kitDef = Kits.get(character:GetAttribute("Kit") :: string)
	if kitDef and kitDef.Bindings.Escape == actionId then
		return -- dashes / blinks move the body, not the arms
	end
	if CharacterAnimator.playsAttack(character, actionId) then
		-- the attack clip plays this one: hands off until it is over
		hero.yieldUntil = os.clock() + action.Windup + action.Active + action.Recovery
		hero.clipAction = actionId
		hero.clipStrikeAt = os.clock() + action.Windup
		hero.clipActive = action.Active
		hero.actionId = nil
		hero.segments = {}
		hero.busyUntil = 0
		return
	end
	local swing, mirror = swingFor(hero, actionId)
	if not swing then
		return
	end
	hero.yieldUntil = 0
	hero.clipAction = nil
	hero.actionId = actionId
	local function pose(p: HeroPoseConfig.Pose): Resolved
		return resolve(hero, if mirror then mirrored(p) else p)
	end
	local windup = math.max(action.Windup, 0.06)
	local strike = math.max(action.Active, HeroPoseConfig.StrikeMinSeconds)
	local follow = HeroPoseConfig.FollowSeconds
	local recover = math.max(action.Recovery - follow, HeroPoseConfig.RecoverMinSeconds)
	hero.token += 1
	hero.busyUntil = os.clock() + windup + strike + follow + recover
	play(hero, {
		{ pose = pose(swing.Windup), seconds = windup, ease = quadOut },
		{ pose = pose(swing.Strike), seconds = strike, ease = cubicInOut },
		{ pose = pose(swing.Follow), seconds = follow, ease = quadOut },
		{ pose = heldPose(hero), seconds = recover, ease = sineInOut },
	})
end

local function onState(character: Model)
	local hero = heroOf(character)
	if not hero then
		return
	end
	local value = character:GetAttribute(CombatConfig.ActionStateAttribute)
	local states = hero.kit.HoldStates
	local state = if type(value) == "string" and states and states[value] then value else nil
	if state == hero.state then
		return
	end
	hero.state = state
	if os.clock() < hero.busyUntil and state == nil then
		return -- an attack is playing; it ends in the (new) hold pose anyway
	end
	hero.busyUntil = 0
	play(hero, { { pose = heldPose(hero), seconds = HeroPoseConfig.ReturnSeconds, ease = quadOut } })
end

-- Joints that belong to the legs: posed only while the hero (nearly) stands still (Asta 3 on #209:
-- held in a lunge while running, the feet slid at 15 studs/s; the walk keeps them while moving).
local LEG_JOINTS = { Root = true, RightHip = true, RightKnee = true, LeftHip = true, LeftKnee = true }

local function step()
	local now = os.clock()
	for character, hero in heroes do
		if character.Parent == nil then
			heroes[character] = nil
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end
		if hero.rigged ~= rigged(character) then
			heroOf(character) -- the visual changed: re-target the other skeleton
		end
		local clipIdle = CharacterAnimator.ownsRestPose(character)
		if clipIdle ~= hero.clipIdle then
			-- the idle clip started (rods drawn, clips loaded) or stopped: ease from what we wrote into
			-- the new hold (no Hold = the clip's own pose)
			hero.clipIdle = clipIdle
			if #hero.segments == 0 then
				play(hero, { { pose = heldPose(hero), seconds = HeroPoseConfig.ReturnSeconds, ease = quadOut } })
			end
		end
		local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
		if now < hero.yieldUntil or (type(state) == "string" and CharacterAnimator.playsState(character, state)) then
			-- a clip owns the bones right now: write nothing, start from the stock pose afterwards
			hero.written = {}
			hero.from = {}
			hero.yielded = true
			continue
		end
		if hero.yielded then
			-- The clip just let go: blend from the Animator's pose (the clip fading out) into the hold,
			-- never the hold at full weight on the first frame (Asta 3, 3.12: a one-frame snap of the
			-- hand 1.3-1.6 studs at the end of every clip swing).
			hero.yielded = false
			if #hero.segments == 0 then
				play(hero, { { pose = heldPose(hero), seconds = HeroPoseConfig.ReturnSeconds, ease = quadOut } })
			end
		end
		if now < hero.frozenUntil then
			-- hit-stop: hold the last written pose (the Animator rewrote the joints this frame)
			for name, value in hero.written do
				local joint = hero.joints[name]
				if joint and joint.Parent then
					joint.Transform = value
				end
			end
			continue
		end
		-- advance the queue
		local segment = hero.segments[hero.index]
		while segment and now - hero.startedAt >= segment.seconds do
			hero.from = segment.pose
			hero.startedAt += segment.seconds
			hero.index += 1
			segment = hero.segments[hero.index]
		end
		local target: Resolved, t: number
		if segment then
			target = segment.pose
			t = segment.ease(math.clamp((now - hero.startedAt) / math.max(segment.seconds, 1e-3), 0, 1))
		else
			hero.segments = {}
			target = heldPose(hero)
			t = 1
		end
		-- The avatar's appearance swaps limb parts after spawn: a lost joint means look again.
		for _, joint in hero.joints do
			if not joint:IsDescendantOf(character) then
				hero.joints = findJoints(character)
				hero.written = {}
				break
			end
		end
		-- the legs' share of the pose: eases to 0 while moving, back to 1 when standing
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		local velocity = if rootPart and rootPart:IsA("BasePart") then rootPart.AssemblyLinearVelocity else Vector3.zero
		local still = Vector3.new(velocity.X, 0, velocity.Z).Magnitude < HeroPoseConfig.LegsStillSpeed
		local dt = math.min(now - hero.legAt, 0.1)
		hero.legAt = now
		local rate = dt / HeroPoseConfig.LegsBlendSeconds
		hero.legWeight = math.clamp(hero.legWeight + (if still then rate else -rate), 0, 1)
		for name, joint in hero.joints do
			if not joint:IsDescendantOf(character) then
				continue
			end
			local goal = target[name]
			local start = hero.from[name]
			if goal == nil and start == nil then
				if hero.written[name] then
					hero.written[name] = nil -- released: the stock animation has it again
				end
				continue
			end
			local stock = stockOf(hero, name)
			local a = start or stock
			local b = goal or stock
			local value = if t >= 1 then b else a:Lerp(b, t)
			if LEG_JOINTS[name] and hero.legWeight < 1 then
				value = stock:Lerp(value, hero.legWeight)
			end
			if goal == nil and t >= 1 then
				hero.written[name] = nil
				hero.from[name] = nil
				joint.Transform = stock
				continue
			end
			joint.Transform = value
			hero.written[name] = value
		end
	end
end

local function watch(character: Model)
	-- the hold eases in from the stock pose once the Kit attribute is there
	-- (Asta 3: the Kit attribute is often set ~40 ms BEFORE the Humanoid replicates; heroOf needs the
	-- Humanoid, so wait for it rather than give up.)
	local function begin()
		task.spawn(function()
			if not character:FindFirstChildOfClass("Humanoid") then
				character:WaitForChild("Humanoid", 10)
			end
			if character.Parent == nil then
				return
			end
			local hero = heroOf(character)
			if hero then
				hero.joints = findJoints(character)
				play(hero, { { pose = heldPose(hero), seconds = HeroPoseConfig.SpawnBlendSeconds, ease = quadOut } })
			end
		end)
	end
	if character:GetAttribute("Kit") ~= nil then
		begin()
	end
	character:GetAttributeChangedSignal("Kit"):Connect(function()
		heroes[character] = nil
		begin()
	end)
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		onState(character)
	end)
	-- the avatar's appearance can swap the limb parts after spawn: find the joints again
	character.DescendantAdded:Connect(function(item)
		if (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) and JOINT_PART[item.Name] then
			local hero = heroes[character]
			if hero then
				hero.joints = findJoints(character)
			end
		end
	end)
end

-- The gather clips loaded on the local player's own Animator, by asset id.
local gatherTracks: { [number]: AnimationTrack } = {}
local gatherAnimator: Animator? = nil

local function gatherTrack(character: Model, id: number): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	if animator ~= gatherAnimator then
		gatherAnimator = animator -- a new character: load again
		table.clear(gatherTracks)
	end
	local track = gatherTracks[id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = `rbxassetid://{id}`
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return nil
		end
		loaded.Priority = Enum.AnimationPriority.Action
		loaded.Looped = false
		gatherTracks[id] = loaded
		track = loaded
	end
	return track
end

-- A gathering swing (GatherFx): `kind` "Tree" (axe) or "Rock" (pickaxe); the strike lands `windup`
-- seconds from now, when the server's hit arrives. Returns false when this hero is not posed here.
function HeroPose.gather(character: Model, kind: string, windup: number): boolean
	local hero = heroOf(character)
	local swing = (HeroPoseConfig.Gather :: { [string]: HeroPoseConfig.Swing })[kind]
	-- A clip attack owns the bones until yieldUntil; a gather clip's own yield does not block the next
	-- swing (Asta 4.12: in frenzy, ~0.33 s apart, every second swing was lost).
	if not hero or not swing or (os.clock() < hero.yieldUntil and hero.yieldUntil ~= hero.gatherYieldUntil) then
		return false
	end
	-- Every second axe swing cuts from the other side (a felling notch): the twists flip (Y and Z),
	-- the tool stays in the right hand.
	hero.token += 1
	local clips = HeroPoseConfig.GatherClips[kind]
	if clips and #clips > 0 then
		-- The clip swings this one: the own client plays it (it replicates), every client stands aside.
		local speed = HeroPoseConfig.GatherClipHitAt / math.max(windup, 0.05)
		local seconds = HeroPoseConfig.GatherClipSeconds / speed
		local played = true
		if character == Players.LocalPlayer.Character then
			local track = gatherTrack(character, clips[(hero.token % #clips) + 1])
			if track then
				track:Play(0.05, 1, speed)
			else
				played = false
			end
		end
		if played then
			hero.segments = {}
			hero.actionId = nil
			hero.busyUntil = 0
			hero.yieldUntil = os.clock() + seconds
			hero.gatherYieldUntil = hero.yieldUntil
			return true
		end
	end
	local flip = (HeroPoseConfig.GatherAlternate :: { [string]: boolean })[kind] == true and hero.token % 2 == 0
	local function pose(p: HeroPoseConfig.Pose): Resolved
		if not flip then
			return resolve(hero, p)
		end
		local turned: HeroPoseConfig.Pose = {}
		for name, v in p do
			turned[name] = if name == "Waist" or string.find(name, "Shoulder") then Vector3.new(v.X, -v.Y, v.Z) else v
		end
		return resolve(hero, turned)
	end
	local strike = HeroPoseConfig.GatherStrikeSeconds
	local follow = HeroPoseConfig.FollowSeconds
	local raise = math.max(windup - strike, 0.1)
	hero.actionId = nil
	hero.busyUntil = os.clock() + raise + strike + follow + HeroPoseConfig.RecoverMinSeconds + 0.1
	play(hero, {
		{ pose = pose(swing.Windup), seconds = raise, ease = quadOut },
		{ pose = pose(swing.Strike), seconds = strike, ease = cubicInOut },
		{ pose = pose(swing.Follow), seconds = follow, ease = quadOut },
		{ pose = heldPose(hero), seconds = HeroPoseConfig.RecoverMinSeconds + 0.1, ease = sineInOut },
	})
	-- the short hit pause as the blade bites
	local token = hero.token
	task.delay(raise + strike, function()
		if heroes[character] == hero and hero.token == token then
			HeroPose.hitStop(character, HeroPoseConfig.GatherImpactHold)
		end
	end)
	return true
end

-- True when HeroPose animates this character's attack (so weld-swing fallbacks stay still).
function HeroPose.drives(character: Model, actionId: string?): boolean
	local hero = heroOf(character)
	if not hero then
		return false
	end
	if actionId == nil then
		return true
	end
	if CharacterAnimator.playsAttack(character, actionId) then
		return false -- the clip swings this one
	end
	local swing = swingFor(hero, actionId)
	return swing ~= nil
end

-- Extra delay after the windup until the blade is in front (mid-strike), for effects emitted on a
-- weapon hook: at the windup's end the HeroPose blade is still cocked back at the side.
function HeroPose.midStrikeDelay(character: Model, actionId: string): number
	local action = Actions.get(actionId)
	if not action or not HeroPose.drives(character, actionId) then
		return 0
	end
	return 0.5 * math.max(action.Active, HeroPoseConfig.StrikeMinSeconds)
end

-- Seconds from now until this hero's blade is ImpactAt through the strike of `actionId` (0 when it
-- is not swinging that attack, or the blade is already past). Hit feel waits this long so the
-- freeze, flash and sound land with the blade, not at the end of the windup.
function HeroPose.impactDelay(character: Model, actionId: string?): number
	local hero = heroes[character]
	if not hero or actionId == nil then
		return 0
	end
	if hero.clipAction == actionId and os.clock() < hero.yieldUntil then
		-- A clip swings this one (Asta 3, 3.12: the hit sound came ~0.05 s early): the blade bites
		-- ImpactAt through the clip's strike phase, as with the code swing.
		local untilImpact = hero.clipStrikeAt + hero.clipActive * HeroPoseConfig.ImpactAt - os.clock()
		return math.clamp(untilImpact, 0, HeroPoseConfig.ImpactMaxDelay)
	end
	if hero.actionId ~= actionId then
		return 0
	end
	local windup, strike = hero.segments[1], hero.segments[2]
	if not windup or not strike or hero.index > 2 then
		return 0
	end
	local elapsed = os.clock() - hero.startedAt
	local untilImpact = if hero.index == 1
		then (windup.seconds - elapsed) + strike.seconds * HeroPoseConfig.ImpactAt
		else strike.seconds * HeroPoseConfig.ImpactAt - elapsed
	return math.clamp(untilImpact, 0, HeroPoseConfig.ImpactMaxDelay)
end

-- Runs fn at the blade's impact moment for a Hit payload (at once for anything else).
function HeroPose.atImpact(payload: { [string]: any }, fn: () -> ())
	local attacker, actionId = payload.attacker, payload.actionId
	local delay = 0
	if
		payload.lingering ~= true
		and typeof(attacker) == "Instance"
		and attacker:IsA("Model")
		and type(actionId) == "string"
	then
		delay = HeroPose.impactDelay(attacker, actionId)
	end
	if delay > 0 then
		task.delay(delay, fn)
	else
		fn()
	end
end

-- Hit-stop (HitFeedback): the swing freezes for `seconds`, then carries on where it was.
function HeroPose.hitStop(character: Model, seconds: number)
	local hero = heroes[character]
	if not hero or seconds <= 0 or #hero.segments == 0 then
		return
	end
	-- One freeze per swing. Asta 3 (v123): the Sword Fighter's spin hits several monsters, and each
	-- hit stacked its own stop - the hand stuck for 0.11-0.13 s, then jumped 3-4 studs to catch up.
	if hero.stoppedToken == hero.token then
		return
	end
	hero.stoppedToken = hero.token
	local now = os.clock()
	local added = math.max(now + seconds - math.max(hero.frozenUntil, now), 0)
	hero.frozenUntil = math.max(hero.frozenUntil, now + seconds)
	hero.startedAt += added
	hero.busyUntil += added
end

-- Loads the gather clips on the own character as it spawns (Asta 4.12: the first two swings played
-- no clip while the animations were still downloading).
local function preloadGather(character: Model)
	task.defer(function()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid or not humanoid:IsA("Humanoid") then
			return
		end
		humanoid:WaitForChild("Animator", 10)
		local animations: { Instance } = {}
		for _, ids in HeroPoseConfig.GatherClips do
			for _, id in ids do
				local track = gatherTrack(character, id)
				if track then
					table.insert(animations, track.Animation)
				end
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(animations)
		end)
	end)
end

function HeroPose.start()
	if not HeroPoseConfig.Enabled then
		return
	end
	local localPlayer = Players.LocalPlayer
	if localPlayer.Character then
		preloadGather(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(preloadGather)
	local function onPlayer(player: Player)
		if player.Character then
			watch(player.Character)
		end
		player.CharacterAdded:Connect(watch)
	end
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	RunService.Stepped:Connect(step)
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker, actionId = payload.attacker, payload.actionId
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
			onAttack(attacker, actionId)
		end
	end)
end

return HeroPose

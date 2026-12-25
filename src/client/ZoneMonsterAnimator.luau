--!strict
-- Zone monsters (client): poses the bones of every nearby zone monster each frame, from code
-- (shared MonsterMotion): idle, a heavy walk, its attack and a backwards fall. Cosmetic only.
-- What it plays comes from what the server already replicates:
--   moving            -> the creature root's own movement
--   attack            -> the ActionState attribute turning "Windup" (the blow lands with the damage)
--   death             -> the Health attribute reaching 0
--   flinch            -> a CombatEvent "Hit" on it while alive (Magna 7, KillJuiceConfig.Flinch)
--   roar              -> the server bumping the boss roar attribute (Magna 8: boss intro / rage,
--                        a pack leader's war cry); a model attribute DeathSeconds slows its fall
-- World bosses can also wear real clips (ZoneMonsterConfig.BossClips, 4.12): a heavy walk instead
-- of the code walk, and the Cataclysm windup when the server bumps BossClips.TellAttribute. A clip
-- plays INSTEAD of the code pose; no id = code as before. Asta 4.12 fixes:
--   * ground lock: Roblox does not scale a clip's Hips translation with the model, so a scaled boss
--     floats in a crouch. While a clip plays, the Hips are moved so the lowest foot sits at its rest
--     height (one clip fits every boss size, no re-upload).
--   * no pops: clips start and stop at once and the code blends from the last drawn pose itself.
--   * poses are written in PreSimulation, after the Animator's step, so a clip can't overwrite them.
-- A pose is a rotation delta D per bone in the model frame; with R = the bone's rest rotation in
-- that frame, Bone.Transform = R^-1 * D * R, so parent deltas carry down the chain.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BossFightConfig = require(ReplicatedStorage.Shared.Config.BossFightConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local MonsterMotion = require(ReplicatedStorage.Shared.MonsterMotion)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local KillJuiceConfig = require(ReplicatedStorage.Shared.Config.KillJuiceConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiKit = require(script.Parent.UiKit)
local HitStopTargets = require(script.Parent.HitStopTargets)

type BoneRig = { bone: Bone, name: string, rest: CFrame, restInverse: CFrame, at: Vector3, fix: Vector3 }

-- A bone with its rest pose in its mesh part's space: the chain of Bone.CFrame from the part, with
-- no Transform (Bone.WorldCFrame leaves out only the bone's OWN Transform, not its parents').
type RestBone = { bone: Bone, part: BasePart, rest: CFrame }

type Mode = "code" | "walk" | "tell" | "roar" | "idle" | "death"

type Clips = {
	walk: AnimationTrack?, -- world bosses only (all the clips but the idle are)
	tell: AnimationTrack?,
	roar: AnimationTrack?,
	death: AnimationTrack?,
	idle: AnimationTrack?, -- every zone monster
	lastTell: any,
	tellSpeed: number?, -- set when the server starts a tell: play the windup clip at this speed
	tellAt: number, -- when it was set (a boss posed late, e.g. far away, skips a stale tell)
	mode: Mode,
	feet: { RestBone }, -- feet and toes: the lowest one is kept on the ground while a clip plays
	hips: RestBone?,
	strideScale: number, -- this monster's walk clip pace (BossClips.HeavyWalk.StrideScale)
}

type Tracked = {
	model: Model,
	root: BasePart,
	bones: { BoneRig },
	height: number,
	attack: "Slam" | "Swipe",
	attackSeconds: number,
	lastPosition: Vector3,
	speed: number,
	walkWeight: number,
	phase: number,
	seed: number,
	wasWindup: boolean,
	attackStart: number?,
	deathStart: number?,
	flinchStart: number?, -- Magna 7: a hit landed (KillJuiceConfig.Flinch)
	roarStart: number?, -- Magna 8: the roar attribute changed
	lastRoar: any,
	distance: number,
	direction: number, -- 1 walking forwards, -1 backing off
	clips: Clips?, -- world bosses with uploaded clips only
	blendStart: number?, -- a switch between clip and code: blend from `blendFrom` to the new pose
	blendFrom: { [Bone]: CFrame }?,
	drawn: { [Bone]: CFrame }, -- the pose written last frame (a switch blends from it)
}

local ZoneMonsterAnimator = {}

local Flinch = KillJuiceConfig.Flinch
local ROAR_ATTRIBUTE: string = WildEliteConfig.Boss.Visual.RoarAttribute
local ROAR_SECONDS = BossFightConfig.RoarSeconds
local flinchDeltas = MonsterMotion.flinch(Flinch)

local BossClips = ZoneMonsterConfig.BossClips

local tracked: { [Model]: Tracked } = {}
local pending: { [Model]: boolean } = {}

local function collectBones(visual: Instance): { BoneRig }?
	local wanted: { [string]: boolean } = {}
	for _, name in MonsterMotion.Bones do
		wanted[name] = true
	end
	local bones: { BoneRig } = {}
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") and wanted[descendant.Name] then
			local part = descendant:FindFirstAncestorWhichIsA("BasePart")
			local frame = if part then part:GetAttribute(ZoneMonsterConfig.FrameAttribute) else nil
			if not part or typeof(frame) ~= "CFrame" then
				return nil
			end
			-- WorldCFrame is the bone's rest pose (it leaves Transform out).
			local toModel = (part.CFrame.Rotation * frame):Inverse()
			local rest = toModel * descendant.WorldCFrame.Rotation
			table.insert(bones, {
				bone = descendant,
				name = descendant.Name,
				rest = rest,
				restInverse = rest:Inverse(),
				at = toModel * descendant.WorldPosition, -- model axes; only differences are used
				fix = Vector3.zero,
			})
			wanted[descendant.Name] = false
		end
	end
	-- All of them or nothing: a model that is still streaming in is tried again (track).
	return if #bones == #MonsterMotion.Bones then bones else nil
end

-- The motion was written on a rig whose arms rest AuthoredArmDropDegrees below level. The same
-- monster's FBX can rest in a T-pose instead, so each upper arm gets a roll that brings it to the
-- authored rest first (roll > 0 raises the LEFT arm and lowers the RIGHT one).
local function fitArms(bones: { BoneRig })
	local byName: { [string]: BoneRig } = {}
	for _, rig in bones do
		byName[rig.name] = rig
	end
	for side, sign in { Left = -1, Right = 1 } do
		local upper, fore = byName[side .. "Arm"], byName[side .. "ForeArm"]
		if upper and fore then
			local along = fore.at - upper.at
			local drop = math.deg(math.atan2(-along.Y, Vector3.new(along.X, 0, along.Z).Magnitude))
			upper.fix = Vector3.new(0, 0, sign * (ZoneMonsterConfig.AuthoredArmDropDegrees - drop))
		end
	end
end

-- The server strips the template's AnimationController (nothing may fight the code bones), so the
-- clips get a local one. Wait briefly in case one arrives anyway: two controllers freeze every clip.
local function animatorOf(visual: Instance): Animator
	local controller = visual:FindFirstChildWhichIsA("AnimationController", true)
	if not controller then
		task.wait(BossClips.ControllerWaitSeconds)
		controller = visual:FindFirstChildWhichIsA("AnimationController", true)
	end
	if not controller then
		local created = Instance.new("AnimationController")
		created.Parent = visual
		controller = created
	end
	local animator = (controller :: Instance):FindFirstChildWhichIsA("Animator")
	if not animator then
		local created = Instance.new("Animator")
		created.Parent = controller
		animator = created
	end
	return animator :: Animator
end

local function loadClip(animator: Animator, name: string, looped: boolean): AnimationTrack?
	local id = BossClips.AssetIds[name]
	if not id then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = `rbxassetid://{id}`
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok then
		warn(`ZoneMonsterAnimator: clip {name} did not load ({track})`)
		return nil
	end
	track.Looped = looped
	track.Priority = if looped then Enum.AnimationPriority.Movement else Enum.AnimationPriority.Action
	return track
end

-- World bosses only, and only when at least one clip has an id.
local function loadClips(model: Model, visual: Instance): Clips?
	if next(BossClips.AssetIds) == nil then
		return nil
	end
	local boss = model:GetAttribute("WildBoss") == true
	local monsterId = model:GetAttribute(ZoneMonsterConfig.MonsterAttribute)
	local animator = animatorOf(visual)
	local idle = loadClip(animator, BossClips.Idle.Name, true)
	local walk: AnimationTrack?, tell: AnimationTrack?, roar: AnimationTrack?, death: AnimationTrack? =
		nil, nil, nil, nil
	if boss then
		local walkNames = BossClips.HeavyWalk.ClipByMonster :: { [string]: string }
		local walkName = if type(monsterId) == "string" then walkNames[monsterId] else nil
		walk = loadClip(animator, walkName or BossClips.HeavyWalk.Name, true)
		tell = loadClip(animator, BossClips.CataclysmTell.Name, false)
		roar = loadClip(animator, BossClips.Roar.Name, false)
		death = loadClip(animator, BossClips.Death.Name, false)
	end
	if not (idle or walk or tell or roar or death) then
		return nil
	end
	local feet: { RestBone } = {}
	local hips: RestBone? = nil
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") then
			local isFoot = table.find(BossClips.GroundBones, descendant.Name) ~= nil
			if isFoot or descendant.Name == MonsterMotion.HipsBone then
				local part = descendant:FindFirstAncestorWhichIsA("BasePart")
				if part then
					local rest = descendant.CFrame
					local parent = descendant.Parent
					while parent and parent:IsA("Bone") do
						rest = parent.CFrame * rest
						parent = parent.Parent
					end
					local item: RestBone = { bone = descendant, part = part, rest = rest }
					if isFoot then
						table.insert(feet, item)
					else
						hips = item
					end
				end
			end
		end
	end
	local strides = BossClips.HeavyWalk.StrideScale :: { [string]: number }
	local strideScale = if type(monsterId) == "string" then strides[monsterId] or 1 else 1
	return {
		walk = walk,
		tell = tell,
		roar = roar,
		death = death,
		idle = idle,
		lastTell = model:GetAttribute(BossClips.TellAttribute),
		tellSpeed = nil,
		tellAt = 0,
		mode = "code",
		feet = feet,
		hips = hips,
		strideScale = strideScale,
	}
end

local function track(model: Model)
	if tracked[model] or pending[model] then
		return
	end
	pending[model] = true
	-- Read before the waits below (bones, clips): a roar bumped meanwhile must still play (Asta 4.12).
	-- A roar the server bumped just before we first saw the model plays too.
	local firstRoar = model:GetAttribute(ROAR_ATTRIBUTE)
	local roarAt = model:GetAttribute(BossFightConfig.RoarAtAttribute)
	if type(roarAt) == "number" and workspace:GetServerTimeNow() - roarAt < BossFightConfig.RoarLateSeconds then
		firstRoar = false -- never equal to the attribute: the first step sees a new roar
	end
	task.spawn(function()
		local visual = model:WaitForChild(ModelSwapConfig.VisualName, 10)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		pending[model] = nil
		local monsterId = model:GetAttribute(ZoneMonsterConfig.MonsterAttribute)
		local monster = if type(monsterId) == "string" then ZoneMonsterConfig.Monsters[monsterId] else nil
		local height = model:GetAttribute(ZoneMonsterConfig.HeightAttribute)
		if not visual or not root or not root:IsA("BasePart") or not monster or model.Parent == nil then
			return
		end
		local bones = collectBones(visual)
		local tries = 0
		while not bones and tries < ZoneMonsterConfig.BoneWaitTries and model.Parent ~= nil do
			tries += 1
			task.wait(ZoneMonsterConfig.BoneWaitSeconds)
			-- the first Visual seen can be a look the server swapped out right after (Asta 3.12)
			local current = model:FindFirstChild(ModelSwapConfig.VisualName)
			if current then
				visual = current
			end
			bones = collectBones(visual)
		end
		if not bones then
			if model.Parent ~= nil then
				warn(`ZoneMonsterAnimator: {model.Name} has no usable bones; it stays in its rest pose`)
			end
			return
		end
		fitArms(bones)
		-- The whole attack is timed so its blow lands when the server's windup ends.
		local typeId = model:GetAttribute("Creature")
		local types = WaveConfig.CreatureTypes :: { [string]: { AttackWindup: number? } }
		local def = if type(typeId) == "string" then types[typeId] else nil
		local windup = (if def then def.AttackWindup else nil) or ZoneMonsterConfig.DefaultWindupSeconds
		tracked[model] = {
			model = model,
			root = root,
			bones = bones,
			height = if type(height) == "number" then height else monster.Height,
			attack = monster.Attack,
			attackSeconds = math.max(ZoneMonsterConfig.AttackMinSeconds, windup / MonsterMotion.HitAt[monster.Attack]),
			lastPosition = root.Position,
			speed = 0,
			walkWeight = 0,
			phase = 0,
			seed = math.random() * 10,
			wasWindup = false,
			attackStart = nil,
			deathStart = nil,
			flinchStart = nil,
			roarStart = nil,
			lastRoar = firstRoar, -- no roar for one that already roared before we saw it
			distance = math.huge,
			direction = 1,
			clips = loadClips(model, visual),
			blendStart = nil,
			blendFrom = nil,
			drawn = {},
		}
	end)
end

-- Blends the pose just set on the bones from the snapshot taken at the last clip / code switch.
local function blendIn(entry: Tracked, now: number)
	local start, from = entry.blendStart, entry.blendFrom
	if not start or not from then
		return
	end
	local k = (now - start) / BossClips.BlendSeconds
	if k >= 1 then
		entry.blendStart, entry.blendFrom = nil, nil
		return
	end
	k = k * k * (3 - 2 * k) -- smoothstep
	for bone, old in from do
		bone.Transform = old:Lerp(bone.Transform, k)
	end
end

-- Blends from the pose DRAWN last frame (with the ground lock's Hips offset): bone.Transform here
-- can already hold the Animator's raw clip pose, which would make the boss hop (Asta 4.12).
local function snapshot(entry: Tracked, now: number)
	local from: { [Bone]: CFrame } = {}
	for _, rig in entry.bones do
		from[rig.bone] = entry.drawn[rig.bone] or rig.bone.Transform
	end
	entry.blendStart, entry.blendFrom = now, from
end

local function remember(entry: Tracked)
	for _, rig in entry.bones do
		entry.drawn[rig.bone] = rig.bone.Transform
	end
end

local function apply(entry: Tracked, pose: MonsterMotion.Pose, now: number)
	for _, rig in entry.bones do
		local delta = pose.r[rig.name] + rig.fix
		local turn = CFrame.fromEulerAnglesYXZ(math.rad(delta.X), math.rad(delta.Y), math.rad(delta.Z))
		local transform = rig.restInverse * turn * rig.rest
		if rig.name == MonsterMotion.HipsBone then
			transform = CFrame.new(rig.restInverse * (pose.hips * entry.height)) * transform
		end
		rig.bone.Transform = transform
	end
	blendIn(entry, now)
end

-- While a clip plays: move the Hips so the lowest foot / toe is back at its rest height (rest = the
-- Bone.CFrame chain, drawn = TransformedWorldCFrame). The clip's own Hips drop is not scaled with
-- the model, so without this a big boss floats in its crouch.
local function groundLock(entry: Tracked, clips: Clips)
	local hips = clips.hips
	if not hips or #clips.feet == 0 then
		return
	end
	local lift = math.huge
	for _, foot in clips.feet do
		local restY = (foot.part.CFrame * foot.rest).Position.Y
		lift = math.min(lift, foot.bone.TransformedWorldCFrame.Position.Y - restY)
	end
	local limit = entry.height * BossClips.GroundLockMaxPortion
	lift = math.clamp(lift, -limit, limit)
	if math.abs(lift) > 0.01 then
		local hipsRest = hips.part.CFrame * hips.rest
		local offset = hipsRest:VectorToObjectSpace(Vector3.new(0, -lift, 0))
		hips.bone.Transform = CFrame.new(offset) * hips.bone.Transform
	end
end

local function step(entry: Tracked, now: number, dt: number)
	-- Always follow the state, even when too far to pose, so nothing is missed on the way back.
	local position = entry.root.Position
	local moved = (position - entry.lastPosition) * Vector3.new(1, 0, 1)
	entry.lastPosition = position
	if moved.Magnitude > 0.001 then
		-- Backing away from its target: the walk plays in reverse instead of moonwalking.
		local ahead = moved.Unit:Dot(entry.root.CFrame.LookVector)
		entry.direction = if ahead < ZoneMonsterConfig.BackwardsDot then -1 else 1
	end
	if dt > 0 then
		entry.speed += (moved.Magnitude / dt - entry.speed) * math.min(1, dt * 10)
	end
	local health = entry.model:GetAttribute(CombatConfig.HealthAttribute)
	if not entry.deathStart and type(health) == "number" and health <= 0 then
		entry.deathStart = now
	end
	local windup = entry.model:GetAttribute(CombatConfig.ActionStateAttribute) == "Windup"
	if windup and not entry.wasWindup then
		entry.attackStart = now
	end
	entry.wasWindup = windup
	local clips = entry.clips
	if clips then
		local tellCount = entry.model:GetAttribute(BossClips.TellAttribute)
		if tellCount ~= clips.lastTell then
			clips.lastTell = tellCount
			local tell = clips.tell
			local seconds = entry.model:GetAttribute(BossClips.TellSecondsAttribute)
			local speed = if type(seconds) == "number" and seconds > 0
				then BossClips.CataclysmTell.HitAt / seconds
				else 1
			if tell and not entry.deathStart and speed <= BossClips.CataclysmTell.MaxSpeed then
				clips.tellSpeed = speed -- played by pose(), which owns the clip / code switches
				clips.tellAt = now
			end
		end
	end
	local roar = entry.model:GetAttribute(ROAR_ATTRIBUTE)
	if roar ~= entry.lastRoar then
		entry.lastRoar = roar
		if not entry.deathStart and roar ~= nil then
			entry.roarStart = now
		end
	end
end

local function pose(entry: Tracked, now: number, dt: number)
	local walking = entry.speed > ZoneMonsterConfig.WalkSpeedThreshold
	local target = if walking then 1 else 0
	entry.walkWeight += math.clamp(target - entry.walkWeight, -1, 1) * math.min(
		1,
		dt * ZoneMonsterConfig.WalkBlendPerSecond
	)
	entry.phase += entry.direction * dt * math.pi * 2 * entry.speed / (ZoneMonsterConfig.StridePerHeight * entry.height)

	local clips = entry.clips
	if clips then
		local tell, walk, roar, death, idle = clips.tell, clips.walk, clips.roar, clips.death, clips.idle
		local mode: Mode = "code"
		local busy = entry.attackStart ~= nil or entry.flinchStart ~= nil
		if clips.tellSpeed and now - clips.tellAt > BossClips.StaleTellSeconds then
			clips.tellSpeed = nil -- too late to land with the hit
		end
		local roarStart = entry.roarStart
		if roarStart and (walking or (entry.attackStart and entry.attackStart > roarStart)) then
			entry.roarStart = nil -- it moves or attacks: the roar is over
			roarStart = nil
		end
		if entry.deathStart then
			mode = if death then "death" else "code"
		elseif tell and (clips.tellSpeed ~= nil or (clips.mode == "tell" and tell.IsPlaying)) then
			mode = "tell"
		elseif roar and roarStart and (clips.mode ~= "roar" or roar.IsPlaying) then
			mode = "roar"
		elseif busy or roarStart then
			mode = "code" -- an attack, a flinch, or a roar with no clip: the code poses
		elseif walking then
			mode = if walk and entry.direction > 0 then "walk" else "code"
		elseif idle then
			mode = "idle"
		end
		if clips.mode == "roar" and mode ~= "roar" and entry.roarStart == roarStart then
			entry.roarStart = nil -- the roar clip ended (or was cut): no code roar after it
		end
		if mode ~= clips.mode then
			snapshot(entry, now) -- the last drawn pose: the new one blends in from it
			for _, clip in { tell, walk, roar, death, idle } do
				if clip and clip.IsPlaying then
					clip:Stop(0)
				end
			end
			clips.mode = mode
			if mode == "roar" and roar then
				roar:Play(0, 1, 1)
			elseif mode == "death" and death then
				death:Play(0, 1, 1)
			elseif mode == "idle" and idle then
				idle:Play(0, 1, 1)
			end
		end
		if mode == "tell" and tell then
			local speed = clips.tellSpeed
			if speed then
				clips.tellSpeed = nil
				if not tell.IsPlaying then
					snapshot(entry, now)
				end
				tell:Play(0, 1, speed)
			end
		elseif mode == "walk" and walk then
			local W = BossClips.HeavyWalk
			local nominal = W.NominalSpeedPerHeight * entry.height * clips.strideScale
			local speed = math.clamp(entry.speed / nominal, W.MinSpeed, W.MaxSpeed)
			if not walk.IsPlaying then
				walk:Play(0, 1, speed)
			else
				walk:AdjustSpeed(speed)
			end
		elseif mode == "death" and death then
			-- not looped: freeze on the last pose instead of snapping back to the rest pose at the end
			if
				death.Length > 0
				and death.Speed > 0
				and death.TimePosition >= death.Length - BossClips.Death.FreezeBeforeEnd
			then
				death:AdjustSpeed(0)
			end
		end
		if mode ~= "code" then
			groundLock(entry, clips) -- the clip owns the bones; only the height is fixed
			blendIn(entry, now)
			remember(entry)
			return
		end
	end

	local result = MonsterMotion.idle(now + entry.seed)
	if entry.walkWeight > 0.001 then
		result = MonsterMotion.blend(result, MonsterMotion.walk(entry.phase), entry.walkWeight)
	end
	local attackStart = entry.attackStart
	if attackStart then
		local u = (now - attackStart) / entry.attackSeconds
		if u >= 1 then
			entry.attackStart = nil
		else
			local edge = ZoneMonsterConfig.AttackBlendPortion
			local weight = math.min(1, u / edge, (1 - u) / edge)
			result = MonsterMotion.blend(result, MonsterMotion.attack(entry.attack, u), weight)
		end
	end
	local roarStart = entry.roarStart
	if roarStart then
		local u = (now - roarStart) / ROAR_SECONDS
		local attackStart = entry.attackStart
		if u >= 1 or entry.deathStart or (attackStart and attackStart > roarStart) then
			entry.roarStart = nil -- a NEW attack or the fall takes over
		else
			result = MonsterMotion.blend(result, MonsterMotion.roar(u), math.min(1, u / 0.12, (1 - u) / 0.12))
		end
	end
	local flinchStart = entry.flinchStart
	if flinchStart then
		local u = (now - flinchStart) / Flinch.Seconds
		if u >= 1 then
			entry.flinchStart = nil
		else
			-- Snaps back fast (first 20%), eases forward again.
			local weight = if u < 0.2 then u / 0.2 else (1 - u) / 0.8
			local r: { [string]: Vector3 } = table.clone(result.r)
			for bone, delta in flinchDeltas do
				if r[bone] then
					r[bone] += delta * weight
				end
			end
			result = { hips = result.hips, r = r }
		end
	end
	local deathStart = entry.deathStart
	if deathStart then
		local slow = entry.model:GetAttribute("DeathSeconds") -- a boss / leader falls slower (Magna 8)
		local seconds = if type(slow) == "number" and slow > 0 then slow else ZoneMonsterConfig.DeathSeconds
		local u = math.min(1, (now - deathStart) / seconds)
		result = MonsterMotion.blend(result, MonsterMotion.death(u), math.min(1, u * 8))
	end
	apply(entry, result, now)
	remember(entry)
end

-- Hit-stop (HitStopTargets, Nir 5.12): while YOUR hit holds this creature, its pose stays and its
-- clocks stop, so a flinch or fall plays in full after the freeze instead of jumping ahead.
local function holdClocks(entry: Tracked, dt: number)
	if entry.attackStart then
		entry.attackStart += dt
	end
	if entry.flinchStart then
		entry.flinchStart += dt
	end
	if entry.deathStart then
		entry.deathStart += dt
	end
	if entry.roarStart then
		entry.roarStart += dt
	end
	if entry.blendStart then
		entry.blendStart += dt
	end
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local touch = UiKit.isTouch()
	local maxDistance = if touch
		then ZoneMonsterConfig.AnimateMaxDistanceTouch
		else ZoneMonsterConfig.AnimateMaxDistance
	local maxCount = if touch then ZoneMonsterConfig.MaxAnimatedTouch else ZoneMonsterConfig.MaxAnimated
	local origin = camera.CFrame.Position
	local now = os.clock()
	local near: { Tracked } = {}
	for model, entry in tracked do
		if model.Parent == nil or entry.root.Parent == nil then
			tracked[model] = nil
			if model.Parent ~= nil then
				track(model) -- its parts streamed out and back in: collect the bones again
			end
			continue
		end
		if HitStopTargets.isFrozen(model) then
			holdClocks(entry, dt)
			continue
		end
		step(entry, now, dt)
		entry.distance = (entry.root.Position - origin).Magnitude
		if entry.distance <= maxDistance then
			if entry.deathStart then
				pose(entry, now, dt) -- a fall is never skipped by the count cap
			else
				table.insert(near, entry)
			end
		end
	end
	if #near > maxCount then
		table.sort(near, function(a, b): boolean
			return a.distance < b.distance
		end)
	end
	local posed: { [Tracked]: boolean } = {}
	for index = 1, math.min(#near, maxCount) do
		pose(near[index], now, dt)
		posed[near[index]] = true
	end
	-- Not posed this frame (too far, or past the cap): a looping clip stops and the pose holds, as the
	-- code pose always did (the Animator would keep working on monsters nobody looks at).
	for _, entry in tracked do
		local clips = entry.clips
		if clips and not posed[entry] and not entry.deathStart and (clips.mode == "idle" or clips.mode == "walk") then
			for _, clip in { clips.idle, clips.walk } do
				if clip and clip.IsPlaying then
					clip:Stop(0)
				end
			end
			clips.mode = "code"
		end
	end
end

function ZoneMonsterAnimator.start()
	for _, instance in CollectionService:GetTagged(ZoneMonsterConfig.Tag) do
		if instance:IsA("Model") then
			track(instance)
		end
	end
	CollectionService:GetInstanceAddedSignal(ZoneMonsterConfig.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			track(instance)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(ZoneMonsterConfig.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			tracked[instance] = nil
		end
	end)
	-- Magna 7: a blow on a living zone monster makes it flinch (burns and wall ticks do not).
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" or payload.lingering then
			return
		end
		local target = payload.target
		local entry = if typeof(target) == "Instance" and target:IsA("Model") then tracked[target] else nil
		if entry and not entry.deathStart and type(payload.health) == "number" and payload.health > 0 then
			entry.flinchStart = os.clock()
		end
	end)
	-- PreSimulation runs after the Animator's step: a clip can't overwrite what is written here
	RunService.PreSimulation:Connect(update)
end

return ZoneMonsterAnimator

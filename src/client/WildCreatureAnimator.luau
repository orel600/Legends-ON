--!strict
-- Wild creatures (client, Secre 5): poses the bones of the free CC0 wild models (Thornfang wolf,
-- Bog Toad, Rot Crawler, Rot Sprout) every frame from code (shared WildMotion), so they trot, hop
-- and wobble instead of sliding around as statues. Cosmetic only: the hit box, the moves and the
-- timing all stay the server's. What it plays comes from what the server already replicates:
--   moving / turning -> the creature root's own movement and facing
--   attack           -> the ActionState attribute turning "Windup" (timed so the blow lands with the hit)
--   flinch           -> a CombatEvent "Hit" on it while alive
--   death            -> the Health attribute reaching 0 (a model attribute DeathSeconds slows the fall)
--   war cry          -> the boss roar attribute changing (a pack leader's cry: the wolf howls)
-- The server tags these creatures WildMotionConfig.Tag (WildService). Budget as ZoneMonsterAnimator:
-- only the nearest few are posed, the far ones every other frame.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local KillJuiceConfig = require(ReplicatedStorage.Shared.Config.KillJuiceConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local BossFightConfig = require(ReplicatedStorage.Shared.Config.BossFightConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local WildMotion = require(ReplicatedStorage.Shared.WildMotion)
local WildMotionConfig = require(ReplicatedStorage.Shared.Config.WildMotionConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiKit = require(script.Parent.UiKit)
local HitStopTargets = require(script.Parent.HitStopTargets)

type Tracked = {
	model: Model,
	root: BasePart,
	rig: WildMotion.Rig,
	bones: { [string]: Bone },
	config: { [string]: any },
	attackSeconds: number,
	seed: number,
	side: number,
	lastPosition: Vector3,
	speed: number, -- units / s, smoothed
	moving: number,
	phase: number,
	beat: number, -- 0..1 wing-beat cycle (birds)
	direction: number, -- 1 forwards, -1 backing off
	yaw: number, -- the root's facing (degrees)
	bodyYaw: number, -- where the body points (trails the root)
	turn: number, -- degrees / s, smoothed
	wasWindup: boolean,
	attackStart: number?,
	flinchStart: number?,
	deathStart: number?,
	deathDrop: number?, -- units to the ground by the end of the fall (birds; measured once)
	dropMeasured: boolean,
	roarStart: number?,
	lastRoar: any,
	settled: boolean, -- the fall is over: its last pose stays
	distance: number,
	frame: number,
}

local WildCreatureAnimator = {}

local ROAR_ATTRIBUTE: string = WildEliteConfig.Boss.Visual.RoarAttribute
local ROAR_SECONDS = BossFightConfig.RoarSeconds
local FLINCH_SECONDS = KillJuiceConfig.Flinch.Seconds

local tracked: { [Model]: Tracked } = {}
local pending: { [Model]: boolean } = {}
local frameCount = 0

local function yawOf(cframe: CFrame): number
	local look = cframe.LookVector
	return math.deg(math.atan2(-look.X, -look.Z))
end

local function wrap(degrees: number): number
	return (degrees + 180) % 360 - 180
end

-- Every bone of the visual, at rest, in the creature root's frame. nil = still streaming in.
local function collect(visual: Instance, root: BasePart): (WildMotion.Rig?, { [string]: Bone }?)
	local toModel = root.CFrame:Inverse()
	local all: { WildMotion.RestBone } = {}
	local names: { [string]: boolean } = {}
	local bones: { [string]: Bone } = {}
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") then
			local parent = descendant.Parent
			-- WorldCFrame is the rest pose (it leaves Transform out)
			local rest = toModel * descendant.WorldCFrame
			table.insert(all, {
				name = descendant.Name,
				parent = if parent and parent:IsA("Bone") then parent.Name else nil,
				rot = rest.Rotation,
				pos = rest.Position,
			})
			names[descendant.Name] = true
			bones[descendant.Name] = descendant
		end
	end
	local kind = WildMotion.kindOf(names)
	if not kind then
		return nil, nil
	end
	local rig = WildMotion.build(kind, all)
	return rig, if rig then bones else nil
end

local function track(model: Model)
	if tracked[model] or pending[model] then
		return
	end
	pending[model] = true
	task.spawn(function()
		-- No give-up: a creature streamed out for a while keeps waiting until it is back or gone.
		local visual, root
		while model.Parent ~= nil and CollectionService:HasTag(model, WildMotionConfig.Tag) do
			visual = model:FindFirstChild(ModelSwapConfig.VisualName)
			root = model:FindFirstChild("HumanoidRootPart")
			if visual and root then
				break
			end
			task.wait(1)
		end
		pending[model] = nil
		if not visual or not root or not root:IsA("BasePart") or model.Parent == nil then
			return
		end
		local rig, bones = collect(visual, root)
		local tries = 0
		while not rig and tries < WildMotionConfig.BoneWaitTries and model.Parent ~= nil do
			tries += 1
			task.wait(WildMotionConfig.BoneWaitSeconds)
			rig, bones = collect(visual, root)
		end
		if not rig or not bones then
			if model.Parent ~= nil then
				warn(`WildCreatureAnimator: {model.Name} has no known skeleton; it stays still`)
			end
			return
		end
		local typeId = model:GetAttribute("Creature")
		local types = WaveConfig.CreatureTypes :: { [string]: { AttackWindup: number? } }
		local def = if type(typeId) == "string" then types[typeId] else nil
		local windup = (if def then def.AttackWindup else nil) or WildMotionConfig.DefaultWindupSeconds
		local yaw = yawOf(root.CFrame)
		tracked[model] = {
			model = model,
			root = root,
			rig = rig,
			bones = bones,
			config = WildMotion.config(rig.kind),
			attackSeconds = WildMotion.attackSeconds(rig.kind, windup),
			seed = math.random() * 100,
			side = if math.random() < 0.5 then -1 else 1,
			lastPosition = root.Position,
			speed = 0,
			moving = 0,
			phase = math.random(),
			beat = math.random(),
			direction = 1,
			yaw = yaw,
			bodyYaw = yaw,
			turn = 0,
			wasWindup = false,
			attackStart = nil,
			flinchStart = nil,
			-- already dead when (re)tracked (streamed back in): lie still, no second fall
			deathStart = if (tonumber(model:GetAttribute(CombatConfig.HealthAttribute)) or 1) <= 0
				then os.clock() - 60
				else nil,
			roarStart = nil,
			deathDrop = nil,
			dropMeasured = false,
			lastRoar = model:GetAttribute(ROAR_ATTRIBUTE), -- no cry for one that already cried
			settled = false,
			distance = math.huge,
			frame = math.random(0, 5),
		}
	end)
end

-- Follows the creature every frame (cheap), posed or not, so nothing is missed on the way back.
local function step(entry: Tracked, now: number, dt: number)
	local root = entry.root
	local position = root.Position
	local moved = (position - entry.lastPosition) * Vector3.new(1, 0, 1)
	entry.lastPosition = position
	if dt <= 0 then
		return
	end
	local unitSpeed = moved.Magnitude / dt / entry.rig.unit
	if moved.Magnitude > 1e-3 then
		local ahead = moved.Unit:Dot(root.CFrame.LookVector)
		entry.direction = if ahead < -0.4 then -1 else 1
	end
	entry.speed += (unitSpeed - entry.speed) * math.min(1, dt * 10)
	local target = if entry.speed > WildMotionConfig.MovingSpeed then 1 else 0
	entry.moving += math.clamp(target - entry.moving, -1, 1) * math.min(1, dt * WildMotionConfig.MovingBlendPerSecond)
	if entry.speed > 1e-3 then
		local stride = WildMotion.stride(entry.config, entry.speed)
		entry.phase = (entry.phase + entry.direction * dt * entry.speed / stride) % 1
	end

	local flapHz = entry.config.FlapHz
	if flapHz then -- a running beat: a changing rate never makes the wings jump
		local hz = flapHz + (entry.config.FlapHzMoving - flapHz) * entry.moving
		entry.beat = (entry.beat + dt * hz) % 1
	end

	-- Turning: the body trails the root and catches up.
	local yaw = yawOf(root.CFrame)
	local turned = wrap(yaw - entry.yaw)
	entry.yaw = yaw
	entry.turn += (turned / dt - entry.turn) * math.min(1, dt * 8)
	entry.bodyYaw += wrap(yaw - entry.bodyYaw) * math.min(1, dt * WildMotionConfig.TurnFollowPerSecond)
	local lag = wrap(entry.bodyYaw - yaw)
	if math.abs(lag) > WildMotionConfig.TurnLagMax then
		entry.bodyYaw = yaw + math.sign(lag) * WildMotionConfig.TurnLagMax
	end

	local model = entry.model
	local health = model:GetAttribute(CombatConfig.HealthAttribute)
	if not entry.deathStart and type(health) == "number" and health <= 0 then
		entry.deathStart = now
	end
	local windup = model:GetAttribute(CombatConfig.ActionStateAttribute) == "Windup"
	if windup and not entry.wasWindup and not entry.deathStart then
		entry.attackStart = now
	end
	entry.wasWindup = windup
	local roar = model:GetAttribute(ROAR_ATTRIBUTE)
	if roar ~= entry.lastRoar then
		entry.lastRoar = roar
		if not entry.deathStart and roar ~= nil then
			entry.roarStart = now
		end
	end
end

local function progress(start: number?, seconds: number, now: number): number?
	if not start then
		return nil
	end
	local u = (now - start) / seconds
	return if u < 1 then u else nil
end

-- A flyer hovers wherever the server holds it (Asta 4.12: 3.5 to 10 studs up), so a fixed fall
-- either hangs in the air or sinks into the ground. Once, when it dies: solve the final fallen pose
-- without a drop, find its lowest bone, and fall exactly that far down to the ground below.
local function measureDrop(entry: Tracked, state: WildMotion.State): number?
	local gap = entry.config.DeathGroundGap
	if type(gap) ~= "number" then
		return nil
	end
	local final = table.clone(state)
	final.death = 1
	final.drop = 0
	local _, posOf = WildMotion.solve(entry.rig, WildMotion.pose(entry.rig, final))
	local frame = entry.root.CFrame
	local lowest = math.huge
	for _, position in posOf do
		lowest = math.min(lowest, (frame * position).Y)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { entry.model }
	local creatures = workspace:FindFirstChild("Creatures")
	if creatures then
		table.insert(ignore, creatures)
	end
	for _, player in Players:GetPlayers() do -- it falls to the ground, not onto a player's head
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local origin = entry.root.Position
	local hit = workspace:Raycast(origin, Vector3.new(0, -80, 0), params)
	if not hit or lowest == math.huge then
		return nil
	end
	return math.max(0, lowest - (hit.Position.Y + gap)) / entry.rig.unit
end

local function pose(entry: Tracked, now: number)
	local deathSeconds = WildMotionConfig.DeathSeconds
	local slow = entry.model:GetAttribute("DeathSeconds") -- a pack leader / boss falls slower
	if type(slow) == "number" and slow > 0 then
		deathSeconds = slow
	end
	local death: number? = nil
	if entry.deathStart then
		death = math.min(1, (now - entry.deathStart) / deathSeconds)
	end
	local attack = progress(entry.attackStart, entry.attackSeconds, now)
	if not attack then
		entry.attackStart = nil
	end
	local flinch = progress(entry.flinchStart, FLINCH_SECONDS, now)
	if not flinch then
		entry.flinchStart = nil
	end
	local roar = progress(entry.roarStart, ROAR_SECONDS, now)
	if not roar or death or (entry.attackStart and entry.roarStart and entry.attackStart > entry.roarStart) then
		entry.roarStart = nil -- a NEW attack or the fall takes over
		roar = nil
	end
	local state: WildMotion.State = {
		t = now + entry.seed,
		phase = entry.phase,
		speed = entry.speed,
		moving = if death then 0 else entry.moving,
		turn = entry.turn,
		lag = wrap(entry.bodyYaw - entry.yaw),
		attack = if death then nil else attack,
		flinch = if death then nil else flinch,
		death = death,
		roar = roar,
		side = entry.side,
		beat = entry.beat,
	}
	if death and not entry.dropMeasured then
		entry.dropMeasured = true
		entry.deathDrop = measureDrop(entry, state)
	end
	state.drop = entry.deathDrop
	local transforms = WildMotion.solve(entry.rig, WildMotion.pose(entry.rig, state))
	for name, transform in transforms do
		local bone = entry.bones[name]
		if bone then
			bone.Transform = transform
		end
	end
	if death and death >= 1 then
		entry.settled = true
	end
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
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	frameCount += 1
	debug.profilebegin("WildCreatureAnimator") -- MicroProfiler label for the fps check
	local touch = UiKit.isTouch()
	local maxDistance = if touch then WildMotionConfig.AnimateMaxDistanceTouch else WildMotionConfig.AnimateMaxDistance
	local maxCount = if touch then WildMotionConfig.MaxAnimatedTouch else WildMotionConfig.MaxAnimated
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
		if entry.settled then
			continue
		end
		step(entry, now, dt)
		entry.distance = (entry.root.Position - origin).Magnitude
		if entry.distance <= maxDistance then
			if entry.deathStart then
				pcall(pose, entry, now) -- a fall is never skipped by the cap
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
	for index = 1, math.min(#near, maxCount) do
		local entry = near[index]
		local every = if entry.distance <= WildMotionConfig.FullRateDistance
			then 1
			elseif entry.distance <= WildMotionConfig.HalfRateDistance then 2
			else 3
		if (frameCount + entry.frame) % every == 0 then
			local ok, err = pcall(pose, entry, now)
			if not ok then
				tracked[entry.model] = nil -- one bad rig never stops the others (or the profiler label)
				warn(`WildCreatureAnimator: {entry.model.Name}: {err}`)
			end
		end
	end
	debug.profileend()
end

function WildCreatureAnimator.start()
	local tag = WildMotionConfig.Tag
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("Model") then
			track(instance)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			track(instance)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			tracked[instance] = nil
		end
	end)
	-- A blow on a living wild creature makes it flinch (burns and wall ticks do not).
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
	RunService.RenderStepped:Connect(update)
end

return WildCreatureAnimator

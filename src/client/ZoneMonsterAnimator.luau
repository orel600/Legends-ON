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

type BoneRig = { bone: Bone, name: string, rest: CFrame, restInverse: CFrame, at: Vector3, fix: Vector3 }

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
}

local ZoneMonsterAnimator = {}

local Flinch = KillJuiceConfig.Flinch
local ROAR_ATTRIBUTE: string = WildEliteConfig.Boss.Visual.RoarAttribute
local ROAR_SECONDS = BossFightConfig.RoarSeconds
local flinchDeltas = MonsterMotion.flinch(Flinch)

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

local function track(model: Model)
	if tracked[model] or pending[model] then
		return
	end
	pending[model] = true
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
			lastRoar = model:GetAttribute(ROAR_ATTRIBUTE), -- no roar for one that already roared
			distance = math.huge,
			direction = 1,
		}
	end)
end

local function apply(entry: Tracked, pose: MonsterMotion.Pose)
	for _, rig in entry.bones do
		local delta = pose.r[rig.name] + rig.fix
		local turn = CFrame.fromEulerAnglesYXZ(math.rad(delta.X), math.rad(delta.Y), math.rad(delta.Z))
		local transform = rig.restInverse * turn * rig.rest
		if rig.name == MonsterMotion.HipsBone then
			transform = CFrame.new(rig.restInverse * (pose.hips * entry.height)) * transform
		end
		rig.bone.Transform = transform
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
	apply(entry, result)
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
	for index = 1, math.min(#near, maxCount) do
		pose(near[index], now, dt)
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
	RunService.RenderStepped:Connect(update)
end

return ZoneMonsterAnimator

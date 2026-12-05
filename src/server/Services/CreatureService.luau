--!strict
-- Creatures: spawning, a generic AI on the combat core, and the role rules. One decision loop for
-- all creatures (WaveConfig.Ai.TickSeconds) plus one movement loop for flyers; never one loop each.
--   Ground roles have a Humanoid and chase with PathfindingService (jumps included) or straight
--   MoveTo when the target is close, level and visible. Root parts are server-owned.
--   Flyers are anchored and flown by the server at HoverHeight, diving to attack.
--   Attacks go through AttackService.tryStartAction (same server pipeline as players).
--   Role rules: Spitter keeps distance + lock-on shot; Charger telegraphs then charges; SwarmBiter
--   spreads around the target; Splitter splits on death; Armored blocks most damage until a charged
--   hit breaks it; Buffer shields creatures near it; Elite blocks from the front unless lifted;
--   Grabber holds a player and hurts them per second.

local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local Creatures = require(ReplicatedStorage.Shared.Creatures)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local ActionState = require(script.Parent.ActionState)
local ArenaService = require(script.Parent.ArenaService)
local CreatureDressing = require(script.Parent.CreatureDressing)
local AttackService = require(script.Parent.AttackService)
local CombatLog = require(script.Parent.CombatLog)
local CoopService = require(script.Parent.CoopService)
local GrabService = require(script.Parent.GrabService)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local ModelSwap = require(script.Parent.ModelSwap)
local MovementService = require(script.Parent.MovementService)
local SmokeService = require(script.Parent.SmokeService)
local StatusService = require(script.Parent.StatusService)
local KitService = require(script.Parent.KitService)
local Perf = require(script.Parent.Perf)
local QueryParams = require(script.Parent.QueryParams)
local RingLimit = require(script.Parent.RingLimit)
local Remotes = require(script.Parent.Remotes)

type CreatureType = WaveConfig.CreatureType
type Combatant = HealthService.Combatant

type PathState = {
	path: Path, -- the path whose waypoints are being walked (walkPath, or jumpPath as the fallback)
	walkPath: Path?, -- AgentCanJump = false: tried first when Ai.PathPreferWalk is on
	jumpPath: Path, -- AgentCanJump = true
	waypoints: { PathWaypoint },
	index: number,
	goal: Vector3,
	computedAt: number,
	computing: boolean,
	failLogged: boolean, -- one "path failed" line per creature path (QA)
	-- path timing log (Debug.LogPathTypes)
	replans: number, -- computes on this path object
	reason: string, -- why the running compute was started
	waypointAt: number, -- os.clock() when the current waypoint became the goal
}

export type Creature = {
	model: Model,
	typeId: string,
	def: CreatureType,
	root: BasePart,
	humanoid: Humanoid?,
	attackId: string,
	leapId: string?,
	chargeId: string?, -- a non-Charger's charge (W10 phase 3)
	rangedId: string?, -- a ranged poke (W10), def.Ranged
	leapOpen: boolean, -- Phases: closed until a phase opens it
	chargeOpen: boolean,
	phase: number, -- index into def.Phases of the last phase entered (0 = none yet)
	phasePauseUntil: number, -- os.clock(): the phase-change pause (no action, tell lit)
	waitUntil: number, -- W9: waits on its spot until a target is in leap range, or until this (os.clock)
	wave: number,
	runId: number,
	room: number, -- the creature's leash: it only targets players in this room
	spawnPosition: Vector3,
	progressPosition: Vector3, -- for the stuck check
	progressAt: number,
	leashedUntil: number?, -- os.clock(): walking home after the leash, no new target until then
	returningSince: number?, -- open world (WaveConfig.LeashReturn): os.clock() the run home started; nil = not returning
	returnProgressAt: number?, -- os.clock() of the last real progress on the way home
	returnProgressPosition: Vector3?,
	evadeShownAt: number?, -- os.clock() of the last "Evade" sent for it
	provoker: Model?, -- wild only: the player who last hurt it (may stand outside the camp box)
	provokedUntil: number?,
	target: Model?,
	pathState: PathState?,
	pathProgressAt: number, -- os.clock() of the last waypoint reached (or path start); replans keep it
	backoffUntil: number, -- os.clock(): backing off a waypoint stall until then
	backoffPoint: Vector3?,
	stallSpot: Vector3?, -- where the last waypoint stall backed off from (loop guard); nil once well away
	guardHandover: boolean, -- the loop guard started the stuck rule early (no early despawn then)
	stallHandedOver: boolean, -- the loop guard already handed this stallSpot to the stuck rule once
	swarmAngle: number,
	flyGoal: Vector3?,
	wasDiving: boolean, -- flyers: was in the dive windup last frame
	lowUntil: number, -- flyers: stays low (no movement) until this os.clock() after a dive
	diveSpot: Vector3?, -- flyers: the dive's goal, LOCKED at windup start (QUINN: a homing dive can't be dodged)
	diveTarget: Model?, -- who the current dive / ground gap-close is against (one per target)
	chaseTarget: Model?, -- the target its chase slot belongs to (nil = holds no slot)
	chaseSlot: number?, -- 1..ChaseInnerSlots on the inner ring, or 0 = waiting on the outer ring
	chaseAngle: number, -- that slot's angle, or where it is circling while it waits
	chaseHolding: boolean, -- inside the ring: standing still until the target passes ring + band
	armorBroken: boolean,
	dotCarry: number,
	alive: boolean,
	unreachableSince: number?, -- os.clock() when its target became unreachable (above / below it); nil = reachable
	repathed: boolean, -- the unreachable re-path was already tried this time
}

type DiedCallback = (creature: Creature) -> ()

local Ai = WaveConfig.Ai
local diveBlocked: (Creature, Model) -> boolean -- flyer dive queue (below)
local endDive: (Creature) -> ()
local summon: (Creature, string, { number }) -> () -- phase summon (below)
local FLYER_ROOM_MARGIN = 4 -- studs a flyer keeps from its room's walls and barrier top
local Limits = WaveConfig.Limits
local LeashReturn = WaveConfig.LeashReturn

local CreatureService = {}

-- The workspace folder every live creature sits in. Other services watch it (ZoneMonsterService), so
-- the name lives here, beside the code that creates it, and is written down nowhere else. It is NOT
-- ModelSwapConfig.CreaturesFolder: that one names the TEMPLATE folder inside ServerStorage.Models.
CreatureService.FOLDER_NAME = "Creatures"

local creatures: { [Model]: Creature } = {} -- every creature model still in the world (alive or corpse)
local diedCallbacks: { DiedCallback } = {}
local returnedHomeCallbacks: { (model: Model) -> () } = {} -- open-world leash: home again at full health
local folder: Folder? = nil
local frozen = false

-- A flyer's hover height above the surface, never above Ai.MaxHoverHeight (inside the tank hook range).
local function hoverHeight(def: CreatureType): number
	return math.min(def.HoverHeight or 0, Ai.MaxHoverHeight)
end

local function walkSpeed(scale: number): number
	return StarterPlayer.CharacterWalkSpeed * scale
end

-- A spawn group may set its own speed (MoveSpeedScaleByPlayers): kept on the model as "SpeedScale".
local function speedScale(model: Model, def: WaveConfig.CreatureType): number
	local override = model:GetAttribute("SpeedScale")
	return if type(override) == "number" then override else def.MoveSpeedScale
end

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Greybox body: the root IS the body box; a head ball is welded on top-front.
local function build(typeId: string, def: CreatureType, position: Vector3, flyer: boolean): (Model, BasePart, Humanoid?)
	local model = Instance.new("Model")
	model.Name = typeId
	local root = newPart("HumanoidRootPart", def.BodySize, def.Color, model)
	root.CFrame = CFrame.new(position + Vector3.new(0, def.BodySize.Y / 2, 0))
	root.Anchored = flyer
	local head = newPart("Head", Vector3.one * def.HeadSize, def.Color:Lerp(Color3.new(0, 0, 0), 0.3), model)
	head.Shape = Enum.PartType.Ball
	head.CanCollide = false
	head.Massless = true
	head.CFrame = root.CFrame * CFrame.new(0, def.BodySize.Y / 2, -def.BodySize.Z / 2 + def.HeadSize / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = head
	model.PrimaryPart = root
	root.CollisionGroup = CombatConfig.CollisionGroups.Creatures
	head.CollisionGroup = CombatConfig.CollisionGroups.Creatures

	local humanoid: Humanoid? = nil
	if not flyer then
		local h = Instance.new("Humanoid")
		h.RigType = Enum.HumanoidRigType.R15 -- R15: HipHeight works with a single root part
		h.HipHeight = 0.2
		h.WalkSpeed = walkSpeed(def.MoveSpeedScale) -- spawn() applies a group override
		h.UseJumpPower = false
		h.JumpHeight = Ai.JumpHeight
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.BreakJointsOnDeath = false
		h.RequiresNeck = false
		h.Parent = model
		humanoid = h
	end

	model:SetAttribute("Creature", typeId)
	if not def.CanBeGrabbed then
		model:SetAttribute(CombatConfig.CannotBeGrabbedAttribute, true)
		model:SetAttribute(CombatConfig.CannotBeLiftedAttribute, true) -- no grab means no launcher either
	end
	-- Two separate immunities (tuning-v1 §0): stagger is a short stumble, knockdown is lying down.
	if not def.CanBeStaggered then
		model:SetAttribute("CannotBeStaggered", true) -- StatusService: no "Staggered"
	end
	if not def.CanBeKnockedDown then
		model:SetAttribute(CombatConfig.CannotBeKnockedDownAttribute, true)
	end
	return model, root, humanoid
end

-- True when one of the type's phases opens `flag` (then it starts closed).
local function phaseOpens(def: CreatureType, flag: string): boolean
	local phases = def.Phases
	if not phases then
		return false
	end
	for _, phase in phases do
		if (phase :: any)[flag] then
			return true
		end
	end
	return false
end

-- Spawns one creature standing on `groundPosition` (flyers at their hover height above it).
function CreatureService.spawn(
	typeId: string,
	groundPosition: Vector3,
	wave: number,
	runId: number,
	healthScale: number,
	room: number,
	speedOverride: number? -- the spawn group's MoveSpeedScaleByPlayers entry, if any
): Model?
	local def = WaveConfig.CreatureTypes[typeId]
	local parent = folder
	if not def or not parent then
		warn(`CreatureService: unknown creature type "{typeId}"`)
		return nil
	end
	-- Asta 4.12 (PR 237): a helper spawned just outside its open-world area (boss at the edge of its
	-- lair) could never get home and looped "left room" ~8x a second. Its spawn point is pulled inside.
	if room > ArenaService.ROOM_COUNT and ArenaService.hasRegion(room) then
		groundPosition = ArenaService.clampInsideRegion(room, groundPosition, 4)
	end
	local flyer = def.Role == "Flyer"
	local position = if flyer then groundPosition + Vector3.yAxis * hoverHeight(def) else groundPosition
	local model, root, humanoid = build(typeId, def, position, flyer)
	model:SetAttribute("Wave", wave)
	model:SetAttribute("RunId", runId)
	model:SetAttribute("Room", room)
	if speedOverride then
		model:SetAttribute("SpeedScale", speedOverride)
		if humanoid then
			humanoid.WalkSpeed = walkSpeed(speedOverride)
		end
	end
	model.Parent = parent
	if not root.Anchored then
		root:SetNetworkOwner(nil) -- server owns creature physics
	end
	local hasModel = ModelSwap.applyCreature(model, typeId, def.Role, root) -- real model if the place has one
	CreatureDressing.apply(model, typeId, root, def.BodySize, hasModel) -- look-only pieces (horns, crowns...)

	local creature: Creature = {
		model = model,
		typeId = typeId,
		def = def,
		root = root,
		humanoid = humanoid,
		attackId = Creatures.attackId(typeId),
		leapId = if def.Leap then Creatures.leapId(typeId) else nil,
		chargeId = if def.Charge then Creatures.chargeId(typeId) else nil,
		rangedId = if def.Ranged then Creatures.rangedId(typeId) else nil,
		leapOpen = not phaseOpens(def, "EnableLeap"),
		chargeOpen = not phaseOpens(def, "EnableCharge"),
		phase = 0,
		phasePauseUntil = 0,
		waitUntil = os.clock() + (if def.Leap then def.Leap.WaitSeconds else 0),
		wave = wave,
		runId = runId,
		room = room,
		spawnPosition = position,
		progressPosition = position,
		progressAt = os.clock(),
		target = nil,
		pathState = nil,
		pathProgressAt = os.clock(),
		backoffUntil = 0,
		backoffPoint = nil,
		stallSpot = nil,
		guardHandover = false,
		stallHandedOver = false,
		swarmAngle = math.random() * math.pi * 2,
		flyGoal = nil,
		armorBroken = false,
		dotCarry = 0,
		unreachableSince = nil,
		repathed = false,
		wasDiving = false,
		lowUntil = 0,
		diveSpot = nil,
		diveTarget = nil,
		chaseTarget = nil,
		chaseSlot = nil,
		chaseAngle = 0,
		chaseHolding = false,
		alive = true,
	}
	creatures[model] = creature
	HealthService.register(model, math.max(1, math.round(def.MaxHealth * healthScale)), nil, "Creatures")
	if humanoid then
		humanoid.Died:Connect(function()
			HealthService.kill(model, nil)
		end)
	end
	return model
end

-- Moves a creature's home (where it walks back to when it has no target; its leash centre). Used by
-- WildPackService to let an idle pack roam its camp. Ground point, like spawn()'s.
function CreatureService.setHome(model: Model, groundPosition: Vector3)
	local creature = creatures[model]
	if not creature or not creature.alive then
		return
	end
	creature.spawnPosition = if creature.def.Role == "Flyer"
		then groundPosition + Vector3.yAxis * hoverHeight(creature.def)
		else groundPosition
end

-- Is this creature chasing or fighting someone right now?
function CreatureService.hasTarget(model: Model): boolean
	local creature = creatures[model]
	return creature ~= nil and creature.alive and creature.target ~= nil
end

-- Living creatures, optionally only those of one run / wave. Open-world creatures (negative runId,
-- WildService) only count when their runId is asked for, so they never fill an arena wave's cap.
function CreatureService.aliveCount(runId: number?, wave: number?): number
	local count = 0
	for _, creature in creatures do
		local runMatches = if runId == nil then creature.runId >= 0 else creature.runId == runId
		if creature.alive and runMatches and (wave == nil or creature.wave == wave) then
			count += 1
		end
	end
	return count
end

-- True while a living Boss-role creature belongs to this run's wave (boss-wave-timeout rule).
function CreatureService.bossAlive(runId: number, wave: number): boolean
	for _, creature in creatures do
		if creature.alive and creature.runId == runId and creature.wave == wave and creature.def.Role == "Boss" then
			return true
		end
	end
	return false
end

-- Removes every arena run creature (alive or corpse) right away. Open-world creatures (negative
-- runId: camps, packs, elites, Gnarlhorn, the world boss) are never touched (audit 2.12 #1).
function CreatureService.clearAll()
	for model, creature in creatures do
		if creature.runId >= 0 then
			-- Dead like despawn() makes it, or its chase slot reads as held by a living creature for
			-- ever (QUINN 3.12: after /dbg killall, nine melee creatures waited and none attacked).
			creature.alive = false
			creatures[model] = nil
			model:Destroy()
		end
	end
end

function CreatureService.setFrozen(on: boolean)
	frozen = on
	if on then
		for _, creature in creatures do
			if creature.humanoid then
				creature.humanoid:MoveTo(creature.root.Position)
			end
		end
	else
		-- the frozen time is not a waypoint stall (QUINN: 1 in 3 unfreezes backed off)
		local now = os.clock()
		for _, creature in creatures do
			creature.pathProgressAt = now
			creature.backoffPoint = nil
		end
	end
end

-- Studio "/dbg models": put real models on (or take them off) every living creature.
function CreatureService.refreshModels()
	for model, creature in creatures do
		if creature.alive then
			ModelSwap.removeCreature(model)
			ModelSwap.applyCreature(model, creature.typeId, creature.def.Role, creature.root)
		end
	end
end

function CreatureService.isFrozen(): boolean
	return frozen
end

function CreatureService.onCreatureDied(callback: DiedCallback)
	table.insert(diedCallbacks, callback)
end

-- Every living creature (stage 3 abilities tick over these).
function CreatureService.forEachAlive(callback: (Creature) -> ())
	for _, creature in creatures do
		if creature.alive then
			callback(creature)
		end
	end
end

-- Stage 3 twins: when a creature with a PartnerGroup dies, the living ones of the same group, run and
-- wave Enrage once: a tell (pause), then a faster walk and harder, faster swings.
local function enragePartners(dead: Creature)
	local group = dead.def.PartnerGroup
	if not group then
		return
	end
	for model, other in creatures do
		local enrage = other.def.Enrage
		if
			other.alive
			and other ~= dead
			and other.def.PartnerGroup == group
			and other.runId == dead.runId
			and other.wave == dead.wave
			and enrage
			and not model:GetAttribute("Enraged")
		then
			model:SetAttribute("Enraged", true)
			model:SetAttribute("SpeedScale", speedScale(model, other.def) * enrage.SpeedScale)
			other.attackId = Creatures.enrageAttackId(other.typeId)
			other.leapOpen = true
			other.chargeOpen = true
			other.phasePauseUntil = os.clock() + enrage.PauseSeconds
			Remotes.fireAll("CombatEvent", "CreatureTell", { model = model, seconds = enrage.PauseSeconds })
			print(`[Wave] {other.typeId} enraged ({dead.typeId} died)`)
		end
	end
end

-- ── targeting and movement ─────────────────────────────────────────────

local function validTarget(model: Model?): boolean
	if not model or model.Parent == nil then
		return false
	end
	local combatant = HealthService.get(model)
	return combatant ~= nil and combatant.alive and not combatant.downed and combatant.player ~= nil
end

-- Asta 6 (first-minute phone test 2.12): a whole 5-wolf pack jumped a Lv1 hero on the tutorial's
-- "defeat a creature" step (120 -> 1 HP in ~20 s). A newcomer out in the open world is chased by at
-- most Tutorial.NewcomerMaxAttackers creatures at once; the rest of the pack waits its turn.
-- Same newcomer rule as TutorialRewardService.isNewcomer (read from attributes: no require cycle).
local Tutorial = UiConfig.Tutorial
local function newcomerCrowded(creature: Creature, player: Player, character: Model, at: Vector3): boolean
	local step = player:GetAttribute("TutorialStep")
	local level = player:GetAttribute("Level")
	if type(step) ~= "number" or step >= Tutorial.DoneStep then
		return false
	end
	if type(level) == "number" and level > Tutorial.NewcomerMaxLevel then
		return false
	end
	if ArenaService.isInArena(at, Limits.FallDepth) then
		return false
	end
	local count = 0
	for _, other in creatures do
		if other ~= creature and other.alive and other.target == character then
			count += 1
		end
	end
	return count >= Tutorial.NewcomerMaxAttackers
end

-- Nearest living, standing player within AggroRange and inside the creature's room (keeps the
-- current target unless another is much closer). Creatures never follow players into another room.
local function selectTarget(creature: Creature): Model?
	local position = creature.root.Position
	local best: Model? = nil
	local bestDistance = creature.def.AggroRange
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then getRoot(character) else nil
		if
			character
			and root
			and validTarget(character)
			and ArenaService.isInRoom(creature.room, root.Position, Limits.FallDepth)
			and SmokeService.canTarget(character, position, root.Position)
		then
			local distance = (root.Position - position).Magnitude
			if
				distance < bestDistance
				and (creature.target == character or not newcomerCrowded(creature, player, character, root.Position))
			then
				best, bestDistance = character, distance
			end
		end
	end
	-- Wild camps: whoever just hurt it from outside the camp box (an archer, a mage) is answered too,
	-- within ProvokeReach of its spawn, so a camp can't be shot down risk-free from the edge.
	local provoker = creature.provoker
	if not best and provoker and os.clock() < (creature.provokedUntil or 0) and validTarget(provoker) then
		local provokerRoot = getRoot(provoker)
		if
			provokerRoot
			and (provokerRoot.Position - creature.spawnPosition).Magnitude <= WildConfig.ProvokeReach
			and SmokeService.canTarget(provoker, position, provokerRoot.Position)
		then
			-- the newcomer cap holds here too (a sweep into a camp must not pull the whole pack)
			local provokerPlayer = Players:GetPlayerFromCharacter(provoker)
			if
				creature.target == provoker
				or not provokerPlayer
				or not newcomerCrowded(creature, provokerPlayer, provoker, provokerRoot.Position)
			then
				return provoker
			end
		end
	end
	local current = creature.target
	local currentRoot = if current then getRoot(current) else nil
	if
		current
		and currentRoot
		and validTarget(current)
		and ArenaService.isInRoom(creature.room, currentRoot.Position, Limits.FallDepth)
		and SmokeService.canTarget(current, position, currentRoot.Position)
	then
		if (currentRoot.Position - position).Magnitude <= bestDistance * 1.5 then
			return current
		end
	end
	return best
end

local function worldParams(): RaycastParams
	return QueryParams.world() -- cached, read-only
end

local function stopMoving(creature: Creature)
	local humanoid = creature.humanoid
	if humanoid then
		humanoid:MoveTo(creature.root.Position)
	end
	creature.pathState = nil
end

-- Height of the feet under a root part (its bottom, minus the Humanoid's HipHeight if any).
local function feetY(rootPart: BasePart): number
	local owner = rootPart.Parent
	local humanoid = if owner then owner:FindFirstChildOfClass("Humanoid") else nil
	return rootPart.Position.Y - rootPart.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 0)
end

local function face(creature: Creature, position: Vector3)
	local root = creature.root
	local flat = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
	if flat.Magnitude > 0.01 then
		creature.model:PivotTo(CFrame.lookAt(root.Position, root.Position + flat))
	end
end

-- "[Wave] path" timing lines (Studio + Debug only; by type, Debug.LogPathTypes / "/dbg pathlog").
local pathLogTypes: { [string]: boolean } = table.clone(CombatConfig.Debug.LogPathTypes)
local pathLogAll = false
local PATH_LOG_ON = RunService:IsStudio() and CombatConfig.Debug.Enabled

local function pathLogging(creature: Creature): boolean
	return PATH_LOG_ON and (pathLogAll or pathLogTypes[creature.typeId] == true)
end

-- Debug: which creature types print path timing ("all", "off", or one type id).
-- Returns what is watched after the change, so /dbg can say it back (QUINN: a command that
-- silently does nothing costs a whole timed run).
function CreatureService.setPathLog(which: string): string
	if which == "off" then
		pathLogAll = false
		table.clear(pathLogTypes)
	elseif which == "all" then
		pathLogAll = true
	else
		pathLogAll = false -- narrowing down after "all": stop printing for everything else
		pathLogTypes[which] = true
	end
	if pathLogAll then
		return "every creature type"
	end
	local watched: { string } = {}
	for typeId in pathLogTypes do
		table.insert(watched, typeId)
	end
	table.sort(watched)
	return if #watched == 0 then "nothing (off)" else table.concat(watched, ", ")
end

local function computePath(creature: Creature, goal: Vector3, reason: string)
	local state = creature.pathState
	if not state then
		local size = creature.def.BodySize
		local function newPath(canJump: boolean): Path
			return PathfindingService:CreatePath({
				AgentRadius = math.min(math.max(size.X, size.Z) / 2, Ai.PathAgentRadiusMax),
				AgentHeight = size.Y + creature.def.HeadSize,
				AgentCanJump = canJump,
			})
		end
		local jumpPath = newPath(true)
		state = {
			path = jumpPath,
			walkPath = if Ai.PathPreferWalk then newPath(false) else nil,
			jumpPath = jumpPath,
			waypoints = {},
			index = 1,
			goal = goal,
			computedAt = 0,
			computing = false,
			failLogged = false,
			replans = 0,
			reason = reason,
			waypointAt = os.clock(),
		}
		creature.pathState = state
	end
	local s = state :: PathState
	if s.computing then
		return
	end
	s.computing = true
	s.goal = goal
	s.reason = reason
	local from = creature.root.Position
	task.spawn(function()
		local started = os.clock()
		-- Walk around first (MAX 4.12: creatures hopped onto low arena cover such as Room1.Block instead
		-- of going round it). Only when no walking path exists does the jumping one run, so ledges and
		-- jump shortcuts that need a hop are still reached.
		local ok = false
		local walkPath = s.walkPath
		if walkPath then
			ok = pcall(function()
				walkPath:ComputeAsync(from, goal)
			end)
			if ok and walkPath.Status == Enum.PathStatus.Success then
				s.path = walkPath
			else
				ok = false
			end
		end
		if not ok then
			s.path = s.jumpPath
			ok = pcall(function()
				s.path:ComputeAsync(from, goal)
			end)
		end
		if ok and s.path.Status == Enum.PathStatus.Success then
			s.waypoints = s.path:GetWaypoints()
			s.index = math.min(2, #s.waypoints)
			s.waypointAt = os.clock()
			if pathLogging(creature) then
				local jumps = 0
				for _, waypoint in s.waypoints do
					if waypoint.Action == Enum.PathWaypointAction.Jump then
						jumps += 1
					end
				end
				print(
					`[Wave] path {creature.typeId}: computed in {math.round((os.clock() - started) * 1000)} ms, {#s.waypoints} waypoints ({jumps} jump), replan #{s.replans} ({s.reason}), {math.round(
						(goal - from).Magnitude
					)} studs`
				)
			end
		else
			s.waypoints = {}
			if not s.failLogged then
				s.failLogged = true
				print(`[Wave] {creature.typeId} path failed ({if ok then s.path.Status.Name else "error"})`)
			end
		end
		s.computedAt = os.clock()
		s.computing = false
		s.replans += 1
	end)
end

-- Walks the humanoid toward `point`, with a small hop when a low ledge (a stair step) blocks the way.
local function walkTo(creature: Creature, humanoid: Humanoid, point: Vector3)
	humanoid.JumpHeight = Ai.JumpHeight
	local root = creature.root
	local flat = Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z)
	if flat.Magnitude > 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air then
		local size = creature.def.BodySize
		local bottom = root.Position.Y - size.Y / 2
		local direction = flat.Unit
		local reach = math.max(size.X, size.Z) / 2 + Ai.StepProbeStuds
		local params = worldParams()
		local origin = Vector3.new(root.Position.X, bottom + 0.3, root.Position.Z)
		local hit = workspace:Raycast(origin, direction * reach, params)
		if hit and hit.Normal.Y < 0.5 then
			-- a riser ahead: how high is the ledge's top just past it?
			local above = hit.Position + direction * 0.3 + Vector3.new(0, Ai.StepMaxHeight + 0.5, 0)
			local top = workspace:Raycast(above, Vector3.new(0, -(Ai.StepMaxHeight + 1), 0), params)
			-- (top above the probe point: a ray started inside a tall wall would find the floor below it)
			if top and top.Position.Y > hit.Position.Y and top.Position.Y - bottom <= Ai.StepMaxHeight then
				humanoid.JumpHeight = Ai.StepJumpHeight
				humanoid.Jump = true
			end
		end
	end
	humanoid:MoveTo(point)
end

-- Ground creatures walk/jump toward `goal`; flyers just get a new fly goal.
local function moveToward(creature: Creature, goal: Vector3)
	-- While a closing ring is up (room 12), nothing walks or flies out of it (RingLimit).
	goal = RingLimit.clamp(goal)
	local humanoid = creature.humanoid
	if not humanoid then
		creature.flyGoal = goal
		return
	end
	local root = creature.root
	local now = os.clock()
	local backoff = creature.backoffPoint
	if backoff then
		local away = Vector3.new(backoff.X - root.Position.X, 0, backoff.Z - root.Position.Z)
		if now < creature.backoffUntil and away.Magnitude > 0.5 then
			walkTo(creature, humanoid, backoff)
			return
		end
		creature.backoffPoint = nil
		creature.pathState = nil -- a fresh path from the new spot
		creature.pathProgressAt = now
	end
	local offset = goal - root.Position
	local flatDistance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flatDistance <= Ai.DirectChaseRange and math.abs(offset.Y) < 3 then
		if workspace:Raycast(root.Position, offset, worldParams()) == nil then
			if creature.pathState and pathLogging(creature) then
				print(`[Wave] path {creature.typeId}: straight chase ({math.round(flatDistance)} studs, in sight)`)
			end
			creature.pathState = nil
			creature.pathProgressAt = now
			walkTo(creature, humanoid, goal)
			return
		end
	end
	local state = creature.pathState
	if not state then
		creature.pathProgressAt = now -- a new path starts its own clock
	end
	local why = if not state
		then "new"
		elseif state.computing then nil
		elseif (state.goal - goal).Magnitude > 8 then "goal moved"
		elseif os.clock() - state.computedAt > Ai.PathRecomputeSeconds then "timer"
		else nil
	if why then
		computePath(creature, goal, why)
		state = creature.pathState
	end
	if state and #state.waypoints > 0 then
		local waypoint = state.waypoints[state.index]
		if waypoint then
			local toWaypoint = waypoint.Position - root.Position
			if Vector3.new(toWaypoint.X, 0, toWaypoint.Z).Magnitude < Ai.WaypointReachStuds then
				creature.pathProgressAt = now
				-- real progress only once well away from the last stall's spot (QUINN: the fresh path's first
				-- waypoint is reached on the way back into the same wedge)
				local lastStall = creature.stallSpot
				if lastStall and (root.Position - lastStall).Magnitude > Ai.StallRepeatRadius then
					creature.stallSpot = nil
					creature.stallHandedOver = false
				end
				if pathLogging(creature) then
					print(
						`[Wave] path {creature.typeId}: waypoint {state.index}/{#state.waypoints} in {string.format(
							"%.1f",
							now - state.waypointAt
						)} s{if waypoint.Action == Enum.PathWaypointAction.Jump then " (jump)" else ""}, {string.format(
							"%.1f",
							toWaypoint.Y
						)} up`
					)
					state.waypointAt = now
				end
				state.index += 1
				waypoint = state.waypoints[state.index]
			end
		end
		-- Waypoint stall (body wedged where the narrower navmesh agent fits): back off, then re-path.
		if waypoint and now - creature.pathProgressAt > Ai.WaypointStallSeconds then
			local spot = creature.stallSpot
			if spot and (root.Position - spot).Magnitude <= Ai.StallRepeatRadius and creature.stallHandedOver then
				-- already handed over here once (no spot beside the target): no more back-offs, the normal
				-- stuck clock runs (back-offs would keep resetting it)
				creature.pathProgressAt = now
				humanoid:MoveTo(root.Position)
				return
			end
			if spot and (root.Position - spot).Magnitude <= Ai.StallRepeatRadius then
				-- loop guard: wedged again at the same place -> the stuck rule repositions it next tick
				if pathLogging(creature) then
					print(`[Wave] path {creature.typeId}: stalled again at the same spot; stuck rule now`)
				end
				creature.stallHandedOver = true
				creature.pathProgressAt = now
				creature.pathState = nil
				creature.progressPosition = root.Position
				creature.progressAt = -math.huge
				creature.guardHandover = true
				humanoid:MoveTo(root.Position) -- stand still: the next tick's stuck check must not see movement
				return
			end
			local ahead = state.waypoints[math.min(state.index + 2, #state.waypoints)]
			local heading =
				Vector3.new(ahead.Position.X - waypoint.Position.X, 0, ahead.Position.Z - waypoint.Position.Z)
			if heading.Magnitude < 0.5 then
				heading = Vector3.new(waypoint.Position.X - root.Position.X, 0, waypoint.Position.Z - root.Position.Z)
			end
			if heading.Magnitude > 0.01 then
				creature.stallSpot = root.Position
				creature.stallHandedOver = false
				creature.backoffPoint = root.Position - heading.Unit * Ai.StallBackoffStuds
				creature.backoffUntil = now + Ai.StallBackoffSeconds
				if pathLogging(creature) then
					print(
						`[Wave] path {creature.typeId}: stalled at waypoint {state.index}/{#state.waypoints} for {string.format(
							"%.1f",
							now - creature.pathProgressAt
						)} s; backing off`
					)
				end
				walkTo(creature, humanoid, creature.backoffPoint :: Vector3)
				return
			end
			creature.pathProgressAt = now
		end
		if waypoint then
			if waypoint.Action == Enum.PathWaypointAction.Jump then
				humanoid.JumpHeight = Ai.JumpHeight
				humanoid.Jump = true
				humanoid:MoveTo(waypoint.Position)
			else
				walkTo(creature, humanoid, waypoint.Position)
			end
			return
		end
	end
	walkTo(creature, humanoid, goal) -- no path (yet): head straight for it
end

-- Is the creature within its attack range (+ a margin) of its target? Then standing still is on purpose.
local STUCK_RANGE_MARGIN = 4
local function inReachOfTarget(creature: Creature): boolean
	local target = creature.target
	local targetRoot = if target then getRoot(target) else nil
	if not targetRoot then
		return false
	end
	local range = creature.def.AttackRange or 0
	return (targetRoot.Position - creature.root.Position).Magnitude <= range + STUCK_RANGE_MARGIN
end

local function attack(creature: Creature, target: Model, targetRoot: BasePart)
	creature.progressAt = os.clock() -- attacking (or trying to, between shots) is not "stuck"
	face(creature, targetRoot.Position)
	local aim = (targetRoot.Position - creature.root.Position).Unit
	local reason = AttackService.tryStartAction(creature.model, creature.attackId, aim, target, 1)
	if reason and reason ~= "on cooldown" then
		CombatLog.line(creature.model, target, creature.attackId, 0, `rejected:{reason}`)
	end
end

-- ── flyer dive queue (MAX 17.11: one dive at a target at a time) ────────

-- The current wave's player count (WaveDirector sets it each wave; /dbg players included).
local wavePlayerCount = 1

function CreatureService.setPlayerCount(count: number)
	wavePlayerCount = math.max(1, count)
end

-- target -> no new dive at it before this os.clock() (the gap after the last dive ended)
local diveGapUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- True while another living flyer is in its dive windup against `target`, or during the gap after it.
function diveBlocked(self: Creature, target: Model): boolean
	if os.clock() < (diveGapUntil[target] or 0) then
		return true
	end
	for model, other in creatures do
		if other ~= self and other.alive and other.diveTarget == target then
			local state = ActionState.get(model)
			if state == "Windup" then
				return true
			elseif state == "Stunned" or state == "Frozen" or state == "KnockedDown" or state == "Grabbed" then
				-- MAX 17.11: a stunned / frozen diver releases the target at once, with NO gap (the
				-- player earned it). Cleared here so its later endDive sets no gap either.
				other.diveTarget = nil
			else
				-- The dive just resolved but flyStep (Heartbeat) has not seen it yet: this AI tick ran
				-- first (QUINN: ~1/15 transitions had no gap). End it here, which starts the gap.
				endDive(other)
				return true
			end
		end
	end
	return false
end

-- A dive's windup ended (the hit landed): free its target after the gap. Seen first by whichever runs
-- first, flyStep or diveBlocked; the other finds diveTarget already nil.
function endDive(creature: Creature)
	local target = creature.diveTarget
	if target then
		creature.diveTarget = nil
		local gaps = Ai.FlyerDiveGapSecondsByPlayers
		diveGapUntil[target] = os.clock() + gaps[math.clamp(wavePlayerCount, 1, #gaps)]
	end
end

-- ── one decision per creature per tick ─────────────────────────────────

-- Removes a creature that fell out of its room or is stuck (it stops counting for the wave).
local function despawn(creature: Creature, reason: string)
	print(`[Wave] {creature.typeId} despawned: {reason}`)
	creature.alive = false
	creatures[creature.model] = nil
	creature.model:Destroy()
end

-- the chase ring (DANA 2.12) -------------------------------------------------
--
-- A ground melee creature walks to a SLOT on a ring around its target, not to the target's feet.
-- Four creatures hold the inner ring; the rest circle one ring further out and do not attack. That
-- is what makes a guard worth pressing: a readable perimeter instead of a pile of bodies on one
-- point (QUINN measured five W16 inside 4.5 studs of one spot, where position and guard mean
-- nothing). Spitters and flyers are exempt - a spitter's job is to stand off, and flyers have their
-- own ring and dive queue, which this is modelled on.

local OUTER_SLOT = 0

local function usesChaseRing(def: CreatureType): boolean
	return def.Role ~= "Spitter" and def.Role ~= "Flyer"
end

-- Where this creature stops. Its reach is measured from AttackOrigin (W3 / W13 strike 1.6-1.9 studs
-- ahead of their centre), so the ceiling counts that forward offset. When the preferred air gap does
-- not fit under the reach (small biters: W11, W20, W26) the reach wins and it stands a little closer;
-- only a body that cannot fit at all is a config error (Validator, ChaseRingMinGap).
local function chaseRing(def: CreatureType): number
	local floor = def.BodySize.X / 2 + Ai.ChaseRingBodyGap
	local forward = if def.AttackOrigin then math.max(def.AttackOrigin.Z, 0) else 0
	local ceiling = def.AttackRange + forward - Ai.ChaseRingRangeSlack
	if floor >= ceiling then
		return math.max(ceiling, 0.5)
	end
	return math.clamp(def.AttackRange * Ai.ChaseRingRangeShare, floor, ceiling)
end

-- target -> the creatures holding its inner slots, by slot index. Weak keys: a dead player's entry
-- goes with the model.
local innerSlots: { [Model]: { [number]: Creature } } = setmetatable({}, { __mode = "k" }) :: any

-- A slot is free unless a LIVING creature still claims that exact slot on that exact target. No
-- cleanup hook is needed: death, a new target and a lost target all show up here as a stale holder.
local function slotHeld(target: Model, index: number, by: Creature): boolean
	local slots = innerSlots[target]
	local holder = if slots then slots[index] else nil
	if not holder or holder == by then
		return false
	end
	return holder.alive and holder.chaseTarget == target and holder.chaseSlot == index
end

local function takeSlot(creature: Creature, target: Model, index: number): number
	local slots = innerSlots[target] or {}
	innerSlots[target] = slots
	slots[index] = creature
	creature.chaseSlot = index
	creature.chaseAngle = (index - 1) / Ai.ChaseInnerSlots * math.pi * 2
	return index
end

-- Claims (or keeps) a slot and returns its index, OUTER_SLOT when all four are taken. A creature
-- keeps its slot while it stays on the same target, so the perimeter does not reshuffle every tick,
-- and it takes the free slot nearest the angle it arrived from, so it does not cross the fight to
-- reach one.
local function claimChaseSlot(creature: Creature, target: Model, from: Vector3, at: Vector3): number
	local approach = math.atan2(from.Z - at.Z, from.X - at.X)
	local kept = creature.chaseSlot
	if creature.chaseTarget == target and kept then
		if kept ~= OUTER_SLOT then
			return kept
		end
		-- Still waiting: move up if a slot has come free, otherwise keep circling.
		for index = 1, Ai.ChaseInnerSlots do
			if not slotHeld(target, index, creature) then
				return takeSlot(creature, target, index)
			end
		end
		creature.chaseAngle += Ai.ChaseOuterCircleRadians * Ai.TickSeconds
		return OUTER_SLOT
	end
	creature.chaseTarget = target
	local best: number? = nil
	local bestGap = math.huge
	for index = 1, Ai.ChaseInnerSlots do
		if slotHeld(target, index, creature) then
			continue
		end
		local angle = (index - 1) / Ai.ChaseInnerSlots * math.pi * 2
		local gap = math.abs((angle - approach + math.pi) % (math.pi * 2) - math.pi)
		if gap < bestGap then
			best, bestGap = index, gap
		end
	end
	if best then
		return takeSlot(creature, target, best)
	end
	creature.chaseSlot = OUTER_SLOT
	creature.chaseAngle = approach
	return OUTER_SLOT
end

-- Gives a slot back. Called when a creature loses its target, is recalled, or turns out not to be
-- able to reach what it holds a slot against: without this, one creature stuck behind a wall would
-- keep a quarter of the perimeter and the waiters would circle for ever - the same shape of
-- soft-lock as the spawn queue that broke wave 26.
local function releaseChaseSlot(creature: Creature)
	creature.chaseTarget = nil
	creature.chaseSlot = nil
	creature.chaseHolding = false
end

-- The spot that slot stands on. A waiter's ring is ChaseOuterRingStuds wider.
local function chaseSpot(creature: Creature, at: Vector3, ring: number): Vector3
	local radius = if creature.chaseSlot == OUTER_SLOT then ring + Ai.ChaseOuterRingStuds else ring
	return at + Vector3.new(math.cos(creature.chaseAngle), 0, math.sin(creature.chaseAngle)) * radius
end

-- Clear ground for `creature` at the target's level, on a ring around the target and in sight of it.
local function repositionSpot(creature: Creature, targetRoot: BasePart): Vector3?
	local params = worldParams()
	local below = workspace:Raycast(targetRoot.Position, Vector3.new(0, -12, 0), params)
	if not below then
		return nil -- target airborne over nothing: try again next tick
	end
	local groundY = below.Position.Y
	local size = creature.def.BodySize
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = QueryParams.combatants()
	local count = Ai.RepositionAngles
	local start = math.random() * math.pi * 2
	for i = 0, count - 1 do
		local angle = start + i / count * math.pi * 2
		local flat = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Ai.RepositionRadius
		local probe = Vector3.new(targetRoot.Position.X + flat.X, groundY + 1.5, targetRoot.Position.Z + flat.Z)
		-- the ground under the spot is at the target's level (not a ledge, a pit or under a bridge top)
		local hit = workspace:Raycast(probe, Vector3.new(0, -4, 0), params)
		if hit and math.abs(hit.Position.Y - groundY) <= 1.5 then
			local spot = hit.Position + Vector3.new(0, size.Y / 2 + 0.5, 0)
			local box = CFrame.new(spot + Vector3.new(0, 0.25, 0))
			local inRoom = ArenaService.isInRoom(creature.room, spot, Limits.FallDepth)
			local free = #workspace:GetPartBoundsInBox(box, size, overlap) == 0
			local inSight = workspace:Raycast(spot, targetRoot.Position - spot, params) == nil
			if inRoom and free and inSight then
				return spot
			end
		end
	end
	return nil
end

-- Ground melee creature that cannot reach its target because of a height difference (it stands on a
-- bridge above it, or under a ledge): re-path, then reposition. True = it was moved this tick.
local function handleUnreachable(creature: Creature, targetRoot: BasePart): boolean
	local offset = targetRoot.Position - creature.root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if flat > Ai.UnreachableFlatRange or math.abs(offset.Y) < Ai.UnreachableHeight then
		creature.unreachableSince = nil
		creature.repathed = false
		return false
	end
	local now = os.clock()
	local since = creature.unreachableSince
	if not since then
		creature.unreachableSince = now
		return false
	end
	if not creature.repathed and now - since >= Ai.UnreachableRepathSeconds then
		creature.repathed = true
		creature.pathState = nil -- a fresh path next move (the stairs)
		print(`[Wave] {creature.typeId} cannot reach its target (height); re-pathing`)
	end
	if now - since >= Ai.UnreachableRepositionSeconds then
		local spot = repositionSpot(creature, targetRoot)
		if spot then
			print(`[Wave] {creature.typeId} cannot reach its target (height); moved to its level`)
			local look = Vector3.new(offset.X, 0, offset.Z)
			local facing = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
			creature.model:PivotTo(CFrame.lookAt(spot, spot + facing))
			if not creature.root.Anchored then
				creature.root.AssemblyLinearVelocity = Vector3.zero
			end
			creature.pathState = nil
			creature.unreachableSince = nil
			creature.repathed = false
			creature.progressPosition = creature.root.Position
			creature.progressAt = now
			return true
		end
	end
	return false
end

-- Phase summon (stage 2 boss): `typeId` creatures on a ring around the caller, on the ground inside its
-- room, in the caller's wave and run (so the wave waits for them too). Count by the wave's player count.
local SUMMON_RING = 9 -- studs from the caller's centre (outside even the boss's body)
function summon(creature: Creature, typeId: string, counts: { number })
	local count = if #counts > 0 then counts[math.clamp(wavePlayerCount, 1, #counts)] else 0
	local centre = creature.root.Position
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.5
		local flat = centre + Vector3.new(math.cos(angle) * SUMMON_RING, 0, math.sin(angle) * SUMMON_RING)
		local inside = ArenaService.clampToRoom(creature.room, flat, 4)
		local ground = MovementService.groundY(Vector3.new(inside.X, centre.Y + 10, inside.Z))
			or ArenaService.surfaceY(creature.room, inside)
		CreatureService.spawn(
			typeId,
			Vector3.new(inside.X, ground, inside.Z),
			creature.wave,
			creature.runId,
			1,
			creature.room
		)
	end
	if count > 0 then
		print(`[Wave] {creature.typeId} summoned {count} x {typeId}`)
	end
end

-- Phases: true while the creature is in its phase-change pause (do nothing this tick).
local function updatePhase(creature: Creature): boolean
	local phases = creature.def.Phases :: { any }
	local now = os.clock()
	if now < creature.phasePauseUntil then
		if creature.humanoid then
			stopMoving(creature)
		end
		creature.progressAt = now
		return true
	end
	local combatant = HealthService.get(creature.model)
	if not combatant or combatant.maxHealth <= 0 then
		return false
	end
	local fraction = combatant.health / combatant.maxHealth
	local reached = creature.phase
	for i = creature.phase + 1, #phases do
		if fraction <= phases[i].AtFraction then
			reached = i
		end
	end
	if reached == creature.phase then
		return false
	end
	-- one hit past several thresholds: every effect up to the lowest, ONE pause (the lowest's)
	for i = creature.phase + 1, reached do
		local phase = phases[i]
		if phase.EnableLeap then
			creature.leapOpen = true
		end
		if phase.EnableCharge then
			creature.chargeOpen = true
		end
		if phase.AttackInterval then
			creature.attackId = Creatures.phaseAttackId(creature.typeId, i)
		end
		if phase.Summon then
			summon(creature, phase.Summon.Type, phase.Summon.CountByPlayers)
		end
	end
	creature.phase = reached
	local pause = phases[reached].PauseSeconds
	creature.phasePauseUntil = now + pause
	if creature.humanoid then
		stopMoving(creature)
	end
	creature.progressAt = now
	if pause > 0 then
		Remotes.fireAll("CombatEvent", "CreatureTell", { model = creature.model, seconds = pause })
	end
	print(`[Wave] {creature.typeId} phase {reached + 1} at {math.round(fraction * 100)}% health`)
	return pause > 0
end

-- ── Open-world leash: run home (Nir 4.12, WaveConfig.LeashReturn) ─────────────────────────────
-- Turn around, run back to the spawn, heal on the way, shrug off hits; only a monster stuck on the
-- way (or far too long) is put home, and only while no player is close enough to see the pop.

local function startReturn(creature: Creature)
	local now = os.clock()
	creature.returningSince = now
	creature.returnProgressAt = now
	creature.returnProgressPosition = creature.root.Position
	creature.target = nil
	creature.provoker = nil
	creature.provokedUntil = nil
	creature.leashedUntil = nil
	creature.pathState = nil -- a fresh path home
	releaseChaseSlot(creature)
	creature.model:SetAttribute("LeashReturning", true)
end

local function endReturn(creature: Creature)
	creature.returningSince = nil
	creature.returnProgressAt = nil
	creature.returnProgressPosition = nil
	creature.model:SetAttribute("LeashReturning", nil)
	local combatant = HealthService.get(creature.model)
	-- Go-live run 5.12: a gentle (first-time) camp healed to full every time the new hero died, so
	-- each try started over. It keeps its wounds now.
	local keepWounds = creature.model:GetAttribute("GentleCamp") == true
	if combatant and combatant.alive and not combatant.downed and not keepWounds then
		HealthService.setHealth(creature.model, combatant.maxHealth)
	end
	-- Asta 4.12 (PR 237): full health = a fresh fight. Its health phases start over (and the boss
	-- services reset their own enrage / helper phases through onReturnedHome).
	if creature.phase > 0 then
		creature.phase = 0
		creature.leapOpen = not phaseOpens(creature.def, "EnableLeap")
		creature.chargeOpen = not phaseOpens(creature.def, "EnableCharge")
	end
	for _, callback in returnedHomeCallbacks do
		task.spawn(callback, creature.model)
	end
	creature.pathState = nil
	creature.progressPosition = creature.root.Position
	creature.progressAt = os.clock()
	if creature.humanoid then
		stopMoving(creature)
	end
end

local function playerNear(position: Vector3, studs: number): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then getRoot(character) else nil
		if root and (root.Position - position).Magnitude <= studs then
			return true
		end
	end
	return false
end

local function putHome(creature: Creature)
	local def = creature.def
	local root = creature.root
	local home = creature.spawnPosition + Vector3.new(0, def.BodySize.Y / 2, 0) -- spawnPosition = ground
	print(`[Wave] {creature.typeId} stuck on its way home; put home (nobody close)`)
	creature.model:PivotTo(CFrame.new(home) * root.CFrame.Rotation)
	if not root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	creature.flyGoal = nil
	endReturn(creature)
end

local function returnHome(creature: Creature)
	local root = creature.root
	local now = os.clock()
	local since = creature.returningSince or now
	local home = creature.spawnPosition
	local flat = Vector3.new(home.X - root.Position.X, 0, home.Z - root.Position.Z)
	if flat.Magnitude <= LeashReturn.ArriveStuds then
		endReturn(creature)
		return
	end
	-- heals on the way: from where it is to full over RegenSeconds
	local combatant = HealthService.get(creature.model)
	local keepWounds = creature.model:GetAttribute("GentleCamp") == true
	if combatant and combatant.health < combatant.maxHealth and not keepWounds then
		HealthService.heal(creature.model, combatant.maxHealth * Ai.TickSeconds / LeashReturn.RegenSeconds)
	end
	local last = creature.returnProgressPosition
	if not last or (root.Position - last).Magnitude >= Limits.StuckMoveStuds then
		creature.returnProgressPosition = root.Position
		creature.returnProgressAt = now
	end
	local stuck = now - (creature.returnProgressAt or now) > LeashReturn.StuckSeconds
	local slow = now - since > LeashReturn.MaxSeconds
	if (stuck or slow) and not playerNear(root.Position, LeashReturn.OutOfViewStuds) then
		putHome(creature)
		return
	end
	-- New-player recheck 3 (5.12, Asta): a Bogspitter that could not reach its spawn spot at the pond
	-- stayed in "leash return" (immune, healing) for 100 s while the hero stood beside it. Stuck with
	-- someone watching: end the return where it stands (full health, a fresh fight), no teleport pop.
	if stuck then
		endReturn(creature)
		return
	end
	if now - since > LeashReturn.HardMaxSeconds then
		putHome(creature)
		return
	end
	-- the generic stuck clock never fires on the way home (this rule owns it)
	creature.progressPosition = root.Position
	creature.progressAt = now
	if ActionState.get(creature.model) ~= "Idle" then
		if creature.humanoid then
			stopMoving(creature) -- an attack that already started plays out, then it turns for home
		end
		return
	end
	local humanoid = creature.humanoid
	if humanoid then
		humanoid.WalkSpeed *= LeashReturn.SpeedScale -- think() set the normal speed this tick
	end
	moveToward(creature, home)
end

-- Damage modifier: a monster running home shrugs off hits (an "Evade" pops, throttled per creature).
local function leashImmunity(target: Combatant, amount: number, info: HealthService.DamageInfo): number
	if not LeashReturn.Immune or target.model:GetAttribute("LeashReturning") ~= true then
		return amount
	end
	if target.model:GetAttribute("GentleCamp") == true then
		return amount -- go-live run 5.12: a new player's hits on a first-time camp always count
	end
	local creature = creatures[target.model]
	local now = os.clock()
	if creature and now - (creature.evadeShownAt or 0) >= LeashReturn.EvadeTextEverySeconds and not info.lingering then
		creature.evadeShownAt = now
		Remotes.fireAll("CombatEvent", "Evaded", { target = target.model, attacker = info.attacker })
	end
	return 0
end

local function think(creature: Creature)
	local model = creature.model
	local def = creature.def
	local root = creature.root
	-- Slowed (mage cold / ice wall / chilled arrow): walk slower while it lasts.
	local humanoidNow = creature.humanoid
	if humanoidNow then
		local slow = if StatusService.has(model, "Slowed") then CombatConfig.SlowedSpeedMultiplier else 1
		humanoidNow.WalkSpeed = walkSpeed(speedScale(model, def)) * slow
	end

	-- Out of its room (fell, pushed, flew out): put back at its spawn spot, still alive and still
	-- counting. No progress for StuckDespawnSeconds while chasing: despawned (stops counting).
	if not ArenaService.isInRoom(creature.room, root.Position, Limits.FallDepth) then
		-- Nir 4.12: an open-world monster that only stepped OUT of its area (same height, outside
		-- the box) runs home instead of popping back. Fallen through the floor: put back at once.
		local besideSpawn = Vector3.new(creature.spawnPosition.X, root.Position.Y, creature.spawnPosition.Z)
		if
			creature.room > ArenaService.ROOM_COUNT
			and ArenaService.isInRoom(creature.room, besideSpawn, Limits.FallDepth)
		then
			if not creature.returningSince then
				startReturn(creature)
			end
			returnHome(creature)
			return
		end
		print(`[Wave] {creature.typeId} left room {creature.room}; returned to its spawn`)
		model:PivotTo(CFrame.new(creature.spawnPosition + Vector3.new(0, def.BodySize.Y / 2, 0)))
		if not root.Anchored then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		creature.pathState = nil
		creature.flyGoal = nil
		creature.progressPosition = root.Position
		creature.progressAt = os.clock()
		return
	end
	if creature.returningSince then
		returnHome(creature)
		return
	end
	local clock = os.clock()
	if (root.Position - creature.progressPosition).Magnitude >= Limits.StuckMoveStuds then
		creature.progressPosition = root.Position
		creature.progressAt = clock
		creature.guardHandover = false
	elseif ActionState.get(model) ~= "Idle" or creature.target == nil or inReachOfTarget(creature) then
		-- attacking, stunned, waiting, or standing in attack range of its target (a ranged spitter
		-- idling between shots; QUINN: W2s were despawned, melee could not finish wave 2) is not
		-- "stuck". Only a creature out of range that fails to move counts (pathing failures).
		creature.progressAt = clock
		creature.guardHandover = false
	elseif clock - creature.progressAt > Limits.StuckDespawnSeconds then
		local early = creature.guardHandover
		creature.guardHandover = false
		-- QUINN: a stuck creature despawned = a free kill. Move it beside its target first (clear ground
		-- at the target's level); despawn only when there is no such spot (or no target).
		local stuckTarget = creature.target
		local stuckTargetRoot = if stuckTarget then getRoot(stuckTarget) else nil
		local spot = if stuckTargetRoot then repositionSpot(creature, stuckTargetRoot) else nil
		if spot and stuckTargetRoot then
			print(`[Wave] {creature.typeId} stuck; moved beside its target`)
			local look = Vector3.new(stuckTargetRoot.Position.X - spot.X, 0, stuckTargetRoot.Position.Z - spot.Z)
			local facing = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
			model:PivotTo(CFrame.lookAt(spot, spot + facing))
			if not root.Anchored then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			creature.pathState = nil
			creature.progressPosition = root.Position
			creature.progressAt = clock
			return
		end
		if early and def.Role ~= "Boss" then
			-- loop-guard handover with no spot beside the target: no early despawn (a free kill); the
			-- normal stuck clock runs from now
			creature.progressPosition = root.Position
			creature.progressAt = clock
			return
		end
		if def.Role == "Boss" then
			-- DANA boss-wave-timeout: a boss is never despawned (that would clear its wave). Back to its
			-- spawn point with the health it has; the run is not touched (our pathing, not the player).
			print(`[Wave] {creature.typeId} stuck; back to its spawn point (a boss is never despawned)`)
			local home = creature.spawnPosition + Vector3.new(0, def.BodySize.Y / 2, 0) -- spawnPosition = ground
			model:PivotTo(CFrame.new(home) * root.CFrame.Rotation)
			if not root.Anchored then
				root.AssemblyLinearVelocity = Vector3.zero
			end
			creature.pathState = nil
			creature.progressPosition = root.Position
			creature.progressAt = clock
			return
		end
		despawn(creature, "stuck")
		return
	end

	-- Grabber holding someone: hurt them per second, stay put.
	if def.Role == "Grabber" then
		local held = GrabService.heldBy(model)
		if held then
			-- Some roles take more from a grab (the assassin's x2): kit data, not a grabber special case.
			local heldKit = KitService.getKitForModel(held)
			local taken = if heldKit and heldKit.GrabDamageMultiplier then heldKit.GrabDamageMultiplier else 1
			creature.dotCarry += def.Damage * Ai.TickSeconds * taken
			local whole = math.floor(creature.dotCarry)
			if whole >= 1 then
				creature.dotCarry -= whole
				local applied = HealthService.applyDamage(held, whole, {
					attacker = model,
					actionId = creature.attackId,
					guardable = false,
				})
				CombatLog.line(model, held, creature.attackId, applied, "hit hold")
			end
			stopMoving(creature)
			return
		end
	end

	if ActionState.get(model) ~= "Idle" then
		if creature.humanoid then
			stopMoving(creature)
		end
		return
	end

	-- Enrage pause (stage 3 twins, no Phases of their own): stand still with the tell lit.
	if not def.Phases and os.clock() < creature.phasePauseUntil then
		if creature.humanoid then
			stopMoving(creature)
		end
		creature.progressAt = os.clock()
		return
	end

	-- Health phases (boss-phases-v1): Idle here, so the attack that was running has resolved.
	if def.Phases and updatePhase(creature) then
		return
	end

	-- Rooted (archer net): it cannot move, but still attacks anything in reach. A netted flyer is
	-- pulled down to the floor and stays there (melee can hit it).
	if StatusService.has(model, "Rooted") then
		if creature.humanoid then
			stopMoving(creature)
		else
			local surface = ArenaService.surfaceY(creature.room, root.Position)
			creature.flyGoal = Vector3.new(root.Position.X, surface + def.BodySize.Y / 2 + 0.5, root.Position.Z)
		end
		local nearTarget = selectTarget(creature)
		local nearRoot = if nearTarget then getRoot(nearTarget) else nil
		if
			nearTarget
			and nearRoot
			and (nearRoot.Position - root.Position).Magnitude <= def.AttackRange
			and ActionState.cooldownReady(model, creature.attackId)
		then
			creature.target = nearTarget
			attack(creature, nearTarget, nearRoot)
		end
		creature.progressAt = os.clock()
		return
	end

	-- Just leashed: walk home a moment before picking a target again (no jitter at the leash edge).
	local leashed = creature.leashedUntil ~= nil and os.clock() < creature.leashedUntil
	local previousTarget = creature.target
	local target = if leashed then nil else selectTarget(creature)
	creature.target = target
	local targetRoot = if target then getRoot(target) else nil
	if not target or not targetRoot then
		-- Asta 4.12 (PR 237): the common leash case is the PLAYER running out of the camp, not the
		-- monster. Lost its target that way (left the area, or died) away from home in the open world:
		-- the same full run home (fast, healing, Evade). A smoke bomb loss keeps the old plain walk.
		if
			previousTarget
			and creature.room > ArenaService.ROOM_COUNT
			and (root.Position - creature.spawnPosition).Magnitude > LeashReturn.ArriveStuds
		then
			local previousRoot = getRoot(previousTarget)
			if
				not previousRoot
				or not validTarget(previousTarget)
				or not ArenaService.isInRoom(creature.room, previousRoot.Position, Limits.FallDepth)
			then
				startReturn(creature)
				returnHome(creature)
				return
			end
		end
		releaseChaseSlot(creature) -- nothing to stand around: the slot goes back to the pool
		-- No target: walk home - except an arena BOSS, which holds its ground (Ai.BossHoldsGroundMidWave).
		-- A leash recall (leashed) still walks it home, and camp creatures (room ids above the arena's,
		-- ArenaService.setRegion) are untouched. "No target" is already exempt from the stuck clock.
		local holdsGround = Ai.BossHoldsGroundMidWave
			and def.Role == "Boss"
			and not leashed
			and creature.room <= ArenaService.ROOM_COUNT
		if not holdsGround and (root.Position - creature.spawnPosition).Magnitude > 4 then
			moveToward(creature, creature.spawnPosition)
		else
			stopMoving(creature)
		end
		return
	end
	if (root.Position - creature.spawnPosition).Magnitude > def.LeashRange then
		if creature.room > ArenaService.ROOM_COUNT then
			startReturn(creature) -- open world: the full run home (WaveConfig.LeashReturn)
			returnHome(creature)
			return
		end
		creature.target = nil
		releaseChaseSlot(creature) -- recalled home: same
		creature.leashedUntil = os.clock() + 2
		moveToward(creature, creature.spawnPosition)
		return
	end

	-- THE RING WINS, FOR EVERY ROLE, before any of them decides anything (QUINN 2.12: the Seer
	-- WALKED out, stood 10.6 studs beyond the wall and went Idle for 34 s). The ring SHRINKS, so a
	-- creature standing legally at 40 studs is suddenly outside without having moved - and every
	-- role ends its turn the same way, by stopping once its target is in reach. A spitter's reach is
	-- 55, so from out there it simply stood and shot. My first pass put this rule inside the melee
	-- branch, which a spitter never enters: that was the bug.
	-- Walking back in comes before leaping, charging, shooting or standing off.
	if RingLimit.outside(root.Position) then
		creature.progressAt = os.clock() -- coming back in is progress, not a stall
		face(creature, targetRoot.Position)
		moveToward(creature, targetRoot.Position) -- clamped: the nearest spot inside the ring
		return
	end

	local toTarget = targetRoot.Position - root.Position
	local distance = toTarget.Magnitude
	-- Flat unit direction to the target; a target straight above / below (zero flat vector) keeps the
	-- creature's own facing instead of giving CFrame.lookAt / .Unit a NaN (QUINN).
	local flatToTarget = Vector3.new(toTarget.X, 0, toTarget.Z)
	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local facing = if flatToTarget.Magnitude > 0.01
		then flatToTarget.Unit
		elseif flatLook.Magnitude > 0.01 then flatLook.Unit
		else Vector3.new(0, 0, -1)

	-- Leap-in (W9): a target between MinRange and MaxRange, visible, leap ready -> telegraphed leap
	-- to where the target stands now (baitable). Out of range: it waits on its spot (the high level)
	-- for up to WaitSeconds, then walks like any other creature.
	local leap = def.Leap
	local leapId = creature.leapId
	-- GapCloseMaxRise (W10): a target standing well above it (the dais) -> no leap / charge, walk up.
	local maxRise = def.GapCloseMaxRise
	local targetTooHigh = maxRise ~= nil and feetY(targetRoot) - feetY(root) > maxRise
	if leap and leapId and creature.leapOpen and not targetTooHigh then
		local flatDistance = flatToTarget.Magnitude
		local inLeapRange = flatDistance >= leap.MinRange and flatDistance <= leap.MaxRange
		local leapTravel = math.min(flatDistance, leap.MaxDistance)
		local leapAllowed = math.min(leapTravel, RingLimit.maxTravel(root.Position, facing))
		if
			inLeapRange
			-- SHORTENED BY THE RING, not refused by it (QUINN: W27 used neither its leap nor its
			-- charge once in a 257 s wave, because a flight that long cannot fit a 24-stud limit in
			-- any direction, so a yes/no test said no every time). The flight travels as far as the
			-- ring allows, and only one shortened below GapCloseMinUsefulStuds is dropped - a 3-stud
			-- charge is a stumble, not a charge. Yanking a creature back mid-air is still never done.
			and leapAllowed >= Ai.GapCloseMinUsefulStuds
			and MovementService.wallClearance(model, facing, leapAllowed, leap.Height) >= Ai.GapCloseMinClearStuds
			and ActionState.cooldownReady(model, leapId)
			and HitQuery.hasLineOfSight(root, HealthService.get(target) :: Combatant)
			-- ONE gap-closer at a time, the flyers' queue reused as it stands (DANA 2.12): two
			-- charges from two directions are a hit you cannot dodge. Same table, same gap.
			and not diveBlocked(creature, target)
		then
			creature.diveTarget = target -- taken until this leap ends (endDive then starts the gap)
			stopMoving(creature)
			face(creature, targetRoot.Position)
			local reason = AttackService.tryStartAction(
				model,
				leapId,
				facing,
				target,
				1,
				if leapAllowed < leapTravel then leapAllowed else nil
			)
			if reason and reason ~= "on cooldown" then
				CombatLog.line(model, target, leapId, 0, `rejected:{reason}`)
			end
			creature.waitUntil = os.clock() + leap.WaitSeconds
			creature.progressAt = os.clock()
			return
		end
		if os.clock() < creature.waitUntil and distance > def.AttackRange then
			stopMoving(creature)
			face(creature, targetRoot.Position)
			creature.progressAt = os.clock() -- waiting on purpose is not "stuck"
			return
		end
	end
	local ready = ActionState.cooldownReady(model, creature.attackId)
	local targetCombatant = HealthService.get(target) :: Combatant

	-- A non-Charger's charge (W10 phase 3), after the leap on purpose: only inside its range band.
	local charge = def.Charge
	local chargeId = creature.chargeId
	local chargeAllowed = if charge then math.min(charge.Distance, RingLimit.maxTravel(root.Position, facing)) else 0
	if
		charge
		and chargeId
		and creature.chargeOpen
		and not targetTooHigh
		and distance >= charge.MinRange
		and distance <= charge.MaxRange
		and ActionState.cooldownReady(model, chargeId)
		and HitQuery.hasLineOfSight(root, targetCombatant)
		and chargeAllowed >= Ai.GapCloseMinUsefulStuds -- shortened by the ring, not refused
		and MovementService.wallClearance(model, facing, chargeAllowed, 0) >= Ai.GapCloseMinClearStuds
		and not diveBlocked(creature, target) -- the same one-at-a-time queue as the leap
	then
		creature.diveTarget = target
		stopMoving(creature)
		face(creature, targetRoot.Position)
		local reason = AttackService.tryStartAction(
			model,
			chargeId,
			facing,
			target,
			1,
			if chargeAllowed < charge.Distance then chargeAllowed else nil
		)
		if reason and reason ~= "on cooldown" then
			CombatLog.line(model, target, chargeId, 0, `rejected:{reason}`)
		end
		creature.progressAt = os.clock()
		return
	end

	-- A ranged poke (W10), after the leap and the charge on purpose: those two close the gap, and
	-- this one is what makes standing off cost something while they cool. No height check, unlike
	-- them - a ray reaches the dais, which is the point - and no phase gate (WaveConfig).
	local ranged = def.Ranged
	local rangedId = creature.rangedId
	if
		ranged
		and rangedId
		and distance >= ranged.MinRange
		and distance <= ranged.MaxRange
		and ActionState.cooldownReady(model, rangedId)
		and HitQuery.hasLineOfSight(root, targetCombatant)
	then
		stopMoving(creature)
		face(creature, targetRoot.Position)
		local reason = AttackService.tryStartAction(model, rangedId, facing, target, 1)
		if reason and reason ~= "on cooldown" then
			CombatLog.line(model, target, rangedId, 0, `rejected:{reason}`)
		end
		creature.progressAt = os.clock() -- standing still to shoot is not "stuck"
		return
	end

	if def.Role == "Spitter" then
		local preferred = def.PreferredRange or def.AttackRange
		local visible = HitQuery.hasLineOfSight(root, targetCombatant)
		if distance > def.AttackRange or not visible then
			moveToward(creature, targetRoot.Position)
		elseif distance < preferred * 0.6 then
			moveToward(creature, root.Position - facing * 8)
		else
			stopMoving(creature)
			if ready then
				attack(creature, target, targetRoot)
			else
				face(creature, targetRoot.Position)
			end
		end
	elseif def.Role == "Charger" then
		-- On the chase ring like every ground melee creature (QUINN 3.12: three W13 stood 0.3-1.8
		-- studs inside the player in wave 16, making seven attackers instead of four). Only a slot
		-- holder charges, through the same one-gap-closer-at-a-time queue as the leap, and after a
		-- charge it steps back out to its slot instead of standing in the player.
		local visible = HitQuery.hasLineOfSight(root, targetCombatant)
		local ring = chaseRing(def)
		local waiting = claimChaseSlot(creature, target, root.Position, targetRoot.Position) == OUTER_SLOT
		local flat = flatToTarget.Magnitude
		if waiting then
			creature.progressAt = os.clock() -- waiting on purpose is not "stuck"
			face(creature, targetRoot.Position)
			moveToward(creature, chaseSpot(creature, targetRoot.Position, ring))
		elseif not visible then
			-- Arena cover between it and the target (QUINN 4.12 honest run: a W3 stood on its slot for
			-- 4 minutes behind Room1.Block, 5 studs from the hero, because the charge needs line of
			-- sight and its slot was behind the block). Walk to the target instead: moveToward paths
			-- around the cover, and the normal charge / slot rules take over once it can see.
			moveToward(creature, targetRoot.Position)
		elseif
			ready
			and visible
			and distance <= (def.ChargeTriggerRange or def.AttackRange)
			and not diveBlocked(creature, target)
		then
			creature.diveTarget = target -- taken until this charge ends (endDive then starts the gap)
			stopMoving(creature)
			attack(creature, target, targetRoot)
		elseif flat < ring - Ai.ChaseStepOutStuds then
			creature.progressAt = os.clock() -- stepping back out is progress, not a stall
			moveToward(creature, chaseSpot(creature, targetRoot.Position, ring))
		elseif flat <= ring + Ai.ChaseReapproachStuds then
			creature.progressAt = os.clock() -- on its slot, waiting for the charge to come back
			stopMoving(creature)
			face(creature, targetRoot.Position)
		else
			if creature.humanoid and handleUnreachable(creature, targetRoot) then
				releaseChaseSlot(creature)
				return
			end
			moveToward(creature, chaseSpot(creature, targetRoot.Position, ring))
		end
	elseif def.Role == "Flyer" then
		local flat = Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude
		if ready and flat <= Ai.FlyerDiveTriggerRange and not diveBlocked(creature, target) then
			attack(creature, target, targetRoot)
			if ActionState.get(model) == "Windup" then
				creature.diveTarget = target -- the dive started: this target is taken until it ends
			end
		else
			-- Hover over the walkable surface under the target's X/Z (never relative to how high the
			-- target itself is), capped at MaxHoverHeight: always inside the tank hook range.
			-- Each flyer keeps its own spot on a ring around the target (QUINN: they all stacked on
			-- one point above the player).
			local ring = Vector3.new(math.cos(creature.swarmAngle), 0, math.sin(creature.swarmAngle))
				* Ai.FlyerRingRadius
			local spot = Vector3.new(targetRoot.Position.X, 0, targetRoot.Position.Z) + ring
			local surface = ArenaService.surfaceY(creature.room, spot)
			creature.flyGoal = Vector3.new(spot.X, surface + hoverHeight(def), spot.Z)
		end
	else
		-- Rule 2: reach is measured from the attacking part (W7's arms, W9's mouth), not the centre.
		local origin = def.AttackOrigin
		local reachFrom = if origin
			then (CFrame.lookAt(root.Position, root.Position + facing) * CFrame.new(origin.X, origin.Y, -origin.Z)).Position
			else root.Position
		local onRing = usesChaseRing(def)
		local ring = if onRing then chaseRing(def) else 0
		local waiting = onRing and claimChaseSlot(creature, target, root.Position, targetRoot.Position) == OUTER_SLOT
		if creature.chaseHolding and flatToTarget.Magnitude > ring + Ai.ChaseReapproachStuds then
			creature.chaseHolding = false -- the target left the band: chase again
		end
		-- Standing INSIDE its ring (a leap or charge lands on the target's feet, or the player walked
		-- into it): step back out to the slot rather than hold there (QUINN 3.12: W19 stood at 0.0
		-- studs for 30 s, and was back at 0.0 within 8 s of a 15-stud teleport).
		-- A ready swing still comes first, so a player who hugs a creature is not a free ride: it
		-- strikes, then uses its cooldown to back out.
		local inReach = (targetRoot.Position - reachFrom).Magnitude <= def.AttackRange
		-- In reach is a sphere; the swing is a box (5 high, centred on its root). Before a READY swing,
		-- ask the hit shape itself, so it never swings at a target the box cannot touch (QUINN 4.12: the
		-- boss on its 5-stud dais swung at a hero by the stairs, "rejected:no target in shape", 15 of 15).
		-- Out of shape counts as out of reach: the unreachable rules then take it to the target's level.
		if inReach and ready and not waiting then
			local action = Actions.get(creature.attackId)
			local aim = targetRoot.Position - root.Position
			if action and aim.Magnitude > 0.01 and not HitQuery.shapeHas(model, root, action, aim.Unit, target) then
				inReach = false
			end
		end
		-- Arena cover in the way (QUINN 4.12): a swing from here is rejected for line of sight, so
		-- standing and swinging (or holding) would stall the wave. Path around the cover instead.
		-- Checked only when it would otherwise stand still, so the ray costs nothing while it chases.
		local blocked = (inReach or creature.chaseHolding)
			and not waiting
			and not HitQuery.hasLineOfSight(root, targetCombatant)
		local tooClose = onRing and not waiting and flatToTarget.Magnitude < ring - Ai.ChaseStepOutStuds
		if tooClose and not (ready and inReach) then
			creature.progressAt = os.clock() -- stepping back out is progress, not a stall
			creature.chaseHolding = false
			face(creature, targetRoot.Position)
			moveToward(creature, chaseSpot(creature, targetRoot.Position, ring))
		elseif blocked then
			creature.chaseHolding = false
			moveToward(creature, targetRoot.Position)
		elseif inReach and not waiting then
			creature.progressAt = os.clock()
			creature.unreachableSince = nil
			creature.repathed = false
			creature.chaseHolding = true -- stopped here: hold until the target passes ring + band
			stopMoving(creature)
			if ready then
				attack(creature, target, targetRoot)
			else
				face(creature, targetRoot.Position)
			end
		elseif waiting then
			-- Its turn has not come. It keeps its distance and CIRCLES (chaseAngle drifts), so the
			-- fight stays alive to look at while only four creatures press the player.
			creature.progressAt = os.clock() -- waiting on purpose is not "stuck"
			face(creature, targetRoot.Position)
			moveToward(creature, chaseSpot(creature, targetRoot.Position, ring))
		elseif creature.chaseHolding then
			-- Inside the ring but out of reach (the target is above or below it): stand rather than
			-- shiver. The unreachable rules do the actual work of getting to it.
			if creature.humanoid and handleUnreachable(creature, targetRoot) then
				releaseChaseSlot(creature) -- it cannot reach this one: free the slot for one that can
				return
			end
			stopMoving(creature)
			face(creature, targetRoot.Position)
		else
			if creature.humanoid and handleUnreachable(creature, targetRoot) then
				releaseChaseSlot(creature)
				return
			end
			moveToward(creature, if onRing then chaseSpot(creature, targetRoot.Position, ring) else targetRoot.Position)
		end
	end
end

-- Flyers: one movement loop for all. They glide to their fly goal; while diving (attack windup)
-- they swoop down to the target at double speed, then climb back.
local flyStepImpl: (number) -> ()

local function flyStep(dt: number)
	local started = Perf.start()
	flyStepImpl(dt)
	Perf.stop("FlyStep", started)
end

function flyStepImpl(dt: number)
	for _, creature in creatures do
		if not creature.alive or creature.humanoid or frozen then
			continue
		end
		local flyState = ActionState.get(creature.model)
		if flyState == "Frozen" or flyState == "Stunned" or flyState == "KnockedDown" or flyState == "Grabbed" then
			continue -- held still (or carried by a grab, which places it itself)
		end
		local goal = creature.flyGoal
		local diving = flyState == "Windup"
		-- The dive just ended: stay low where it landed for PostDiveLowSeconds (melee can reach it).
		if creature.wasDiving and not diving then
			creature.lowUntil = os.clock() + (creature.def.PostDiveLowSeconds or 0)
			endDive(creature)
		end
		local diveStarted = diving and not creature.wasDiving
		creature.wasDiving = diving
		if not diving then
			creature.diveSpot = nil
		end
		if not diving and os.clock() < creature.lowUntil then
			continue
		end
		local target = creature.target
		if diveStarted and target then
			local targetRoot = getRoot(target)
			if targetRoot then
				-- The dive spot is LOCKED once, where the target stood at the windup start: the flyer
				-- flies there and the hit sphere (radius AttackRange) lands there at the windup end, so a
				-- sidestep out of that sphere during the tell dodges it (QUINN: it used to home, 14/14 hit).
				-- Each flyer dives to its own spot on a small ring around the target (QUINN: up to 6
				-- stacked on the player's exact X/Z); the dive hit radius still reaches the target.
				local ring = Vector3.new(math.cos(creature.swarmAngle), 0, math.sin(creature.swarmAngle))
				local spot = targetRoot.Position + ring * Ai.FlyerDiveRingRadius
				-- creature-notes-v1: in the dive / low phase the centre stays at most 4 above the surface,
				-- inside the 5-stud melee height.
				local surface = ArenaService.surfaceY(creature.room, spot)
				creature.diveSpot = Vector3.new(spot.X, surface + Ai.FlyerLowCentreHeight, spot.Z)
			end
		end
		if diving and creature.diveSpot then
			goal = creature.diveSpot
		end
		if not goal then
			continue
		end
		-- Flyers never leave their room: goals are kept inside its walls and under the barrier.
		goal = ArenaService.clampToRoom(creature.room, goal, FLYER_ROOM_MARGIN)
		local position = creature.root.Position
		local step = goal - position
		local slowFactor = if StatusService.has(creature.model, "Slowed") then CombatConfig.SlowedSpeedMultiplier else 1
		local speed = walkSpeed(speedScale(creature.model, creature.def)) * (if diving then 2 else 1) * slowFactor
		local travel = math.min(step.Magnitude, speed * dt)
		if travel > 0.01 then
			local nextPosition = position + step.Unit * travel
			local flat = Vector3.new(step.X, 0, step.Z)
			local look = if flat.Magnitude > 0.01 then flat.Unit else creature.root.CFrame.LookVector
			creature.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + look))
		end
	end
end

-- ── role damage rules (damage modifiers) ───────────────────────────────

-- Is `target` inside another living buffer's aura? With AuraAffectsOwnTypeOnly the aura only
-- shields other buffers (a lone buffer has no shield).
local AURA_BROKEN = "AuraBroken" -- status: this buffer's own aura is off (a charged hit on it)

local function isBuffed(target: Model, targetRole: string): boolean
	local position = target:GetPivot().Position
	for model, creature in creatures do
		local radius = creature.def.AuraRadius
		local ownTypeOnly = creature.def.AuraAffectsOwnTypeOnly == true
		if
			creature.alive
			and model ~= target
			and creature.def.Role == "Buffer"
			and radius
			and not StatusService.has(model, AURA_BROKEN)
			and (not ownTypeOnly or targetRole == "Buffer")
		then
			if (model:GetPivot().Position - position).Magnitude <= radius then
				return true
			end
		end
	end
	return false
end

-- W8 shield links: one Beam per (buffer -> shielded creature), kept in step with the shield rule
-- (the same test as isBuffed) once per AI tick. Visual only; replicates to every client.
type Link = { beam: Beam, from: Attachment, to: Attachment }
local links: { [Model]: { [Model]: Link } } = {}
local dropLinks: (Model) -> () -- links[buffer][target]

local function linkAttachment(model: Model, name: string): Attachment?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local found = root:FindFirstChild(name)
	if found and found:IsA("Attachment") then
		return found
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Parent = root
	return attachment
end

local function makeBeam(from: Attachment, to: Attachment, parent: Instance): Beam
	local look = ArenaConfig.Readability.ShieldLink
	local beam = Instance.new("Beam")
	beam.Name = "ShieldLink"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Width0 = look.Width
	beam.Width1 = look.Width
	beam.LightEmission = look.LightEmission
	beam.LightInfluence = look.LightInfluence
	beam.FaceCamera = look.FaceCamera
	beam.Segments = look.Segments
	if look.TextureId ~= "" then
		beam.Texture = look.TextureId
		beam.TextureMode = look.TextureMode
		beam.TextureLength = look.TextureLength
		beam.TextureSpeed = look.TextureSpeed
	else
		beam.Color = ColorSequence.new(look.ColorFrom, look.ColorTo)
		beam.Transparency = NumberSequence.new(look.Transparency)
	end
	beam.Parent = parent
	return beam
end

local function updateShieldLinks()
	local wanted: { [Model]: { [Model]: boolean } } = {} -- live shield links (aura not broken)
	local suppressed: { [Model]: { [Model]: boolean } } = {} -- links a broken aura switched off
	for bufferModel, buffer in creatures do
		local radius = buffer.def.AuraRadius
		if buffer.alive and buffer.def.Role == "Buffer" and radius and StatusService.has(bufferModel, AURA_BROKEN) then
			local position = bufferModel:GetPivot().Position
			for targetModel, target in creatures do
				if
					target.alive
					and targetModel ~= bufferModel
					and (buffer.def.AuraAffectsOwnTypeOnly ~= true or target.def.Role == "Buffer")
					and (targetModel:GetPivot().Position - position).Magnitude <= radius
				then
					suppressed[bufferModel] = suppressed[bufferModel] or {}
					suppressed[bufferModel][targetModel] = true
				end
			end
		elseif buffer.alive and buffer.def.Role == "Buffer" and radius then
			local ownTypeOnly = buffer.def.AuraAffectsOwnTypeOnly == true
			local position = bufferModel:GetPivot().Position
			for targetModel, target in creatures do
				if
					target.alive
					and targetModel ~= bufferModel
					and (not ownTypeOnly or target.def.Role == "Buffer")
					and (targetModel:GetPivot().Position - position).Magnitude <= radius
				then
					wanted[bufferModel] = wanted[bufferModel] or {}
					wanted[bufferModel][targetModel] = true
				end
			end
		end
	end
	-- One beam per PAIR: two buffers shielding each other (A->B and B->A) share the beam that exists.
	local function isWanted(a: Model, b: Model): boolean
		return (wanted[a] ~= nil and wanted[a][b] == true) or (wanted[b] ~= nil and wanted[b][a] == true)
	end
	local function hasLink(a: Model, b: Model): boolean
		return (links[a] ~= nil and links[a][b] ~= nil) or (links[b] ~= nil and links[b][a] ~= nil)
	end
	-- A pair beam whose other direction a broken aura switched off is drawn dim (the link "goes dark"):
	-- two buffers shielding each other share one beam, and only one side's aura is broken.
	local function isSuppressed(a: Model, b: Model): boolean
		return (suppressed[a] ~= nil and suppressed[a][b] == true)
			or (suppressed[b] ~= nil and suppressed[b][a] == true)
	end
	local look = ArenaConfig.Readability.ShieldLink
	for bufferModel, targets in links do
		for targetModel, link in targets do
			if not isWanted(bufferModel, targetModel) or link.beam.Parent == nil then
				link.beam:Destroy()
				targets[targetModel] = nil
			end
		end
		if next(targets) == nil then
			links[bufferModel] = nil
		end
	end
	for bufferModel, targets in wanted do
		for targetModel in targets do
			if not hasLink(bufferModel, targetModel) then
				local from = linkAttachment(bufferModel, "ShieldLinkFrom")
				local to = linkAttachment(targetModel, "ShieldLinkTo")
				if from and to then
					links[bufferModel] = links[bufferModel] or {}
					links[bufferModel][targetModel] = { beam = makeBeam(from, to, bufferModel), from = from, to = to }
				end
			end
		end
	end
	for bufferModel, targets in links do
		for targetModel, link in targets do
			local dim = isSuppressed(bufferModel, targetModel)
			link.beam.Transparency = NumberSequence.new(if dim then look.BrokenTransparency else look.Transparency)
		end
	end
end

-- A removed creature takes its beams with it (as a buffer and as a shielded target).
function dropLinks(model: Model)
	local asBuffer = links[model]
	if asBuffer then
		for _, link in asBuffer do
			link.beam:Destroy()
		end
		links[model] = nil
	end
	for bufferModel, targets in links do
		local link = targets[model]
		if link then
			link.beam:Destroy()
			targets[model] = nil
			if next(targets) == nil then
				links[bufferModel] = nil
			end
		end
	end
end

local function modifyDamage(target: Combatant, amount: number, info: HealthService.DamageInfo): number
	local creature = creatures[target.model]
	if not creature or not creature.alive then
		return amount
	end
	local def = creature.def
	local result = amount

	if def.Role == "Armored" and not creature.armorBroken and def.ArmorPercent then
		if info.charged and def.ArmorBreaksOnCharged then
			creature.armorBroken = true
			target.model:SetAttribute("ArmorBroken", true)
			CombatLog.line(info.attacker, target.model, info.actionId or "-", amount, "armor broken")
		else
			result *= 1 - def.ArmorPercent
			info.armored = true
		end
	end

	-- Front guard: not while lifted/launched (Grabbed), and not while a guard break runs.
	if
		def.GuardPercent
		and info.attacker
		and ActionState.get(target.model) ~= "Grabbed"
		and not StatusService.has(target.model, "GuardBroken")
		and not StatusService.has(target.model, "WeakPoint") -- a weak point cannot guard
		and not info.breaksGuard -- the breaking hit itself lands in full, then the break starts
		and not info.ignoresGuard -- Collapse: lands in full, breaks nothing (DANA balance, MAX 17.11)
	then
		local arc = def.GuardArcDegrees or 180
		if not HitQuery.isBehind(target.model, info.attacker:GetPivot().Position, 360 - arc) then
			local breakSeconds = def.GuardBreakOnChargedSeconds
			if info.charged and breakSeconds then
				-- A charged hit (melee charge or charged arrow) breaks the front guard and lands in full.
				if StatusService.applyOnce(target.model, "GuardBroken", breakSeconds) then
					CombatLog.line(
						info.attacker,
						target.model,
						info.actionId or "-",
						amount,
						`guard broken {breakSeconds}s (charged)`
					)
				end
			else
				result *= 1 - def.GuardPercent
			end
		end
	end

	-- W8 link break (stage1-solo-balance): a charged hit on a buffer turns its OWN aura off for
	-- AuraBreakSeconds (once, no refresh); the breaking hit itself lands in full (no shield).
	local breakingHit = false
	local auraBreakSeconds = def.AuraBreakSeconds
	if def.Role == "Buffer" and info.charged and def.AuraBreaksOnCharged and auraBreakSeconds then
		breakingHit = true
		if StatusService.applyOnce(target.model, AURA_BROKEN, auraBreakSeconds) then
			CombatLog.line(
				info.attacker,
				target.model,
				info.actionId or "-",
				amount,
				`aura broken {auraBreakSeconds}s (charged)`
			)
		end
	end

	local shield = 0
	for _, other in creatures do
		if other.alive and other.def.Role == "Buffer" and other.def.AuraShieldPercent then
			shield = math.max(shield, other.def.AuraShieldPercent)
		end
	end
	if shield > 0 and not breakingHit and isBuffed(target.model, def.Role) then
		result *= 1 - shield
	end

	return math.round(result)
end

local function onDied(combatant: Combatant)
	local creature = creatures[combatant.model]
	if not creature or not creature.alive then
		return
	end
	creature.alive = false
	creature.pathState = nil
	enragePartners(creature)
	for _, callback in diedCallbacks do
		local ok, err = pcall(function()
			callback(creature)
		end)
		if not ok then
			warn(`CreatureService: died callback failed: {err}`)
		end
	end
	local split = creature.def.SplitInto
	if split then
		local position = creature.root.Position
		local ground = MovementService.groundY(position) or (position.Y - creature.def.BodySize.Y / 2)
		local counts = split.CountByPlayers
		local count = counts[math.clamp(wavePlayerCount, 1, #counts)]
		for i = 1, count do
			local angle = (i / count) * math.pi * 2
			local offset = Ai.SplitSpawnOffset
			local spot =
				Vector3.new(position.X + math.cos(angle) * offset, ground, position.Z + math.sin(angle) * offset)
			local half = CreatureService.spawn(split.Type, spot, creature.wave, creature.runId, 1, creature.room)
			local campDamage = creature.model:GetAttribute("CampDamageScale")
			if half and campDamage ~= nil then
				half:SetAttribute("CampDamageScale", campDamage)
			end
		end
	end
	-- A real model with a death fall (attribute CorpseFadeDelay, seconds) fades only after the fall.
	local fadeDelay = creature.model:GetAttribute("CorpseFadeDelay")
	local corpseParts: { BasePart } = {}
	for _, part in creature.model:GetDescendants() do
		if part:IsA("BasePart") then
			if part.Transparency < 1 then -- a hidden placeholder stays hidden under a real model
				table.insert(corpseParts, part)
			end
			part.CanQuery = false
		end
	end
	local function fadeCorpse()
		for _, part in corpseParts do
			if part.Parent then
				part.Transparency = 0.6
			end
		end
	end
	if type(fadeDelay) == "number" and fadeDelay > 0 then
		task.delay(fadeDelay, fadeCorpse)
	else
		fadeCorpse()
	end
	local model = creature.model
	-- a boss's slow-motion fall (BossFightService) keeps its body a little longer
	local keep = model:GetAttribute("CorpseSeconds")
	task.delay(if type(keep) == "number" and keep > 0 then keep else Limits.CorpseDespawnSeconds, function()
		if creatures[model] == creature then
			creatures[model] = nil
			model:Destroy()
		end
	end)
end

-- Stands `model` still for `seconds`: no walking, no new attack (an attack already running ends
-- first). For a boss roar, a war cry or a big telegraphed move (BossFightService).
function CreatureService.pause(model: Model, seconds: number)
	local creature = creatures[model]
	if not creature or not creature.alive then
		return
	end
	creature.phasePauseUntil = math.max(creature.phasePauseUntil, os.clock() + seconds)
	if creature.humanoid then
		stopMoving(creature)
	end
end

-- An open-world creature got home after its leash and is back at full health (WaveConfig.LeashReturn).
function CreatureService.onReturnedHome(callback: (model: Model) -> ())
	table.insert(returnedHomeCallbacks, callback)
end

function CreatureService.start()
	-- Shatter breaks armor (mage-kit-v1 §3): the same as a charged hit for W6.
	CoopService.onShatter(function(target: Model)
		local creature = creatures[target]
		if creature and creature.def.ArmorPercent and not creature.armorBroken then
			creature.armorBroken = true
			target:SetAttribute("ArmorBroken", true)
			CombatLog.line(nil, target, "shatter", 0, "armor broken")
		end
	end)
	-- Collision groups (the whole game's matrix lives here, because this is where it started):
	--   Players x Creatures = off: no riding flyers, no standing on swarms.
	--   Shots x Decor = off: a cast that belongs to "Shots" passes straight through decor props, which
	--     a raycast does NOT do by CanQuery alone (see CombatConfig.CollisionGroups). Registered
	--     before TownService / WildService / CampLairs build anything, so no part is ever given an
	--     unregistered group.
	local groups = CombatConfig.CollisionGroups
	for _, name in { groups.Players, groups.Creatures, groups.Decor, groups.Shots } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(groups.Players, groups.Creatures, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Shots, groups.Decor, false)

	local newFolder = Instance.new("Folder")
	newFolder.Name = CreatureService.FOLDER_NAME
	newFolder.Parent = workspace
	folder = newFolder

	HealthService.addDamageModifier("creature roles", modifyDamage)
	HealthService.addDamageModifier("leash return", leashImmunity)
	HealthService.onDied(onDied)
	HealthService.onDamaged(function(target: Combatant, _amount: number, info: HealthService.DamageInfo)
		local creature = creatures[target.model]
		local attacker = info.attackerPlayer
		if creature and creature.runId == WildConfig.RunId and attacker and attacker.Character then
			creature.provoker = attacker.Character
			creature.provokedUntil = os.clock() + WildConfig.ProvokeSeconds
		end
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		local creature = creatures[combatant.model]
		if creature then
			creature.alive = false
			creatures[combatant.model] = nil
		end
		dropLinks(combatant.model) -- at once, even while the AI is frozen
	end)
	Perf.gauge("creatures", function(): number
		local count = 0
		for _, creature in creatures do
			if creature.alive then
				count += 1
			end
		end
		return count
	end)

	task.spawn(function()
		while true do
			task.wait(Ai.TickSeconds)
			if not frozen then
				local started = Perf.start()
				for _, creature in creatures do
					if creature.alive then
						local ok, err = pcall(function()
							think(creature)
						end)
						if not ok then
							warn(`CreatureService: AI error on {creature.model.Name}: {err}`)
						end
					end
				end
				Perf.stop("AiTick", started)
				started = Perf.start()
				local linked, linkError = pcall(function()
					updateShieldLinks()
				end)
				if not linked then
					warn(`CreatureService: shield links failed: {linkError}`)
				end
				Perf.stop("ShieldLinks", started)
			end
		end
	end)
	RunService.Heartbeat:Connect(flyStep)
end

return CreatureService

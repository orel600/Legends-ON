--!strict
-- Server-simulated projectiles (archer-kit-v1 "Projectile spec"). The server owns every shot:
--   * straight flight at Speed, no drop (v1); lifetime = Range / Speed;
--   * ONE segment raycast per Heartbeat from the previous position to the new one (no tunnelling);
--   * world geometry always ends it; allies (same team, friendly fire off) never stop it;
--   * enemies: each is hit at most once; Pierce = how many MORE enemies it may pass through;
--   * per-player cap (MaxInFlight): over it the oldest is removed; all of a player's shots go when
--     that character dies, goes Downed, is replaced (class switch / respawn) or leaves;
--   * announced ONCE to clients (CombatEvent "Projectile"); clients draw it and never damage anything.
-- Segment hooks (addSegmentHook) let other systems react to a shot crossing a volume (the mage's
-- fire wall sets a burning multiplier on the projectile itself).
-- No lag compensation in v1 (doc): Studio "/dbg lag <ms>" exists to measure whether that holds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local Perf = require(script.Parent.Perf)
local QueryParams = require(script.Parent.QueryParams)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)

type ProjectileDef = CombatConfig.ProjectileDef

export type Shot = {
	id: number,
	owner: Model,
	ownerPlayer: Player?,
	actionId: string,
	position: Vector3,
	direction: Vector3,
	speed: number,
	range: number,
	traveled: number,
	pierceLeft: number,
	damage: number,
	damageMultiplier: number, -- segment hooks can raise it (e.g. burning)
	tags: { [string]: any }, -- free-form marks set by hooks (e.g. tags.burningFrom = mage player)
	guardable: boolean,
	charged: boolean,
	status: CombatConfig.StatusOnHitDef?,
	net: number?,
	hit: { [Model]: boolean },
	ignore: { Instance }, -- owner + allies + already hit: never stop the shot
	params: RaycastParams, -- built once from `ignore` (was a new one per segment per frame)
}

type SegmentHook = (shot: Shot, from: Vector3, to: Vector3) -> ()
type HitHook = (shot: Shot, target: HealthService.Combatant) -> ()

local ProjectileService = {}

local shots: { [number]: Shot } = {}
local byOwner: { [Model]: { number } } = {}
local hooks: { SegmentHook } = {}
local hitHooks: { HitHook } = {}
local nextId = 0

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function finish(shot: Shot, reason: string)
	if not shots[shot.id] then
		return
	end
	shots[shot.id] = nil
	local list = byOwner[shot.owner]
	if list then
		local index = table.find(list, shot.id)
		if index then
			table.remove(list, index)
		end
	end
	if reason ~= "range" then
		Remotes.fireAll("CombatEvent", "ProjectileEnd", { id = shot.id })
	end
	if CombatLog.hitsOn() then
		CombatLog.line(
			shot.owner,
			nil,
			shot.actionId,
			0,
			`arrow ended:{reason} after {math.round(shot.traveled)} studs`
		)
	end
end

-- Removes every shot `owner` has in flight.
function ProjectileService.clearOwner(owner: Model)
	local list = byOwner[owner]
	if not list then
		return
	end
	for _, id in table.clone(list) do
		local shot = shots[id]
		if shot then
			finish(shot, "owner gone")
		end
	end
	byOwner[owner] = nil
end

function ProjectileService.addSegmentHook(hook: SegmentHook)
	table.insert(hooks, hook)
end

-- Runs after a shot damages an enemy (e.g. a burning arrow sets the target on fire).
function ProjectileService.addHitHook(hook: HitHook)
	table.insert(hitHooks, hook)
end

-- Fires a shot for `owner` along the (unit) aim. Returns its id, or nil if it could not start.
-- Set below (it needs hitCombatant): hits enemies between the chest and the spawn point at once.
local pointBlank: (shot: Shot, chest: Vector3, origin: Vector3) -> ()

function ProjectileService.fire(
	owner: Model,
	def: ProjectileDef,
	actionId: string,
	aim: Vector3,
	damage: number,
	extra: {
		guardable: boolean,
		charged: boolean,
		status: CombatConfig.StatusOnHitDef?,
	}
): number?
	local root = getRoot(owner)
	local attacker = HealthService.get(owner)
	if not root or not attacker then
		return nil
	end
	-- Spawn point: root + offset in a frame facing the aim, pulled back if that point is in a wall.
	local frame = CFrame.lookAt(root.Position, root.Position + aim)
	local origin = (frame * CFrame.new(def.SpawnOffset)).Position
	-- ...a WALL between the root and the muzzle, that is: decor does not count (QueryParams.shots).
	if workspace:Raycast(root.Position, origin - root.Position, QueryParams.shots()) then
		origin = root.Position
	end

	-- Never stopped by the owner or by allies (same team, friendly fire off).
	local ignore: { Instance } = { owner }
	for _, tagged in QueryParams.combatants() do
		local other = if tagged:IsA("Model") and tagged ~= owner then HealthService.get(tagged) else nil
		if other and not HealthService.canHurt(attacker, other) then
			table.insert(ignore, tagged)
		end
	end

	local shotParams = RaycastParams.new()
	shotParams.FilterType = Enum.RaycastFilterType.Exclude
	shotParams.FilterDescendantsInstances = ignore
	-- The arrow's own sweep belongs to "Shots", so decor never stops it. This is the fix for
	-- QUINN's camp finding (2.12): the tent panels are CanQuery = false, which a raycast ignores.
	shotParams.CollisionGroup = CombatConfig.CollisionGroups.Shots

	-- Per-player cap: over it, the oldest goes.
	local list = byOwner[owner]
	if not list then
		list = {}
		byOwner[owner] = list
	end
	while #list >= def.MaxInFlight do
		local oldest = shots[list[1]]
		if oldest then
			finish(oldest, "cap")
		else
			table.remove(list, 1)
		end
	end

	nextId += 1
	local shot: Shot = {
		id = nextId,
		owner = owner,
		ownerPlayer = attacker.player,
		actionId = actionId,
		position = origin,
		direction = aim.Unit,
		speed = def.Speed,
		range = def.Range,
		traveled = 0,
		pierceLeft = def.Pierce,
		damage = damage,
		damageMultiplier = 1,
		tags = {},
		guardable = extra.guardable,
		charged = extra.charged,
		status = extra.status,
		net = def.Net,
		hit = {},
		ignore = ignore,
		params = shotParams,
	}
	shots[shot.id] = shot
	table.insert(list, shot.id)
	Remotes.fireAll("CombatEvent", "Projectile", {
		id = shot.id,
		origin = origin,
		direction = shot.direction,
		speed = shot.speed,
		lifetime = shot.range / shot.speed,
		net = def.Net ~= nil,
		actionId = actionId,
		owner = owner, -- the shooter (cosmetic only: ArcherFX colours and owns its arrows)
	})
	pointBlank(shot, root.Position, origin)
	return shot.id
end

local function hitCombatant(shot: Shot, target: HealthService.Combatant)
	local attacker = HealthService.get(shot.owner)
	if shot.net then
		-- Net: roots the target (it still attacks). The boss and other "CannotBeStaggered" models
		-- are immune; a netted flyer is pulled to the floor by the creature AI.
		if target.model:GetAttribute("CannotBeStaggered") == true then
			CombatLog.line(shot.owner, target.model, shot.actionId, 0, "net skipped:immune")
		elseif StatusService.apply(target.model, "Rooted", shot.net) then
			CombatLog.line(shot.owner, target.model, shot.actionId, 0, `netted {shot.net}s`)
		end
		return
	end
	local damage = math.round(shot.damage * shot.damageMultiplier)
	local info: HealthService.DamageInfo = {
		attacker = shot.owner,
		attackerPlayer = if attacker then attacker.player else nil,
		actionId = shot.actionId,
		guardable = shot.guardable,
		charged = shot.charged,
		direct = true,
	}
	local applied = HealthService.applyDamage(target.model, damage, info)
	local notes = if shot.damageMultiplier ~= 1 then ` x{shot.damageMultiplier}` else ""
	CombatLog.line(shot.owner, target.model, shot.actionId, applied, `hit arrow{notes}`)
	local status = shot.status
	if status and info.guardResult == nil and target.alive and not target.downed then
		StatusService.applyOnHit(target.model, status)
	end
	for _, hook in hitHooks do
		local ok, err = pcall(function()
			hook(shot, target)
		end)
		if not ok then
			warn(`ProjectileService: hit hook failed: {err}`)
		end
	end
end

function pointBlank(shot: Shot, chest: Vector3, origin: Vector3)
	local settings = CombatConfig.ProjectilePointBlank
	local offset = origin - chest
	local length = math.max(offset.Magnitude, settings.MinLength)
	local box = CFrame.lookAt(chest, chest + shot.direction) * CFrame.new(0, 0, -length / 2)
	local parts = workspace:GetPartBoundsInBox(
		box,
		Vector3.new(settings.Width, settings.Width, length),
		QueryParams.combatantsOnly()
	)
	local ignored: { [Instance]: boolean } = {}
	for _, instance in shot.ignore do
		ignored[instance] = true -- the shooter and allies (team rules), as for the flying arrow
	end
	local victims: { HealthService.Combatant } = {}
	local seen: { [Model]: boolean } = {}
	for _, part in parts do
		local combatant = HealthService.findFromPart(part)
		if combatant and not seen[combatant.model] and not ignored[combatant.model] then
			seen[combatant.model] = true
			table.insert(victims, combatant)
		end
	end
	table.sort(victims, function(a, b): boolean
		return (a.model:GetPivot().Position - chest).Magnitude < (b.model:GetPivot().Position - chest).Magnitude
	end)
	for _, combatant in victims do
		if not shots[shot.id] then
			return
		end
		table.insert(shot.ignore, combatant.model) -- the flying arrow never meets it again
		shot.params:AddToFilter(combatant.model)
		if not combatant.alive or combatant.downed or shot.hit[combatant.model] then
			continue
		end
		shot.hit[combatant.model] = true
		hitCombatant(shot, combatant)
		shot.pierceLeft -= 1
		if shot.pierceLeft < 0 or shot.net then
			finish(shot, "spent (point blank)")
			return
		end
	end
end

local function step(dt: number)
	if next(shots) == nil then
		return -- nothing in flight: no clone, no work
	end
	local started = Perf.start()
	for _, shot in table.clone(shots) do
		if not shots[shot.id] then
			continue
		end
		if shot.owner.Parent == nil then
			finish(shot, "owner gone")
			continue
		end
		local remaining = math.min(shot.speed * dt, shot.range - shot.traveled)
		local guard = 0
		while remaining > 0 and shots[shot.id] and guard < 8 do
			guard += 1
			local from = shot.position
			local result = workspace:Raycast(from, shot.direction * remaining, shot.params)
			local to = if result then result.Position else from + shot.direction * remaining
			for _, hook in hooks do
				local ok, err = pcall(function()
					hook(shot, from, to)
				end)
				if not ok then
					warn(`ProjectileService: segment hook failed: {err}`)
				end
			end
			local moved = (to - from).Magnitude
			shot.position = to
			shot.traveled += moved
			remaining -= moved
			if not result then
				break
			end
			local combatant = HealthService.findFromPart(result.Instance)
			if not combatant then
				-- Walls stop every arrow, whatever pierce is left. The part's name is the whole
				-- diagnosis when a shot "does nothing", so say what it was (Studio, Debug only).
				if CombatLog.hitsOn() then
					CombatLog.line(shot.owner, result.Instance, shot.actionId, 0, "arrow stopped by the world")
				end
				finish(shot, "world")
				break
			end
			table.insert(shot.ignore, combatant.model) -- never stopped twice by the same model
			shot.params:AddToFilter(combatant.model)
			if not combatant.alive or combatant.downed or shot.hit[combatant.model] then
				if CombatLog.hitsOn() then
					local why = if shot.hit[combatant.model] then "already hit" else "dead or downed"
					CombatLog.line(shot.owner, combatant.model, shot.actionId, 0, `arrow passed:{why}`)
				end
				continue
			end
			shot.hit[combatant.model] = true
			hitCombatant(shot, combatant)
			shot.pierceLeft -= 1
			if shot.pierceLeft < 0 or shot.net then
				finish(shot, "spent")
				break
			end
			shot.position += shot.direction * 0.05
		end
		if shots[shot.id] and shot.traveled >= shot.range - 1e-3 then
			finish(shot, "range") -- end of its life: nothing more is damaged
		end
	end
	Perf.stop("Projectiles", started)
end

function ProjectileService.start()
	HealthService.onDied(function(combatant: HealthService.Combatant)
		ProjectileService.clearOwner(combatant.model)
	end)
	HealthService.onDowned(function(combatant: HealthService.Combatant)
		ProjectileService.clearOwner(combatant.model)
	end)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		ProjectileService.clearOwner(combatant.model)
	end)
	RunService.Heartbeat:Connect(step)
	Perf.gauge("shots", function(): number
		local count = 0
		for _ in shots do
			count += 1
		end
		return count
	end)
end

return ProjectileService

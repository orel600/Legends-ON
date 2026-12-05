--!strict
-- The mage's lingering magic, all server-owned (mage-kit-v1 "Server rules"):
--   * Wall: one per mage (a new one replaces the old). Placed at the surface along the aim within
--     PlaceRange, on walkable ground, inside the caster's room. Entry damage once per enemy per wall
--     (carried over when the mage replaces the wall), then a damage tick while inside. With
--     ArmorAnswer = WallStaggerAndShatter the entry also Staggers (CannotBeStaggered respected).
--     Element ColdOnly: an ice wall that also slows.
--   * Cold: an area query when cast: Slowed (refreshes, never deepens); a Staggered target becomes
--     Frozen (CannotBeStaggered respected, so the boss is slowed but never frozen).
--   * Slow areas (blink B's trail) and burns (an arrow through a fire wall).
--   * Arrow x wall: a shot whose segment crosses a live wall owned by ANOTHER player gains the
--     wall multiplier once; on hit it burns (fire) or chills (cold).
-- THE rule: walls, ticks and burns only APPLY states; they never consume Frozen, Lifted or a co-op
-- window (their damage is never "direct" and never "charged").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local MageKitConfig = require(ReplicatedStorage.Shared.Config.MageKitConfig)
local ActionState = require(script.Parent.ActionState)
local ArenaService = require(script.Parent.ArenaService)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local QueryParams = require(script.Parent.QueryParams)
local MovementService = require(script.Parent.MovementService)
local ProjectileService = require(script.Parent.ProjectileService)
local Remotes = require(script.Parent.Remotes)
local StatusService = require(script.Parent.StatusService)

local Wall = MageKitConfig.Wall
local Cold = MageKitConfig.Cold

type WallRecord = {
	owner: Model,
	ownerPlayer: Player?,
	part: BasePart,
	cframe: CFrame,
	size: Vector3,
	element: string, -- "Fire" | "Cold"
	entered: { [Model]: boolean },
	expires: number,
}

type Burn = { untilTime: number, perTick: number, attacker: Model?, attackerPlayer: Player? }

local MageService = {}

local walls: { [Model]: WallRecord } = {} -- by owner (one wall per mage)
local burns: { [Model]: Burn } = {}
local folder: Folder? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

local function choices(): { [string]: any }
	return Kits.choicesFor("Mage")
end

local function hostile(owner: HealthService.Combatant, target: HealthService.Combatant): boolean
	return target.model ~= owner.model and target.alive and not target.downed and HealthService.canHurt(owner, target)
end

local function combatantParams(): OverlapParams
	return QueryParams.combatantsOnly() -- cached, read-only (the wall tick queries every TickSeconds)
end

-- Lingering damage: never direct, never charged, never guardable -> never consumes anything.
local function lingeringDamage(
	target: Model,
	amount: number,
	attacker: Model?,
	player: Player?,
	actionId: string
): number
	return HealthService.applyDamage(target, amount, {
		attacker = attacker,
		attackerPlayer = player,
		actionId = actionId,
		guardable = false,
		lingering = true,
	})
end

local function removeWall(owner: Model)
	local record = walls[owner]
	if record then
		walls[owner] = nil
		record.part:Destroy()
	end
end

-- The surface point for an area along `aim` within `range` from `root`, in the caster's room.
-- Returns nil (with a reason) if there is no walkable ground there.
local function areaPoint(root: BasePart, aim: Vector3, range: number): (Vector3?, string?)
	-- shots(), not world(): a tent or a bone pile must not make the area land short (decor is not
	-- a wall, and CanQuery alone does not keep it out of a raycast - CombatConfig.CollisionGroups).
	local hit = workspace:Raycast(root.Position, aim * range, QueryParams.shots())
	local point = if hit then hit.Position else root.Position + aim * range
	local ground = MovementService.groundY(point + Vector3.yAxis * 2)
	if not ground then
		return nil, "no ground there"
	end
	return Vector3.new(point.X, ground, point.Z), nil
end

local function roomOf(position: Vector3): number?
	for room = 1, ArenaService.ROOM_COUNT do
		if ArenaService.isInRoom(room, position, 2) then
			return room
		end
	end
	return nil
end

-- Places `owner`'s wall across the aim. Returns a rejection reason or nil.
function MageService.placeWall(owner: Model, aim: Vector3): string?
	local root = owner:FindFirstChild("HumanoidRootPart") or owner.PrimaryPart
	local combatant = HealthService.get(owner)
	if not root or not root:IsA("BasePart") or not combatant then
		return "no caster"
	end
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	local point, reason = areaPoint(root, aim, Wall.PlaceRange)
	if not point then
		return reason
	end
	local casterRoom = roomOf(root.Position)
	if casterRoom and not ArenaService.isInRoom(casterRoom, point, 2) then
		return "outside your room"
	end

	local element = if choices().Element == "ColdOnly" then "Cold" else "Fire"
	local size = Vector3.new(Wall.Length, Wall.Height, Wall.Thickness)
	local centre = point + Vector3.new(0, Wall.Height / 2, 0)
	local cframe = CFrame.lookAt(centre, centre + flat.Unit) -- length runs across the aim
	local part = Instance.new("Part")
	part.Name = `MageWall_{owner.Name}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = if element == "Fire" then MageKitConfig.Visuals.FireWallColor else MageKitConfig.Visuals.IceWallColor
	part.Transparency = 0.55
	part.Size = size
	part.CFrame = cframe
	part.Parent = folder

	-- A new wall replaces the old one; enemies that took entry damage from it don't take it again.
	local carried: { [Model]: boolean } = {}
	local old = walls[owner]
	if old then
		carried = old.entered
		removeWall(owner)
	end
	walls[owner] = {
		owner = owner,
		ownerPlayer = combatant.player,
		part = part,
		cframe = cframe,
		size = size,
		element = element,
		entered = carried,
		expires = now() + Wall.LifetimeSeconds,
	}
	CombatLog.line(owner, nil, "MageWall", 0, `wall placed ({element}, {Wall.LifetimeSeconds}s)`)
	return nil
end

-- Slows every enemy of `owner` within `radius` of `point` (refreshes, never deepens).
function MageService.slowArea(owner: Model, point: Vector3, radius: number, seconds: number)
	local caster = HealthService.get(owner)
	if not caster then
		return
	end
	for _, part in workspace:GetPartBoundsInRadius(point, radius, combatantParams()) do
		local target = HealthService.findFromPart(part)
		if target and hostile(caster, target) then
			StatusService.apply(target.model, "Slowed", seconds)
		end
	end
end

-- Cold.LandOnNearest (QUINN 12-05: the burst landed a fixed Range ahead, past the dummies): the nearest
-- hostile within Range in front of the aim (LandConeDot), on its floor. nil = none, use areaPoint.
local function coldPoint(root: BasePart, caster: HealthService.Combatant, aim: Vector3): Vector3?
	if not Cold.LandOnNearest then
		return nil
	end
	local flatAim = Vector3.new(aim.X, 0, aim.Z)
	if flatAim.Magnitude < 1e-3 then
		return nil
	end
	flatAim = flatAim.Unit
	local best: Vector3? = nil
	local bestDistance = math.huge
	local seen: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(root.Position, Cold.Range, combatantParams()) do
		local target = HealthService.findFromPart(part)
		if target and not seen[target.model] and hostile(caster, target) then
			seen[target.model] = true
			local at = target.model:GetPivot().Position
			local offset = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
			local distance = offset.Magnitude
			if distance <= Cold.Range and distance < bestDistance then
				if distance < 1e-3 or offset.Unit:Dot(flatAim) >= Cold.LandConeDot then
					best = at
					bestDistance = distance
				end
			end
		end
	end
	if not best then
		return nil
	end
	local ground = MovementService.groundY(best + Vector3.yAxis * 2)
	return if ground then Vector3.new(best.X, ground, best.Z) else nil
end

-- The cold burst: slows; a Staggered target becomes Frozen (not the CannotBeStaggered ones).
function MageService.cold(owner: Model, aim: Vector3): string?
	local root = owner:FindFirstChild("HumanoidRootPart") or owner.PrimaryPart
	local caster = HealthService.get(owner)
	if not root or not root:IsA("BasePart") or not caster then
		return "no caster"
	end
	local point = coldPoint(root, caster, aim) or areaPoint(root, aim, Cold.Range) or root.Position
	Remotes.fireAll("CombatEvent", "AreaMarker", {
		position = point,
		radius = Cold.Radius,
		duration = 0.5,
		color = MageKitConfig.Visuals.IceWallColor,
		fx = "ColdBurst", -- clients draw the frost orb + burst (MageSpellFX) instead of the flat disc
		caster = owner,
	})
	local seen: { [Model]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(point, Cold.Radius, combatantParams()) do
		local target = HealthService.findFromPart(part)
		if target and not seen[target.model] and hostile(caster, target) then
			seen[target.model] = true
			StatusService.apply(target.model, "Slowed", Cold.SlowSeconds)
			if StatusService.convertible(target.model) then -- Staggered, or its convert tail
				StatusService.clear(target.model, "Staggered")
				StatusService.clear(target.model, StatusService.CONVERT)
				ActionState.freeze(target.model, MageKitConfig.Frozen.Seconds)
				StatusService.apply(target.model, "Frozen", MageKitConfig.Frozen.Seconds)
				target.model:SetAttribute("FrozenBy", if caster.player then caster.player.UserId else 0)
				CombatLog.line(owner, target.model, "MageCold", 0, `frozen {MageKitConfig.Frozen.Seconds}s`)
			else
				CombatLog.line(owner, target.model, "MageCold", 0, `slowed {Cold.SlowSeconds}s`)
			end
		end
	end
	return nil
end

-- Collapse (mage signature, docs/concept/mage-signature-v1.md §6): a ring centred on the MAGE.
-- Order matters: (1) the single CENTRE target (nearest within CentreRange) takes a DIRECT hit, so it
-- may consume one state (a Frozen one shatters; the co-op bonus per CoopService); (2) every other
-- target in Radius takes AREA damage (consumes nothing); (3) the push outward; (4) Staggered on the
-- survivors, applied last so step 1 never reads it. Not charged: never breaks W6 armour.
-- Targets: hostile, within Radius horizontally, centre at most MaxTargetHeight above her feet.
function MageService.collapse(owner: Model, actionId: string): string?
	local C = MageKitConfig.Collapse
	local root = owner:FindFirstChild("HumanoidRootPart") or owner.PrimaryPart
	local caster = HealthService.get(owner)
	if not root or not root:IsA("BasePart") or not caster then
		return "no caster"
	end
	local origin = root.Position
	local feet = MovementService.groundY(origin) or (origin.Y - 3)
	local targets: { HealthService.Combatant } = {}
	local seen: { [Model]: boolean } = {}
	-- Per PART, not per pivot (QUINN 12-04: a W2 1.3 studs away was missed): a target is in when any of
	-- its parts is within Radius (flat, to the part's nearest side) and that part's BOTTOM is at most
	-- MaxTargetHeight above her feet, so a tall body or a high pivot still counts.
	local nearest, nearestWhy = math.huge, "no combatant part in the query"
	for _, part in workspace:GetPartBoundsInRadius(origin, C.Radius + C.MaxTargetHeight, combatantParams()) do
		local target = HealthService.findFromPart(part)
		if target and not seen[target.model] and target.alive and hostile(caster, target) then
			local p = part.Position
			local reach = math.max(part.Size.X, part.Size.Z) / 2
			local flat = math.max(0, Vector3.new(p.X - origin.X, 0, p.Z - origin.Z).Magnitude - reach)
			local bottom = p.Y - part.Size.Y / 2
			if flat <= C.Radius and bottom - feet <= C.MaxTargetHeight then
				seen[target.model] = true
				table.insert(targets, target)
			elseif flat < nearest then
				nearest = flat
				nearestWhy = `{target.model.Name} part {part.Name}: flat {math.floor(flat * 10) / 10}, `
					.. `bottom {math.floor((bottom - feet) * 10) / 10} above her feet`
			end
		end
	end
	-- Nothing in range (e.g. the wave cleared mid-hold): no cooldown spent (MAX 17.11).
	if #targets == 0 then
		ActionState.startCooldown(owner, actionId, 0)
		CombatLog.line(owner, nil, actionId, 0, `collapse hit nothing: cooldown refunded ({nearestWhy})`)
		return nil
	end
	-- (1) the centre target
	local centre: HealthService.Combatant? = nil
	local best = C.CentreRange
	for _, target in targets do
		local p = target.model:GetPivot().Position
		local flat = Vector3.new(p.X - origin.X, 0, p.Z - origin.Z).Magnitude
		if flat <= best then
			centre, best = target, flat
		end
	end
	local function info(direct: boolean): HealthService.DamageInfo
		return {
			attacker = owner,
			attackerPlayer = caster.player,
			actionId = actionId,
			guardable = false,
			direct = if direct then true else nil,
			ignoresGuard = true, -- the whole ring (centre too) ignores a front guard; never breaks it
		}
	end
	if centre then
		local applied = HealthService.applyDamage(centre.model, C.Damage, info(true))
		CombatLog.line(owner, centre.model, actionId, applied, "collapse centre (direct)")
	end
	-- (2) everyone else: area damage
	for _, target in targets do
		if target ~= centre then
			local applied = HealthService.applyDamage(target.model, C.Damage, info(false))
			CombatLog.line(owner, target.model, actionId, applied, "collapse ring (area)")
		end
	end
	-- (3) push outward, (4) Staggered on the survivors (a target the 70 damage killed gets neither)
	for _, target in targets do
		if not target.alive then
			CombatLog.line(owner, target.model, actionId, 0, "collapse: killed, no push / stagger")
		elseif
			target.model:GetAttribute(CombatConfig.CannotBeKnockedDownAttribute) == true
			or target.model:GetAttribute("CannotBeStaggered") == true
		then
			CombatLog.line(owner, target.model, actionId, 0, "collapse: immune to push and/or stagger")
		end
		if target.alive then
			local p = target.model:GetPivot().Position
			local out = Vector3.new(p.X - origin.X, 0, p.Z - origin.Z)
			if
				out.Magnitude > 0.01
				and target.model:GetAttribute(CombatConfig.CannotBeKnockedDownAttribute) ~= true
			then
				MovementService.moveTo(
					target.model,
					p + out.Unit * C.PushStuds,
					C.PushSeconds,
					0,
					ActionState.token(target.model)
				)
			end
		end
	end
	for _, target in targets do
		if target.alive and StatusService.stagger(target.model, C.StaggerSeconds) then
			CombatLog.line(owner, target.model, actionId, 0, `staggered {C.StaggerSeconds}s`)
		end
	end
	return nil
end

-- A burn: damage per tick for `seconds` (lingering: applies nothing, consumes nothing).
function MageService.burn(target: Model, seconds: number, perSecond: number, attacker: Model?, player: Player?)
	burns[target] = {
		untilTime = now() + seconds,
		perTick = perSecond * Wall.TickSeconds,
		attacker = attacker,
		attackerPlayer = player,
	}
end

-- Segment vs. the wall's box (slab test in the wall's own space).
local function segmentHitsBox(from: Vector3, to: Vector3, cframe: CFrame, size: Vector3): boolean
	local a = cframe:PointToObjectSpace(from)
	local b = cframe:PointToObjectSpace(to)
	local d = b - a
	local half = size / 2
	local tMin, tMax = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start = (a :: any)[axis] :: number
		local delta = (d :: any)[axis] :: number
		local extent = (half :: any)[axis] :: number
		if math.abs(delta) < 1e-6 then
			if start < -extent or start > extent then
				return false
			end
		else
			local t1 = (-extent - start) / delta
			local t2 = (extent - start) / delta
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tMin = math.max(tMin, t1)
			tMax = math.min(tMax, t2)
			if tMin > tMax then
				return false
			end
		end
	end
	return true
end

local function tick()
	local t = now()
	for owner, record in walls do
		if t >= record.expires or record.part.Parent == nil then
			removeWall(owner)
			continue
		end
		local caster = HealthService.get(owner)
		if not caster then
			continue
		end
		local seen: { [Model]: boolean } = {}
		local inside = workspace:GetPartBoundsInBox(record.cframe, record.size, combatantParams())
		for _, part in inside do
			local target = HealthService.findFromPart(part)
			if target and not seen[target.model] and hostile(caster, target) then
				seen[target.model] = true
				if not record.entered[target.model] then
					record.entered[target.model] = true
					local applied =
						lingeringDamage(target.model, Wall.EntryDamage, owner, record.ownerPlayer, "MageWall")
					CombatLog.line(owner, target.model, "MageWall", applied, "wall entry")
					if choices().ArmorAnswer == "WallStaggerAndShatter" then
						StatusService.stagger(target.model, Wall.EntryStaggerSeconds, Wall.EntryStaggerConvertSeconds)
					end
				else
					lingeringDamage(
						target.model,
						Wall.DamagePerSecond * Wall.TickSeconds,
						owner,
						record.ownerPlayer,
						"MageWall"
					)
				end
				if record.element == "Cold" then
					StatusService.apply(target.model, "Slowed", Wall.TickSeconds * 2)
				end
			end
		end
	end
	for target, burn in burns do
		local combatant = HealthService.get(target)
		if not combatant or not combatant.alive or t >= burn.untilTime then
			burns[target] = nil
		else
			lingeringDamage(target, burn.perTick, burn.attacker, burn.attackerPlayer, "Burn")
		end
	end
end

function MageService.start()
	local newFolder = Instance.new("Folder")
	newFolder.Name = "MageWalls"
	newFolder.Parent = workspace
	folder = newFolder

	-- Arrow x wall: crossing another player's live wall raises the shot once and tags it.
	ProjectileService.addSegmentHook(function(shot, from: Vector3, to: Vector3)
		if shot.tags.walled then
			return
		end
		for _, record in walls do
			if record.ownerPlayer ~= nil and record.ownerPlayer ~= shot.ownerPlayer then
				if segmentHitsBox(from, to, record.cframe, record.size) then
					shot.tags.walled = record.element
					shot.damageMultiplier *= Wall.ArrowMultiplier
					CombatLog.line(shot.owner, nil, shot.actionId, 0, `arrow through {record.element} wall`)
					return
				end
			end
		end
	end)
	ProjectileService.addHitHook(function(shot, target)
		if shot.tags.walled == "Fire" then
			MageService.burn(target.model, Wall.BurnSeconds, Wall.BurnDamagePerSecond, shot.owner, shot.ownerPlayer)
		elseif shot.tags.walled == "Cold" then
			StatusService.apply(target.model, "Slowed", Wall.ChillSeconds)
		end
	end)

	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		removeWall(combatant.model)
		burns[combatant.model] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if player.Character then
			removeWall(player.Character)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Wall.TickSeconds)
			local ok, err = pcall(function()
				tick()
			end)
			if not ok then
				warn(`MageService: tick failed: {err}`)
			end
		end
	end)
end

return MageService

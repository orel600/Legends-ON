--!strict
-- Startup validator: runs once at server start, WARNS (never errors) with one line per problem,
-- then prints "Validator: N warnings". Catches a bad config edit or a bad model import at once.
-- PrimaryPart is required for Characters, Weapons and the Arrow (not Creatures).
-- Checks: WaveConfig creature slots, waves and spawn points; every kit; and, for every model
-- ModelInventory expects in ServerStorage.Models, whether what is there can be used (class,
-- PrimaryPart, feet pivot). A model that is simply MISSING is ModelInventory's one startup line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local ModelInventory = require(script.Parent.ModelInventory)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)

local Validator = {}

-- The creature SLOTS the waves need in WaveConfig (the models for them: ModelInventory).
local REQUIRED_CREATURES = { "W1", "W2", "W3", "W4", "W5", "W6", "W7", "W8", "W9", "W10" }

local FEET_TOLERANCE = 0.1 -- a character's pivot may sit this fraction of its height off its bottom

local count = 0

local function warnLine(message: string)
	count += 1
	warn(`[Validator] {message}`)
end

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- `where.field` must be a number > 0 (or >= 0 with allowZero). Missing optional fields pass.
local function positive(where: string, t: { [string]: any }, field: string, optional: boolean?, allowZero: boolean?)
	local value = t[field]
	if value == nil then
		if not optional then
			warnLine(`{where}: {field} is missing`)
		end
		return
	end
	if not isNumber(value) then
		warnLine(`{where}: {field} must be a number (got {typeof(value)})`)
	elseif allowZero and value < 0 then
		warnLine(`{where}: {field} must be >= 0 (got {value})`)
	elseif not allowZero and value <= 0 then
		warnLine(`{where}: {field} must be > 0 (got {value})`)
	end
end

local function fraction(where: string, t: { [string]: any }, field: string)
	local value = t[field]
	if value ~= nil and (not isNumber(value) or value < 0 or value > 1) then
		warnLine(`{where}: {field} must be between 0 and 1 (got {value})`)
	end
end

local function positiveSize(where: string, value: any)
	if typeof(value) ~= "Vector3" then
		warnLine(`{where} must be a Vector3 (got {typeof(value)})`)
	elseif value.X <= 0 or value.Y <= 0 or value.Z <= 0 then
		warnLine(`{where} must be positive on every axis (got {value})`)
	end
end

local function needs(where: string, t: { [string]: any }, role: string, fields: { string })
	for _, field in fields do
		if t[field] == nil then
			warnLine(`{where}: role {role} needs {field}`)
		end
	end
end

-- ── WaveConfig ─────────────────────────────────────────────────────────

local ROLE_NEEDS: { [string]: { string } } = {
	Spitter = { "PreferredRange" },
	Charger = { "ChargeTelegraphSeconds", "ChargeSpeedScale", "ChargeDistance", "ChargeTriggerRange" },
	Flyer = { "HoverHeight", "DiveCooldown" },
	Splitter = { "SplitInto" },
	Armored = { "ArmorPercent" },
	Grabber = { "HoldSeconds" },
	Buffer = { "AuraRadius", "AuraShieldPercent" },
	Elite = { "GuardPercent", "GuardArcDegrees" },
}

local function checkCreatures()
	local types = WaveConfig.CreatureTypes :: { [string]: any }
	for _, typeId in REQUIRED_CREATURES do
		if not types[typeId] then
			warnLine(`WaveConfig.CreatureTypes.{typeId} is missing`)
		end
	end
	for typeId, def in types do
		local where = `WaveConfig.CreatureTypes.{typeId}`
		if type(def.Role) ~= "string" then
			warnLine(`{where}: Role is missing`)
		elseif def.Role ~= "SwarmBiter" and def.Role ~= "Boss" and not ROLE_NEEDS[def.Role] then
			warnLine(`{where}: unknown Role "{def.Role}"`)
		else
			local roleNeeds = ROLE_NEEDS[def.Role]
			if roleNeeds then
				needs(where, def, def.Role, roleNeeds)
			end
		end
		for _, field in
			{ "MaxHealth", "AttackInterval", "MoveSpeedScale", "AggroRange", "LeashRange", "AttackRange", "HeadSize" }
		do
			positive(where, def, field)
		end
		positive(where, def, "Damage", false, true)
		positive(where, def, "AttackWindup", false, true)
		for _, field in
			{
				"PreferredRange",
				"ChargeTelegraphSeconds",
				"ChargeSpeedScale",
				"ChargeDistance",
				"ChargeTriggerRange",
				"HoverHeight",
				"DiveCooldown",
				"HoldSeconds",
				"AuraRadius",
			}
		do
			positive(where, def, field, true)
		end
		positive(where, def, "PostDiveLowSeconds", true, true)
		fraction(where, def, "ArmorPercent")
		fraction(where, def, "AuraShieldPercent")
		fraction(where, def, "GuardPercent")
		local arc = def.GuardArcDegrees
		if arc ~= nil and (not isNumber(arc) or arc <= 0 or arc > 360) then
			warnLine(`{where}: GuardArcDegrees must be in (0, 360] (got {arc})`)
		end
		if isNumber(def.AggroRange) and isNumber(def.LeashRange) and def.LeashRange < def.AggroRange then
			warnLine(`{where}: LeashRange ({def.LeashRange}) is below AggroRange ({def.AggroRange})`)
		end
		for _, field in { "CanBeGrabbed", "CanBeStaggered", "CanBeKnockedDown" } do
			if type(def[field]) ~= "boolean" then
				warnLine(`{where}: {field} must be true or false`)
			end
		end
		positiveSize(`{where}.BodySize`, def.BodySize)
		-- The chase ring (DANA 2.12): a body needs room inside the creature's own reach. The preferred
		-- air gap (ChaseRingBodyGap) may give way to a short reach - small biters just stand a little
		-- closer - but if even the hard minimum (ChaseRingMinGap) does not fit, the creature would
		-- stand with its body inside the player. That is a config error, said by name at boot.
		-- Strictly greater: an exact tie fits (QUINN 3.12, W11 / W20 were flagged at 3.5 vs 3.5).
		local chase = WaveConfig.Ai
		if
			def.Role ~= "Spitter"
			and def.Role ~= "Flyer"
			and isNumber(def.AttackRange)
			and typeof(def.BodySize) == "Vector3"
		then
			-- Reach counts from AttackOrigin, which sits ahead of the centre on W3 / W13.
			local origin = def.AttackOrigin
			local forward = if typeof(origin) == "Vector3" then math.max(origin.Z, 0) else 0
			local floor = def.BodySize.X / 2 + chase.ChaseRingMinGap
			local ceiling = def.AttackRange + forward - chase.ChaseRingRangeSlack
			if floor > ceiling then
				warnLine(
					`{where}: this creature's reach has no room for its body - it stops no closer than `
						.. `{string.format("%.1f", floor)} (half-body + {chase.ChaseRingMinGap}) but must stand inside `
						.. `{string.format("%.1f", ceiling)} (AttackRange {def.AttackRange} + forward origin {forward} - {chase.ChaseRingRangeSlack}). `
						.. `Raise AttackRange or narrow BodySize.X.`
				)
			end
		end
		if def.AttackOrigin ~= nil and typeof(def.AttackOrigin) ~= "Vector3" then
			warnLine(`{where}: AttackOrigin must be a Vector3`)
		end
		if typeof(def.Color) ~= "Color3" then
			warnLine(`{where}: Color must be a Color3`)
		end
		local split = def.SplitInto
		if split then
			if not types[split.Type] then
				warnLine(`{where}: SplitInto.Type "{tostring(split.Type)}" is not a creature type`)
			end
			local counts = split.CountByPlayers
			if type(counts) ~= "table" or #counts == 0 then
				warnLine(`{where}: SplitInto.CountByPlayers must be a non-empty list`)
			else
				for i, n in counts do
					if type(n) ~= "number" or n < 0 or n % 1 ~= 0 then
						warnLine(`{where}: SplitInto.CountByPlayers[{i}] must be a whole number >= 0 (got {n})`)
					end
				end
			end
		end
		local leap = def.Leap
		if leap then
			local lw = `{where}.Leap`
			for _, field in { "MaxRange", "TellSeconds", "MaxDistance", "FlightSeconds", "Cooldown" } do
				positive(lw, leap, field)
			end
			for _, field in { "MinRange", "Height", "Damage", "KnockdownSeconds", "WaitSeconds" } do
				positive(lw, leap, field, false, true)
			end
			if isNumber(leap.MinRange) and isNumber(leap.MaxRange) and leap.MinRange >= leap.MaxRange then
				warnLine(`{lw}: MinRange ({leap.MinRange}) must be < MaxRange ({leap.MaxRange})`)
			end
			positiveSize(`{lw}.ImpactSize`, leap.ImpactSize)
		end
		local charge = def.Charge
		if charge then
			local cw = `{where}.Charge`
			for _, field in { "TelegraphSeconds", "SpeedScale", "Distance", "MaxRange", "Cooldown" } do
				positive(cw, charge, field)
			end
			for _, field in { "MinRange", "Damage" } do
				positive(cw, charge, field, false, true)
			end
			if isNumber(charge.MinRange) and isNumber(charge.MaxRange) and charge.MinRange >= charge.MaxRange then
				warnLine(`{cw}: MinRange ({charge.MinRange}) must be < MaxRange ({charge.MaxRange})`)
			end
			if def.Role == "Charger" then
				warnLine(`{cw}: a Charger already charges (its attack); Charge is for other roles`)
			end
		end
		local ranged = def.Ranged
		if ranged then
			local rw = `{where}.Ranged`
			for _, field in { "MaxRange", "TellSeconds", "Cooldown" } do
				positive(rw, ranged, field)
			end
			for _, field in { "MinRange", "Damage" } do
				positive(rw, ranged, field, false, true)
			end
			if isNumber(ranged.MinRange) and isNumber(ranged.MaxRange) and ranged.MinRange >= ranged.MaxRange then
				warnLine(`{rw}: MinRange ({ranged.MinRange}) must be < MaxRange ({ranged.MaxRange})`)
			end
			-- Inside its own swing's reach the poke would REPLACE the swing instead of covering distance.
			if isNumber(ranged.MinRange) and isNumber(def.AttackRange) and ranged.MinRange < def.AttackRange then
				warnLine(
					`{rw}: MinRange ({ranged.MinRange}) is inside AttackRange ({def.AttackRange}): it would poke instead of swinging`
				)
			end
			if def.Role == "Spitter" then
				warnLine(`{rw}: a Spitter already shoots (its attack); Ranged is for other roles`)
			end
		end
		positive(where, def, "GapCloseMaxRise", true, true)
		local spawner = def.Spawner
		if spawner and not types[spawner.Type] then
			warnLine(`{where}.Spawner: Type "{tostring(spawner.Type)}" is no creature type`)
		end
		if def.PartnerGroup and not def.Enrage then
			warnLine(`{where}: PartnerGroup without Enrage (it never reacts to its partner)`)
		end
		local phases = def.Phases
		if phases then
			local previous = 1
			for i, phase in phases do
				local pw = `{where}.Phases[{i}]`
				local at = phase.AtFraction
				if not isNumber(at) or at <= 0 or at >= previous then
					warnLine(`{pw}: AtFraction must be in (0, {previous}) and below the phase before (got {at})`)
				else
					previous = at
				end
				positive(pw, phase, "PauseSeconds", false, true)
				if phase.EnableLeap and not def.Leap then
					warnLine(`{pw}: EnableLeap but the type has no Leap`)
				end
				if phase.EnableCharge and not def.Charge then
					warnLine(`{pw}: EnableCharge but the type has no Charge`)
				end
				local summon = phase.Summon
				if summon and not types[summon.Type] then
					warnLine(`{pw}: Summon.Type "{tostring(summon.Type)}" is no creature type`)
				end
				local interval = phase.AttackInterval
				if interval ~= nil and isNumber(def.AttackWindup) then
					-- same floor as every creature: windup + active 0.1 + recovery 0.4
					if not isNumber(interval) or interval < def.AttackWindup + 0.5 then
						warnLine(`{pw}: AttackInterval must be >= AttackWindup + 0.5 (got {interval})`)
					end
				end
			end
		end
	end
	for typeId in ModelSwapConfig.CreatureVisualSize do
		if not types[typeId] then
			warnLine(`ModelSwapConfig.CreatureVisualSize.{typeId}: no such creature type`)
		end
	end
	for typeId, cousin in ModelSwapConfig.CreatureVisualOf :: { [string]: string } do
		if not types[typeId] or not types[cousin] then
			warnLine(`ModelSwapConfig.CreatureVisualOf.{typeId} = {cousin}: no such creature type`)
		end
	end
	-- Stages: in order, back to back, covering every wave exactly once.
	local expected = 1
	for i, stage in WaveConfig.Stages do
		if stage.FirstWave ~= expected or stage.LastWave < stage.FirstWave then
			warnLine(
				`WaveConfig.Stages[{i}]: waves {stage.FirstWave}-{stage.LastWave}, expected to start at {expected}`
			)
		end
		expected = stage.LastWave + 1
	end
	if expected ~= #WaveConfig.Waves + 1 then
		warnLine(`WaveConfig.Stages end at wave {expected - 1}, but there are {#WaveConfig.Waves} waves`)
	end
end

local function checkSpawnPoints(roomCount: number)
	local half = ArenaConfig.RoomSize / 2
	local spawnPoints = WaveConfig.SpawnPoints :: { [string]: any }
	local used: { [string]: boolean } = {}
	for index, wave in WaveConfig.Waves :: { any } do
		local where = `WaveConfig.Waves[{index}]`
		if not isNumber(wave.Room) or wave.Room < 1 or wave.Room > roomCount or wave.Room % 1 ~= 0 then
			warnLine(`{where}: Room must be 1..{roomCount} (got {wave.Room})`)
		end
		if type(wave.SpawnGroups) ~= "table" or #wave.SpawnGroups == 0 then
			warnLine(`{where}: has no SpawnGroups`)
			continue
		end
		for groupIndex, group in wave.SpawnGroups do
			local gw = `{where}.SpawnGroups[{groupIndex}]`
			if not (WaveConfig.CreatureTypes :: any)[group.Type] then
				warnLine(`{gw}: Type "{tostring(group.Type)}" is not a creature type`)
			end
			local counts = group.CountByPlayers
			if type(counts) ~= "table" or #counts == 0 then
				warnLine(`{gw}: CountByPlayers is empty`)
			else
				for i, n in counts do
					if not isNumber(n) or n < 0 or n % 1 ~= 0 then
						warnLine(`{gw}: CountByPlayers[{i}] must be a whole number >= 0 (got {n})`)
					end
				end
			end
			local speeds = group.MoveSpeedScaleByPlayers
			if speeds ~= nil then
				if type(speeds) ~= "table" or #speeds == 0 then
					warnLine(`{gw}: MoveSpeedScaleByPlayers must be a non-empty list`)
				else
					for i, n in speeds do
						if not isNumber(n) or n <= 0 then
							warnLine(`{gw}: MoveSpeedScaleByPlayers[{i}] must be > 0 (got {n})`)
						end
					end
				end
			end
			local healths = group.MaxHealthByPlayers
			if healths ~= nil then
				if type(healths) ~= "table" or #healths == 0 then
					warnLine(`{gw}: MaxHealthByPlayers must be a non-empty list`)
				else
					for i, n in healths do
						if not isNumber(n) or n <= 0 then
							warnLine(`{gw}: MaxHealthByPlayers[{i}] must be > 0 (got {n})`)
						end
					end
				end
			end
			positive(gw, group, "DelaySeconds", false, true)
			positive(gw, group, "HealthScalePerExtraPlayer", false, true)
			local tag = group.SpawnPointTag
			if type(tag) ~= "string" or not spawnPoints[tag] then
				warnLine(`{gw}: SpawnPointTag "{tostring(tag)}" has no entry in WaveConfig.SpawnPoints`)
			else
				used[tag] = true
			end
		end
	end
	for tag, points in spawnPoints do
		if type(points) ~= "table" or #points == 0 then
			warnLine(`WaveConfig.SpawnPoints.{tag}: has no spawn points`)
			continue
		end
		for i, point in points do
			local where = `WaveConfig.SpawnPoints.{tag}[{i}]`
			if typeof(point.Offset) ~= "Vector3" then
				warnLine(`{where}: Offset must be a Vector3`)
				continue
			end
			positive(where, point, "Radius", false, true)
			local radius = if isNumber(point.Radius) then point.Radius else 0
			if math.abs(point.Offset.X) + radius > half.X or math.abs(point.Offset.Z) + radius > half.Z then
				warnLine(`{where}: Offset {point.Offset} (radius {radius}) reaches outside the room`)
			end
		end
	end
	for tag in used do
		local points = spawnPoints[tag]
		if type(points) == "table" and #points == 0 then
			warnLine(`WaveConfig.SpawnPoints.{tag}: used by a wave but empty`)
		end
	end
end

-- ── kits ───────────────────────────────────────────────────────────────

local function checkAction(where: string, id: string?)
	if id == nil then
		return
	end
	if not Actions.get(id) then
		warnLine(`{where}: action "{id}" does not exist`)
	end
end

local function checkKits()
	local names = ModelSwapConfig.CharacterModelNames :: { [string]: string }
	local all = Kits.all()
	for kitName in names do
		if not all[kitName] then
			warnLine(`Kits: "{kitName}" (in ModelSwapConfig.CharacterModelNames) is not a kit`)
		end
	end
	for kitName, kit in all do
		local where = `Kit {kitName}`
		local k = kit :: any
		positive(where, k, "MaxHealth")
		positive(where, k, "WalkSpeedMultiplier")
		if not names[kitName] then
			warnLine(`{where}: no entry in ModelSwapConfig.CharacterModelNames`)
		end
		local bindings = kit.Bindings
		if type(bindings) ~= "table" then
			warnLine(`{where}: Bindings missing`)
		else
			for _, slot in { "Basic", "Charge", "Special" } do
				local id = (bindings :: any)[slot]
				if type(id) ~= "string" then
					warnLine(`{where}: Bindings.{slot} is missing`)
				else
					checkAction(`{where}.Bindings.{slot}`, id)
				end
			end
			checkAction(`{where}.Bindings.Throw`, bindings.Throw)
			checkAction(`{where}.Bindings.Escape`, bindings.Escape)
		end
		for _, id in (k.Loadout or {}) :: { string } do
			checkAction(`{where}.Loadout`, id)
		end
		for id, action in (k.Actions or {}) :: { [string]: any } do
			local aw = `{where}.Actions.{id}`
			local a = action :: any
			for _, field in { "Windup", "Active", "Recovery", "Cooldown", "Damage", "Range", "MaxTargets" } do
				positive(aw, a, field, false, true)
			end
			if type(a.DisplayName) ~= "string" or a.DisplayName == "" then
				warnLine(`{aw}: DisplayName is missing`)
			end
		end
		local options = Kits.optionsFor(kitName)
		if options then
			local ok, choices = pcall(Kits.choicesFor, kitName)
			if not ok then
				warnLine(`{where}: choices could not be read ({choices})`)
			else
				for key, allowed in options do
					local value = (choices :: any)[key]
					if value == nil then
						warnLine(`{where}: choice {key} is not set`)
					elseif not table.find(allowed, value) then
						warnLine(
							`{where}: choice {key} = "{tostring(value)}" is not one of {table.concat(allowed, ", ")}`
						)
					end
				end
			end
		end
	end
end

-- ── imported models ────────────────────────────────────────────────────

-- needsPrimary = false for creatures: their swap fits by bounding box (MAX 17.11).
local function checkModels()
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	if not root then
		warnLine(
			`ServerStorage.{ModelSwapConfig.RootFolder} is missing: every creature, character and weapon uses its placeholder`
		)
		return
	end
	-- A MISSING model is ModelInventory's one startup line, not a warning each. Here: only the ones
	-- that ARE in the place but cannot be used as they are.
	for _, item in ModelInventory.expected() do
		local found = ModelInventory.instance(item)
		if not found then
			continue
		end
		local where = ModelInventory.pathText(item)
		if not ModelInventory.isUsable(item, found) then
			warnLine(`{where}: is a {found.ClassName}, expected a Model`)
			continue
		end
		if not found:IsA("Model") then
			continue -- a single Part where that is allowed (props, armour pieces)
		end
		local model: Model = found
		if item.NeedsPrimaryPart and not model.PrimaryPart then
			warnLine(`{where}: has no PrimaryPart`)
		end
		if item.FeetPivot then
			-- Pivot at the feet: within FEET_TOLERANCE of the height from the bounding box bottom.
			local box, size = model:GetBoundingBox()
			local bottom = box.Position.Y - size.Y / 2
			local offset = model:GetPivot().Position.Y - bottom
			if size.Y > 0 and math.abs(offset) > size.Y * FEET_TOLERANCE then
				warnLine(`{where}: pivot is {string.format("%.2f", offset)} studs above its bottom (want the feet)`)
			end
		end
	end
end

-- ── run ────────────────────────────────────────────────────────────────

function Validator.run(roomCount: number): number
	count = 0
	local sections: { { name: string, run: () -> () } } = {
		{ name = "creatures", run = checkCreatures },
		{
			name = "waves and spawn points",
			run = function()
				checkSpawnPoints(roomCount)
			end,
		},
		{ name = "kits", run = checkKits },
		{ name = "models", run = checkModels },
	}
	for _, section in sections do
		local ok, err = pcall(function()
			section.run()
		end)
		if not ok then
			warnLine(`{section.name} check crashed: {err}`)
		end
	end
	print(`Validator: {count} warnings`)
	return count
end

return Validator

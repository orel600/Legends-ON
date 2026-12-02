--!strict
-- Stage 3 creature abilities (WaveConfig creature fields; numbers live there):
--   OnDeathBlast  explodes TellSeconds after dying (marked circle), hurting PLAYERS in Radius
--   HealPulse     every IntervalSeconds heals the OTHER living creatures within Radius by Amount
--   Blink         Behind: reappears behind a target; Away: jumps away when a target comes close
--   Mortar        a shell at the nearest player's spot: a marked circle, then the hit after DelaySeconds
--   Spawner       hatches Type next to itself while fewer than MaxAlive of its own brood live
-- One server loop over the living creatures. Server-authoritative: players see markers and tells
-- (the existing "AreaMarker" and "CreatureTell" combat events), the server decides every hit.
-- Nothing runs while the director / creatures are frozen or the creature is busy (not Idle).

local Players = game:GetService("Players")

local ActionState = require(script.Parent.ActionState)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)
local RingLimit = require(script.Parent.RingLimit)

type Creature = CreatureService.Creature

local TICK = 0.2
local FALL_DEPTH = 12 -- same depth the director uses for "in the room"
local HIT_HEIGHT = 7 -- a marked circle hits players whose feet are within this of its height
local ENRAGED_MORTAR_SCALE = 0.6 -- an enraged mortar fires this much sooner
local COLORS = {
	Blast = Color3.fromRGB(255, 90, 30),
	Mortar = Color3.fromRGB(255, 50, 50),
	Heal = Color3.fromRGB(90, 230, 120),
}

type State = {
	nextHeal: number,
	nextBlink: number,
	nextMortar: number,
	nextSpawn: number,
	blinking: boolean,
	brood: { Model },
}

local states: { [Model]: State } = {}

local Stage3Abilities = {}

local function now(): number
	return os.clock()
end

local function stateOf(creature: Creature): State
	local state = states[creature.model]
	if not state then
		local t = now()
		state = {
			-- first use comes one interval after spawning, not at once
			nextHeal = t + (if creature.def.HealPulse then creature.def.HealPulse.IntervalSeconds else 0),
			nextBlink = t + (if creature.def.Blink then creature.def.Blink.Cooldown * 0.5 else 0),
			nextMortar = t + (if creature.def.Mortar then creature.def.Mortar.Cooldown * 0.5 else 0),
			nextSpawn = t + (if creature.def.Spawner then creature.def.Spawner.IntervalSeconds * 0.5 else 0),
			blinking = false,
			brood = {},
		}
		states[creature.model] = state
	end
	return state
end

-- Living, standing player characters inside `room`.
local function playersInRoom(room: number): { Model }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local combatant = if character then HealthService.get(character) else nil
		if
			character
			and combatant
			and combatant.alive
			and not combatant.downed
			and ArenaService.isInRoom(room, character:GetPivot().Position, FALL_DEPTH)
		then
			table.insert(list, character)
		end
	end
	return list
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function nearestPlayer(creature: Creature, maxRange: number): (Model?, number)
	local from = creature.root.Position
	local best: Model? = nil
	local bestDistance = math.huge
	for _, character in playersInRoom(creature.room) do
		local distance = flatDistance(character:GetPivot().Position, from)
		if distance <= maxRange and distance < bestDistance then
			best, bestDistance = character, distance
		end
	end
	return best, bestDistance
end

local function groundAt(room: number, position: Vector3): number
	return MovementService.groundY(position + Vector3.yAxis * 15) or ArenaService.surfaceY(room, position)
end

-- A marked circle on the ground, then (after `delay`) damage to every player whose feet are inside it.
local function strike(
	room: number,
	centre: Vector3,
	radius: number,
	delay: number,
	damage: number,
	actionId: string,
	color: Color3
)
	local ground = groundAt(room, centre)
	local spot = Vector3.new(centre.X, ground, centre.Z)
	Remotes.fireAll("CombatEvent", "AreaMarker", { position = spot, radius = radius, duration = delay, color = color })
	task.delay(delay, function()
		for _, character in playersInRoom(room) do
			local feet = character:GetPivot().Position - Vector3.yAxis * 3
			if flatDistance(feet, spot) <= radius and math.abs(feet.Y - spot.Y) <= HIT_HEIGHT then
				HealthService.applyDamage(character, damage, { actionId = actionId, guardable = false })
			end
		end
	end)
end

local function heal(creature: Creature, state: State)
	local pulse = creature.def.HealPulse
	if not pulse or now() < state.nextHeal then
		return
	end
	state.nextHeal = now() + pulse.IntervalSeconds
	local centre = creature.root.Position
	local healed = 0
	CreatureService.forEachAlive(function(other: Creature)
		if other ~= creature and (other.root.Position - centre).Magnitude <= pulse.Radius then
			healed += HealthService.heal(other.model, pulse.Amount)
		end
	end)
	if healed > 0 then
		Remotes.fireAll("CombatEvent", "AreaMarker", {
			position = Vector3.new(centre.X, groundAt(creature.room, centre), centre.Z),
			radius = pulse.Radius,
			duration = 0.6,
			color = COLORS.Heal,
		})
	end
end

local function mortar(creature: Creature, state: State)
	local shell = creature.def.Mortar
	if not shell or now() < state.nextMortar then
		return
	end
	local target = nearestPlayer(creature, shell.Range)
	if not target then
		return
	end
	local scale = if creature.model:GetAttribute("Enraged") then ENRAGED_MORTAR_SCALE else 1
	state.nextMortar = now() + shell.Cooldown * scale
	strike(
		creature.room,
		target:GetPivot().Position,
		shell.Radius,
		shell.DelaySeconds,
		shell.Damage,
		`{creature.typeId}_Mortar`,
		COLORS.Mortar
	)
end

local function blink(creature: Creature, state: State)
	local def = creature.def
	local jump = def.Blink
	if not jump or state.blinking or now() < state.nextBlink then
		return
	end
	local target, distance = nearestPlayer(creature, jump.MaxRange)
	if not target or distance < jump.MinRange then
		return
	end
	state.blinking = true
	state.nextBlink = now() + jump.Cooldown
	Remotes.fireAll("CombatEvent", "CreatureTell", { model = creature.model, seconds = jump.TellSeconds })
	task.delay(jump.TellSeconds, function()
		state.blinking = false
		local targetCombatant = HealthService.get(target)
		local gone = not creature.alive or not creature.model.Parent
		if gone or not target.Parent or not targetCombatant or not targetCombatant.alive then
			return
		end
		local targetPosition = target:GetPivot().Position
		local from = creature.root.Position
		local goal: Vector3
		if jump.Mode == "Behind" then
			goal = (target:GetPivot() * CFrame.new(0, 0, jump.Distance)).Position -- +Z = behind it
		else
			local away = Vector3.new(from.X - targetPosition.X, 0, from.Z - targetPosition.Z)
			local direction = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, -1)
			goal = from + direction * jump.Distance
		end
		-- A blink is a teleport, so the ring has to be applied to the DESTINATION: "Away" from a
		-- player standing at the ring's edge used to put W28 outside the fire, 28 studs at a time
		-- (QUINN 2.12). Clamped before the room clamp, so the room still has the last word.
		local inside = ArenaService.clampToRoom(creature.room, RingLimit.clamp(goal), 5)
		local ground = groundAt(creature.room, inside)
		local spot = Vector3.new(inside.X, ground + def.BodySize.Y / 2 + 0.2, inside.Z)
		local look = Vector3.new(targetPosition.X, spot.Y, targetPosition.Z)
		creature.model:PivotTo(if (look - spot).Magnitude > 0.01 then CFrame.lookAt(spot, look) else CFrame.new(spot))
		if not creature.root.Anchored then
			creature.root.AssemblyLinearVelocity = Vector3.zero
		end
		creature.pathState = nil
		creature.progressPosition = creature.root.Position
		creature.progressAt = os.clock()
	end)
end

local function hatch(creature: Creature, state: State)
	local spawner = creature.def.Spawner
	if not spawner or now() < state.nextSpawn then
		return
	end
	state.nextSpawn = now() + spawner.IntervalSeconds
	local living = {}
	for _, child in state.brood do
		local combatant = HealthService.get(child)
		if child.Parent and combatant and combatant.alive then
			table.insert(living, child)
		end
	end
	state.brood = living
	local room = math.min(spawner.PerPulse, spawner.MaxAlive - #living)
	local centre = creature.root.Position
	for i = 1, room do
		local angle = math.random() * math.pi * 2
		local flat = centre + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (creature.def.BodySize.X / 2 + 2)
		local inside = ArenaService.clampToRoom(creature.room, flat, 4)
		local spot = Vector3.new(inside.X, groundAt(creature.room, inside), inside.Z)
		local child = CreatureService.spawn(spawner.Type, spot, creature.wave, creature.runId, 1, creature.room)
		if child then
			table.insert(state.brood, child)
		end
		if i == 1 then
			Remotes.fireAll("CombatEvent", "CreatureTell", { model = creature.model, seconds = 0.4 })
		end
	end
end

local function tick()
	for model in states do
		if not model.Parent then
			states[model] = nil -- cleared by a retry / run end
		end
	end
	if CreatureService.isFrozen() then
		return
	end
	CreatureService.forEachAlive(function(creature: Creature)
		local def = creature.def
		if not (def.HealPulse or def.Mortar or def.Blink or def.Spawner) then
			return
		end
		local state = stateOf(creature)
		heal(creature, state) -- healing runs even mid-attack
		if ActionState.get(creature.model) ~= "Idle" then
			return
		end
		mortar(creature, state)
		blink(creature, state)
		hatch(creature, state)
	end)
end

function Stage3Abilities.start()
	CreatureService.onCreatureDied(function(creature: Creature)
		states[creature.model] = nil
		local blast = creature.def.OnDeathBlast
		if blast then
			strike(
				creature.room,
				creature.root.Position,
				blast.Radius,
				blast.TellSeconds,
				blast.Damage,
				`{creature.typeId}_Blast`,
				COLORS.Blast
			)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn(`Stage3Abilities: tick error: {err}`)
			end
		end
	end)
end

return Stage3Abilities

--!strict
-- Out-of-combat health regen in the open world (Asta 6, first-minute phone test 2.12).
-- A player who took no damage for CombatConfig.RestRegen.DelaySeconds slowly heals back to full.
-- Never in the arena (wave runs keep their own healing rules), never while dead or Downed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local ArenaService = require(script.Parent.ArenaService)
local HealthService = require(script.Parent.HealthService)

local Config = CombatConfig.RestRegen

local RestRegen = {}

local lastHurt: { [Model]: number } = {}

function RestRegen.start()
	HealthService.onDamaged(function(target: HealthService.Combatant, amount: number, _info: HealthService.DamageInfo)
		if target.player and amount > 0 then
			lastHurt[target.model] = os.clock()
		end
	end)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		lastHurt[combatant.model] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.TickSeconds)
			local ok, err = pcall(function()
				local now = os.clock()
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local combatant = if character then HealthService.get(character) else nil
					if
						character
						and combatant
						and combatant.alive
						and not combatant.downed
						and combatant.health < combatant.maxHealth
						and now - (lastHurt[character] or 0) >= Config.DelaySeconds
						and not ArenaService.isInArena(character:GetPivot().Position, WaveConfig.Limits.FallDepth)
					then
						HealthService.heal(
							character,
							combatant.maxHealth * Config.FractionPerSecond * Config.TickSeconds
						)
					end
				end
			end)
			if not ok then
				warn(`[RestRegen] tick failed: {err}`)
			end
		end
	end)
end

return RestRegen

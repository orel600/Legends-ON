--!strict
-- Hero power from levels (Nir 30.11): from LevelConfig.Power.FromLevel on, each level adds a little
-- max health and a little damage to creatures. Server only; numbers in LevelConfig.Power.
-- Max health is re-applied when a character spawns (HealthService.onSpawned) and whenever the
-- player's Level attribute changes (data load, level up).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local LevelService = require(script.Parent.LevelService)

local Power = LevelConfig.Power

local LevelPower = {}

-- Levels that count: 0 below FromLevel, 1 at FromLevel, ...
local function steps(player: Player): number
	return math.max(0, LevelService.getLevel(player) - Power.FromLevel + 1)
end

function LevelPower.healthScale(player: Player): number
	return 1 + steps(player) * Power.HealthPerLevel
end

function LevelPower.damageScale(player: Player): number
	return 1 + steps(player) * Power.DamagePerLevel
end

local function applyHealth(player: Player)
	local character = player.Character
	if character and HealthService.get(character) then
		HealthService.setMaxHealth(character, math.round(KitService.maxHealth(player) * LevelPower.healthScale(player)))
	end
end

function LevelPower.start()
	HealthService.addDamageModifier(
		"hero level",
		function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
			local attacker = info.attackerPlayer
			if attacker and target.player == nil then
				return amount * LevelPower.damageScale(attacker)
			end
			return amount
		end
	)
	HealthService.onSpawned(function(combatant: HealthService.Combatant)
		local player = combatant.player
		if player then
			task.defer(applyHealth, player) -- after the registering code has finished
		end
	end)
	for level = math.max(2, Power.FromLevel), LevelConfig.MaxLevel do
		LevelService.addUnlock(level, `+{math.round(Power.HealthPerLevel * 100)}% health and damage`)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		-- The level arrives with the saved data, after the first character may already exist.
		player:GetAttributeChangedSignal("Level"):Connect(function()
			applyHealth(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player:GetAttributeChangedSignal("Level"):Connect(function()
			applyHealth(player)
		end)
	end
end

return LevelPower

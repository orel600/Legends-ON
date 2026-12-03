--!strict
-- Critical hits (Nir 3.12). A player's AIMED hit (info.direct) on an open-world monster has a
-- CritConfig.Chance to deal CritConfig.Multiplier damage. Marks info.crit so the "Hit" event tells
-- clients to show the big gold number. Server decides; the client only shows it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CritConfig = require(ReplicatedStorage.Shared.Config.CritConfig)
local HealthService = require(script.Parent.HealthService)

local CritService = {}

local rng = Random.new()

function CritService.start()
	HealthService.addDamageModifier(
		"crit",
		function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
			info.critDamage = nil
			info.crit = nil -- one info table can serve several targets of one swing: roll each
			if not info.attackerPlayer or target.player ~= nil or not info.direct or info.lingering then
				return amount
			end
			local room = target.model:GetAttribute("Room")
			if type(room) ~= "number" or room < CritConfig.FirstRoomId then
				return amount
			end
			if amount <= 0 or rng:NextNumber() >= CritConfig.Chance then
				return amount
			end
			info.crit = true
			info.critDamage = amount * CritConfig.Multiplier
			return amount * CritConfig.Multiplier
		end
	)
end

return CritService

--!strict
-- Critical hits (Nir 3.12). A player's AIMED hit (info.direct) on an open-world monster has a
-- CritConfig.Chance to deal CritConfig.Multiplier damage. Marks info.crit so the "Hit" event tells
-- clients to show the big gold number. Server decides; the client only shows it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CritConfig = require(ReplicatedStorage.Shared.Config.CritConfig)
local HealthService = require(script.Parent.HealthService)

local CritService = {}

local rng = Random.new()
local forced: { [Player]: boolean } = {} -- Studio QA (/dbg crit): this player's next aimed hit crits

-- Studio QA only: the player's next aimed hit on a monster is a crit (any room).
function CritService.forceNext(player: Player): boolean
	if not RunService:IsStudio() then
		return false
	end
	forced[player] = true
	return true
end

function CritService.start()
	HealthService.addDamageModifier(
		"crit",
		function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
			info.critDamage = nil
			info.crit = nil -- one info table can serve several targets of one swing: roll each
			if not info.attackerPlayer or target.player ~= nil or not info.direct or info.lingering then
				return amount
			end
			if forced[info.attackerPlayer] and amount > 0 then
				forced[info.attackerPlayer] = nil
				info.crit = true
				info.critDamage = amount * CritConfig.Multiplier
				return amount * CritConfig.Multiplier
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

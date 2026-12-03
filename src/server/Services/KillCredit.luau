--!strict
-- Shared kill credit in the open world (Vera 2.12, multiplayer audit: the last hitter used to take
-- every kill reward, so a friend could "steal" a kill). Everyone who did real damage to a WILD
-- creature (RunId = WildConfig.RunId) shares the kill. Arena creatures are never recorded, so
-- arena kills still credit only the last hitter (arena = Orel's).
-- KillCredit.credited(target, info) = the killer first, then the helpers. Numbers: WildConfig.KillCredit.
-- The damage hook registers when this module is first required (at server start, by the services
-- that use it), so no start() line is needed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HealthService = require(script.Parent.HealthService)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)

local Cfg = WildConfig.KillCredit

local KillCredit = {}

type Hit = { damage: number, at: number }

local hits: { [Model]: { [Player]: Hit } } = {}

local function isWild(target: HealthService.Combatant): boolean
	return target.player == nil
		and target.team == "Creatures"
		and target.model:GetAttribute("RunId") == WildConfig.RunId
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

HealthService.onDamaged(function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo)
	local player = info.attackerPlayer
	if not player or amount <= 0 or not isWild(target) then
		return
	end
	local list = hits[target.model]
	if not list then
		list = {}
		hits[target.model] = list
	end
	local hit = list[player]
	if hit then
		hit.damage += amount
		hit.at = os.clock()
	else
		list[player] = { damage = amount, at = os.clock() }
	end
end)

HealthService.onRemoved(function(target: HealthService.Combatant)
	hits[target.model] = nil
end)

Players.PlayerRemoving:Connect(function(player: Player)
	for _, list in hits do
		list[player] = nil
	end
end)

-- Players who helped kill `target` (not the killer): real damage, recently, still nearby.
function KillCredit.helpers(target: HealthService.Combatant, info: HealthService.DamageInfo?): { Player }
	local result: { Player } = {}
	local list = hits[target.model]
	if not list or not isWild(target) then
		return result
	end
	local killer = if info then info.attackerPlayer else nil
	local share = if target.model:GetAttribute("WildBoss") == true then Cfg.BossMinShare else Cfg.MinShare
	local need = share * target.maxHealth
	local now = os.clock()
	local at = target.model:GetPivot().Position
	for player, hit in list do
		if player ~= killer and player.Parent ~= nil and hit.damage >= need and now - hit.at <= Cfg.WindowSeconds then
			local p = rootPosition(player)
			if p and (p - at).Magnitude <= Cfg.Range then
				table.insert(result, player)
			end
		end
	end
	return result
end

-- The killer (if a player landed the blow) followed by the helpers. Empty for non-player kills.
function KillCredit.credited(target: HealthService.Combatant, info: HealthService.DamageInfo?): { Player }
	local killer = if info then info.attackerPlayer else nil
	local result: { Player } = if killer then { killer } else {}
	for _, player in KillCredit.helpers(target, info) do
		table.insert(result, player)
	end
	return result
end

-- True if `player` did real damage to `target` (used for boss / camp rewards: no credit for standing near).
function KillCredit.fought(target: HealthService.Combatant, player: Player): boolean
	local list = hits[target.model]
	local hit = list and list[player]
	if not hit then
		return false
	end
	local share = if target.model:GetAttribute("WildBoss") == true then Cfg.BossMinShare else Cfg.MinShare
	return hit.damage >= share * target.maxHealth
end

return KillCredit

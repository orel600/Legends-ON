--!strict
-- Friends bonus (Nir 30.11): +10% coins and XP while a Roblox friend is in the same server.
-- Open world only: scale() answers 1 for anything not in FriendConfig's allow-lists and for heroes
-- inside the arena rooms, so Orel's arena rewards stay exactly as before.
-- Friendship is checked once per pair (Player:IsFriendsWith yields) and cached while both stay.
-- Sets the player attribute FriendConfig.Attribute (true/false) for the HUD badge.
--
--   FriendBonusService.scale(player, kind, key) -> 1 or 1 + Bonus   (kind "coins" | "xp")
--   FriendBonusService.apply(player, kind, key, amount) -> amount, boosted when it applies

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FriendConfig = require(ReplicatedStorage.Shared.Config.FriendConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)

local FriendBonusService = {}

-- friends[a][b] = true when a and b are Roblox friends and both are in the server.
local friends: { [Player]: { [Player]: boolean } } = {}

local function refresh(player: Player)
	local active = next(friends[player] or {}) ~= nil
	if player.Parent then
		player:SetAttribute(FriendConfig.Attribute, active)
	end
end

local function link(a: Player, b: Player)
	local ok, isFriend = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	if not ok or not isFriend or not a.Parent or not b.Parent then
		return
	end
	friends[a] = friends[a] or {}
	friends[b] = friends[b] or {}
	friends[a][b] = true
	friends[b][a] = true
	refresh(a)
	refresh(b)
end

local function inArena(player: Player): boolean
	local character = player.Character
	if not character then
		return false
	end
	-- Required here, not at the top: keeps this module light for RewardService (and its tests).
	local ok, inside = pcall(function()
		local ArenaService = require(script.Parent.ArenaService)
		return ArenaService.isInArena(character:GetPivot().Position, WaveConfig.Limits.FallDepth)
	end)
	return ok and inside == true
end

function FriendBonusService.scale(player: Player, kind: string, key: string): number
	local allowed = if kind == "coins" then FriendConfig.CoinReasons else FriendConfig.XpSources
	if not allowed[key] or next(friends[player] or {}) == nil or inArena(player) then
		return 1
	end
	return 1 + FriendConfig.Bonus
end

function FriendBonusService.apply(player: Player, kind: string, key: string, amount: number): number
	return math.floor(amount * FriendBonusService.scale(player, kind, key))
end

function FriendBonusService.start()
	local function added(player: Player)
		player:SetAttribute(FriendConfig.Attribute, false)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				task.spawn(link, player, other)
			end
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local mine = friends[player]
		friends[player] = nil
		for other in mine or {} do
			if friends[other] then
				friends[other][player] = nil
				refresh(other)
			end
		end
	end)
end

return FriendBonusService

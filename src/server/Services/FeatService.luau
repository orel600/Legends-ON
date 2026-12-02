--!strict
-- Feats and secrets (FeatConfig): each awarded once per player, saved as
-- data.Feats = { Done = { [featId] = true }, Count = { [counterKey] = n } }, announced in game and,
-- when the feat has a BadgeId, given as a Roblox badge. Listens to existing systems only.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeatConfig = require(ReplicatedStorage.Shared.Config.FeatConfig)
local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local WildEliteService = require(script.Parent.WildEliteService)
local WildService = require(script.Parent.WildService)

type Feat = FeatConfig.Feat
type FeatData = { Done: { [string]: boolean }, Count: { [string]: number } }

local FeatService = {}

local zonesSeen: { [Player]: { [string]: boolean } } = {}

local function featData(player: Player): FeatData?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local feats = data.Feats
	if type(feats) ~= "table" then
		feats = { Done = {}, Count = {} }
		data.Feats = feats
	end
	if type(feats.Done) ~= "table" then
		feats.Done = {}
	end
	if type(feats.Count) ~= "table" then
		feats.Count = {}
	end
	return feats :: FeatData
end

local function fill(template: string, feat: Feat): string
	return (string.gsub(string.gsub(template, "{name}", feat.Name), "{text}", feat.Text))
end

local function giveBadge(player: Player, feat: Feat)
	if feat.BadgeId > 0 then
		task.spawn(function()
			local ok, err = pcall(function()
				if not BadgeService:UserHasBadgeAsync(player.UserId, feat.BadgeId) then
					BadgeService:AwardBadge(player.UserId, feat.BadgeId)
				end
			end)
			if not ok then
				warn(`FeatService: badge {feat.Id} failed: {err}`)
			end
		end)
	end
end

local function award(player: Player, feat: Feat)
	local feats = featData(player)
	if not feats or feats.Done[feat.Id] then
		return
	end
	feats.Done[feat.Id] = true
	local Text = FeatConfig.Text
	local line = fill(if feat.Secret then Text.Secret else Text.Earned, feat)
	if #line > Text.MaxNoticeLength then
		line = fill(if feat.Secret then Text.SecretShort else Text.EarnedShort, feat)
	end
	RewardService.notify(player, line)
	giveBadge(player, feat)
end

-- `value` is the new total (or the reached level) for feats of this kind.
local function check(player: Player, kind: string, value: number, night: boolean?)
	for _, feat in FeatConfig.Feats do
		if feat.Kind == kind and (not feat.Night or night) and value >= feat.Goal then
			award(player, feat)
		end
	end
end

-- Adds to a saved counter and returns the new total.
local function bump(player: Player, key: string, amount: number): number
	local feats = featData(player)
	if not feats then
		return 0
	end
	local total = (feats.Count[key] or 0) + amount
	feats.Count[key] = total
	return total
end

local function forgeLevel(player: Player): number
	local data = PlayerData.get(player)
	local best = 0
	for _, track in HubConfig.Forge.Tracks do
		local value = if data then data[track.DataKey] else nil
		if type(value) == "number" then
			best = math.max(best, value)
		end
	end
	return best
end

-- Call before PlayerData.start() (registers onLoaded).
function FeatService.start()
	WildService.onCampCleared(function(player: Player, _campId: string, night: boolean)
		check(player, "CampClear", bump(player, "CampClear", 1), false)
		if night then
			check(player, "CampClear", bump(player, "CampClearNight", 1), true)
		end
	end)
	WildEliteService.onEliteKilled(function(player: Player, _affix: string, isBoss: boolean)
		if isBoss then
			check(player, "BossKill", bump(player, "BossKill", 1))
		else
			check(player, "EliteKill", bump(player, "EliteKill", 1))
		end
	end)
	RewardService.onProgress(function(player: Player, kind: string, _amount: number)
		if kind == "StageWon" or kind == "NightmareWon" or string.match(kind, "^Stage%d+Won$") then
			check(player, kind, 1)
		elseif kind == "Upgrade" then
			check(player, "Forge", forgeLevel(player)) -- reported after the forge saved the new level
		end
	end)
	PlayerData.onLoaded(function(player: Player)
		local feats = featData(player)
		-- Badges added after a player already earned the feat are handed out now.
		for _, feat in FeatConfig.Feats do
			if feats and feats.Done[feat.Id] then
				giveBadge(player, feat)
			end
		end
		-- Catch up on what the player already has (older saves, or feats added later).
		check(player, "Level", LevelService.getLevel(player))
		check(player, "Forge", forgeLevel(player))
	end)
	local function watch(player: Player)
		zonesSeen[player] = {}
		player:GetAttributeChangedSignal("Level"):Connect(function()
			check(player, "Level", LevelService.getLevel(player))
		end)
		player:GetAttributeChangedSignal("Zone"):Connect(function()
			local zone = player:GetAttribute("Zone")
			local seen = zonesSeen[player]
			if seen and type(zone) == "string" then
				seen[zone] = true
				if seen.Frostfang and seen.Ember then
					check(player, "BothZones", 1)
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		zonesSeen[player] = nil
	end)
end

return FeatService

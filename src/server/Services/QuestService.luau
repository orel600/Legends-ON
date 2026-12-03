--!strict
-- Daily quests (QuestConfig): picks each player's quests for the UTC day, counts progress from
-- creature kills (HealthService) and RewardService progress events, pays coins when one is done.
-- Saved in PlayerData.Quests. Clients read player attribute "Quests" (one line per quest,
-- "text|progress|goal|done") and get a Notice when one completes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)

local QuestService = {}

local byId: { [string]: QuestConfig.Quest } = {}
for _, quest in QuestConfig.Pool do
	byId[quest.Id] = quest
end

local function today(): number
	return os.time() // 86400 -- UTC day number
end

local function textOf(quest: QuestConfig.Quest): string
	return (string.gsub(quest.Text, "{goal}", tostring(quest.Goal)))
end

local function publish(player: Player, quests: { [string]: any })
	local lines = {}
	for index, id in quests.Ids do
		local quest = byId[id]
		if quest then
			local progress = math.min(quests.Progress[index] or 0, quest.Goal)
			local done = if quests.Claimed[index] then 1 else 0
			table.insert(lines, `{textOf(quest)}|{progress}|{quest.Goal}|{done}`)
		end
	end
	player:SetAttribute("Quests", table.concat(lines, "\n"))
end

-- Today's quests for this player (new ones when the day changed). nil while data is not loaded.
local function current(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local quests = data.Quests
	local day = today()
	if type(quests) == "table" and quests.Day == day and type(quests.Ids) == "table" then
		return quests
	end
	local eligible = {}
	local clears = (data.Stage1Clears or 0) + (data.NightmareClears or 0)
	for _, quest in QuestConfig.Pool do
		if (quest.NeedsNightmare or quest.NeedsArena) and clears == 0 then
			continue
		end
		-- Stage 2 needs 2+ players live, so only players who already cleared it get this quest.
		if quest.NeedsStage2 and (data.Stage2Clears or 0) == 0 then
			continue
		end
		table.insert(eligible, quest.Id)
	end
	local rng = Random.new(day * 7919 + player.UserId)
	local picked = {}
	while #picked < QuestConfig.QuestsPerDay and #eligible > 0 do
		table.insert(picked, table.remove(eligible, rng:NextInteger(1, #eligible)) :: string)
	end
	local progress, claimed = {}, {}
	for index in picked do
		progress[index] = 0
		claimed[index] = false
	end
	local fresh = { Day = day, Ids = picked, Progress = progress, Claimed = claimed }
	data.Quests = fresh
	publish(player, fresh)
	return fresh
end

-- Adds progress to every unfinished quest of this kind; pays the ones that finish.
function QuestService.progress(player: Player, kind: string, amount: number)
	local quests = current(player)
	if not quests or amount <= 0 then
		return
	end
	local changed = false
	for index, id in quests.Ids do
		local quest = byId[id]
		if quest and quest.Kind == kind and not quests.Claimed[index] then
			quests.Progress[index] = math.min((quests.Progress[index] or 0) + amount, quest.Goal)
			changed = true
			if quests.Progress[index] >= quest.Goal then
				quests.Claimed[index] = true
				RewardService.addCoins(player, quest.Coins, "quest")
				LevelService.reward(player, "Quest")
				RewardService.notify(player, `Quest done: {textOf(quest)}  +{quest.Coins} coins`)
			end
		end
	end
	if changed then
		publish(player, quests)
	end
end

local function isBoss(model: Model): boolean
	local typeId = model:GetAttribute("Creature")
	local def = if type(typeId) == "string" then WaveConfig.CreatureTypes[typeId] else nil
	return def ~= nil and def.Role == "Boss"
end

-- Call before PlayerData.start().
function QuestService.start()
	PlayerData.onLoaded(function(player: Player)
		local quests = current(player)
		if quests then
			publish(player, quests)
		end
	end)
	RewardService.onProgress(QuestService.progress)
	-- Kill credit: the player whose hit finished a creature (not training dummies), plus wild helpers.
	HealthService.onDied(function(target: HealthService.Combatant, info: HealthService.DamageInfo?)
		if target.team ~= "Creatures" then
			return
		end
		for _, player in KillCredit.credited(target, info) do -- wild helpers count too
			QuestService.progress(player, "Kill", 1)
			if isBoss(target.model) then
				QuestService.progress(player, "BossKill", 1)
			end
		end
	end)
	-- A server that stays up past midnight (UTC) gives everyone new quests.
	task.spawn(function()
		local day = today()
		while true do
			task.wait(60)
			if today() ~= day then
				day = today()
				for _, player in game:GetService("Players"):GetPlayers() do
					local ok, err = pcall(current, player)
					if not ok then
						warn(`QuestService daily reset failed: {err}`)
					end
				end
			end
		end
	end)
end

return QuestService

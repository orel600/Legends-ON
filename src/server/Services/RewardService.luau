--!strict
-- Stage rewards: pays coins into saved player data when a wave is cleared and when Stage 1 is won,
-- keeps clears and best times, and tells each player their run summary.
-- Server only: no remote can grant coins. Numbers live in RewardConfig (and HubConfig.Difficulty).
-- Shows the balance in the player list (leaderstats) so players see it without any new UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RewardConfig = require(ReplicatedStorage.Shared.Config.RewardConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local Boosts = require(script.Parent.Boosts)
local DifficultyService = require(script.Parent.DifficultyService)
local FriendBonusService = require(script.Parent.FriendBonusService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)

local RewardService = {}

-- Progress events other systems listen to (QuestService): kind = "WaveCleared" | "StageWon" |
-- "NightmareWon" | "Stage<n>Won" (n >= 2) | "Upgrade" | "CoinsEarned" (amount = how many).
type Listener = (player: Player, kind: string, amount: number) -> ()
local listeners: { Listener } = {}

function RewardService.onProgress(listener: Listener)
	table.insert(listeners, listener)
end

function RewardService.report(player: Player, kind: string, amount: number)
	for _, listener in listeners do
		local ok, err = pcall(listener, player, kind, amount)
		if not ok then
			warn(`RewardService: progress listener failed: {err}`)
		end
	end
end

-- Coin-change listeners (GameAnalytics economy events): delta > 0 earned, < 0 spent.
type CoinsListener = (player: Player, delta: number, balance: number, reason: string) -> ()
local coinsListeners: { CoinsListener } = {}

function RewardService.onCoins(listener: CoinsListener)
	table.insert(coinsListeners, listener)
end

local function coinsChanged(player: Player, delta: number, balance: number, reason: string)
	for _, listener in coinsListeners do
		task.spawn(listener, player, delta, balance, reason)
	end
end

-- Per run: highest wave already paid per player (a retry replays waves without paying) and coins earned.
local paidRunId = 0
local paidUpTo: { [Player]: number } = {}
local runEarned: { [Player]: number } = {}

-- A short banner for one player (StageHud "Notice"). summary = true marks the end-of-stage summary
-- (RunScreens shows only that one on the victory panel, not a forge or quest notice).
function RewardService.notify(player: Player, text: string, summary: boolean?)
	Remotes.fireClient("StageEvent", player, "Notice", { text = text, summary = summary == true })
end

local function showBalance(player: Player, coins: number)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	local value = stats:FindFirstChild(RewardConfig.CurrencyName)
	if not value then
		local created = Instance.new("IntValue")
		created.Name = RewardConfig.CurrencyName
		created.Parent = stats
		value = created
	end
	(value :: IntValue).Value = coins
	player:SetAttribute("Coins", coins) -- read by the client's forge prompts
end

local function formatTime(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Adds coins to a loaded player's saved data. Returns the amount actually added (0 if not loaded).
function RewardService.addCoins(player: Player, amount: number, reason: string): number
	local data = PlayerData.get(player)
	-- NaN / infinity would poison the saved balance for good (a NaN never compares, so never spends)
	if amount ~= amount or amount == math.huge then
		warn(`RewardService: refused a bad coin amount ({tostring(amount)}) for {player.Name} ({reason})`)
		return 0
	end
	amount = math.floor(amount)
	if not data or amount <= 0 then
		return 0
	end
	amount = FriendBonusService.apply(player, "coins", reason, amount) -- +10% with a friend (open world only)
	if not PetConfig.NoBoostReasons[reason] then
		amount = Boosts.apply(player, "Coins", amount) -- pet bonus
	end
	data.Coins = (data.Coins or 0) + amount
	runEarned[player] = (runEarned[player] or 0) + amount
	showBalance(player, data.Coins)
	print(`[Reward] {player.Name} +{amount} {RewardConfig.CurrencyName} ({reason}), now {data.Coins}`)
	coinsChanged(player, amount, data.Coins, reason)
	if reason ~= "quest" then
		RewardService.report(player, "CoinsEarned", amount) -- quest rewards do not count toward quests
	end
	return amount
end

-- Spends coins if the player has enough. Returns true when paid. (The forge.)
function RewardService.spendCoins(player: Player, amount: number, reason: string): boolean
	local data = PlayerData.get(player)
	if not data or amount ~= amount or amount <= 0 or (data.Coins or 0) < amount then
		return false
	end
	data.Coins -= amount
	showBalance(player, data.Coins)
	print(`[Reward] {player.Name} -{amount} {RewardConfig.CurrencyName} ({reason}), now {data.Coins}`)
	coinsChanged(player, -amount, data.Coins, reason)
	return true
end

-- Called by WaveDirector after wave `wave` of run `runId` is cleared. Returns the coins per player.
function RewardService.onWaveCleared(players: { Player }, runId: number, wave: number): number
	if runId ~= paidRunId then
		paidRunId = runId
		table.clear(paidUpTo)
		table.clear(runEarned)
	end
	local amount = math.floor((RewardConfig.CoinsPerWave[wave] or 0) * DifficultyService.coinScale())
	for _, player in players do
		if wave > (paidUpTo[player] or 0) then
			paidUpTo[player] = wave
			RewardService.addCoins(player, amount, `wave {wave}`)
			RewardService.report(player, "WaveCleared", 1)
		end
	end
	return amount
end

-- Called by WaveDirector when Stage 1 is won (after the last wave's own pay). seconds = run time.
function RewardService.onStageWon(players: { Player }, seconds: number)
	local nightmare = DifficultyService.get() == "Nightmare"
	local clearsKey = if nightmare then "NightmareClears" else "Stage1Clears"
	local bestKey = if nightmare then "BestNightmareSeconds" else "BestStage1Seconds"
	local scale = DifficultyService.coinScale()
	seconds = math.max(1, math.round(seconds))
	for _, player in players do
		local data = PlayerData.get(player)
		if not data then
			continue
		end
		local firstEver = (data.Stage1Clears or 0) + (data.NightmareClears or 0) == 0
		data[clearsKey] = (data[clearsKey] or 0) + 1
		local bonus = RewardConfig.StageClearBonus * scale
		if firstEver then
			bonus += RewardConfig.FirstClearBonus
		end
		RewardService.addCoins(player, bonus, if firstEver then "first Stage 1 clear" else "Stage 1 clear")

		local best = data[bestKey] or 0
		local newBest = best == 0 or seconds < best
		if newBest then
			data[bestKey] = seconds
		end
		local lines = { `Run time {formatTime(seconds)}` }
		if newBest and best > 0 then
			table.insert(lines, "NEW BEST!")
		elseif not newBest then
			table.insert(lines, `best {formatTime(best)}`)
		end
		table.insert(lines, `+{runEarned[player] or 0} coins`)
		if firstEver then
			table.insert(lines, "Nightmare unlocked at the portal!")
		end
		-- Quests first, so a "Quest done" notice never lands after (and on top of) the summary.
		RewardService.report(player, if nightmare then "NightmareWon" else "StageWon", 1)
		RewardService.notify(player, table.concat(lines, "  |  "), true)
		player:SetAttribute("Stage1Clears", (data.Stage1Clears or 0) + (data.NightmareClears or 0))
	end
end

-- How many times this player cleared stage `stageIndex` (saved; Stage 1 counts Normal + Nightmare).
-- 0 while data is not loaded. WaveDirector uses it to gate later stages' pads.
function RewardService.clears(player: Player, stageIndex: number): number
	local data = PlayerData.get(player)
	if not data then
		return 0
	end
	if stageIndex == 1 then
		return (data.Stage1Clears or 0) + (data.NightmareClears or 0)
	end
	local value = data[`Stage{stageIndex}Clears`]
	return if type(value) == "number" then value else 0
end

-- Called by WaveDirector when a stage after Stage 1 is cleared (Vanessa's stages, PR #4).
-- seconds = that stage's own time. Bonuses in RewardConfig.LaterStageBonuses.
function RewardService.onStageCleared(players: { Player }, seconds: number, stageIndex: number)
	local scale = DifficultyService.coinScale()
	local bonuses = RewardConfig.LaterStageBonuses[stageIndex] or RewardConfig.LaterStageBonuses[2]
	local clearsKey, bestKey = `Stage{stageIndex}Clears`, `BestStage{stageIndex}Seconds`
	seconds = math.max(1, math.round(seconds))
	for _, player in players do
		local data = PlayerData.get(player)
		if not data then
			continue
		end
		local lines = { `Stage {stageIndex} cleared in {formatTime(seconds)}` }
		local before = if type(data[clearsKey]) == "number" then data[clearsKey] else 0
		data[clearsKey] = before + 1
		local bonus = bonuses.Clear * scale
		if before == 0 then
			bonus += bonuses.FirstClear
		end
		local best = if type(data[bestKey]) == "number" then data[bestKey] else 0
		if best == 0 or seconds < best then
			data[bestKey] = seconds
			if best > 0 then
				table.insert(lines, "NEW BEST!")
			end
		else
			table.insert(lines, `best {formatTime(best)}`)
		end
		RewardService.addCoins(player, bonus, `Stage {stageIndex} clear`)
		table.insert(lines, `+{runEarned[player] or 0} coins`)
		RewardService.report(player, `Stage{stageIndex}Won`, 1) -- quests first, then the summary
		RewardService.notify(player, table.concat(lines, "  |  "), true)
	end
end

-- Call before PlayerData.start().
function RewardService.start()
	PlayerData.onLoaded(function(player: Player, data)
		showBalance(player, data.Coins or 0)
		player:SetAttribute("Stage1Clears", (data.Stage1Clears or 0) + (data.NightmareClears or 0))
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		paidUpTo[player] = nil
		runEarned[player] = nil
	end)
end

return RewardService

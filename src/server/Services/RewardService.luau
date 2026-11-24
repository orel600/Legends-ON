--!strict
-- Stage rewards: pays coins into saved player data when a wave is cleared and when Stage 1 is won.
-- Server only: no remote can grant coins. Numbers live in RewardConfig.
-- Shows the balance in the player list (leaderstats) so players see it without any new UI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RewardConfig = require(ReplicatedStorage.Shared.Config.RewardConfig)
local PlayerData = require(script.Parent.PlayerData)

local RewardService = {}

-- Highest wave already paid in the current run, per player (a retry replays waves without paying).
local paidRunId = 0
local paidUpTo: { [Player]: number } = {}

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
	player:SetAttribute("Coins", coins) -- read by the client's forge prompt
end

-- Adds coins to a loaded player's saved data. Returns the amount actually added (0 if not loaded).
function RewardService.addCoins(player: Player, amount: number, reason: string): number
	local data = PlayerData.get(player)
	if not data or amount <= 0 then
		return 0
	end
	data.Coins = (data.Coins or 0) + amount
	showBalance(player, data.Coins)
	print(`[Reward] {player.Name} +{amount} {RewardConfig.CurrencyName} ({reason}), now {data.Coins}`)
	return amount
end

-- Spends coins if the player has enough. Returns true when paid. (For the forge.)
function RewardService.spendCoins(player: Player, amount: number, reason: string): boolean
	local data = PlayerData.get(player)
	if not data or amount <= 0 or (data.Coins or 0) < amount then
		return false
	end
	data.Coins -= amount
	showBalance(player, data.Coins)
	print(`[Reward] {player.Name} -{amount} {RewardConfig.CurrencyName} ({reason}), now {data.Coins}`)
	return true
end

-- Called by WaveDirector after wave `wave` of run `runId` is cleared. Returns the coins per player.
function RewardService.onWaveCleared(players: { Player }, runId: number, wave: number): number
	if runId ~= paidRunId then
		paidRunId = runId
		table.clear(paidUpTo)
	end
	local amount = RewardConfig.CoinsPerWave[wave] or 0
	for _, player in players do
		if wave > (paidUpTo[player] or 0) then
			paidUpTo[player] = wave
			RewardService.addCoins(player, amount, `wave {wave}`)
		end
	end
	return amount
end

-- Called by WaveDirector when Stage 1 is won (after the last wave's own pay).
function RewardService.onStageWon(players: { Player })
	for _, player in players do
		local data = PlayerData.get(player)
		if data then
			local first = (data.Stage1Clears or 0) == 0
			data.Stage1Clears = (data.Stage1Clears or 0) + 1
			local bonus = RewardConfig.StageClearBonus + if first then RewardConfig.FirstClearBonus else 0
			RewardService.addCoins(player, bonus, if first then "first Stage 1 clear" else "Stage 1 clear")
		end
	end
end

-- Call before PlayerData.start().
function RewardService.start()
	PlayerData.onLoaded(function(player: Player, data)
		showBalance(player, data.Coins or 0)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		paidUpTo[player] = nil
	end)
end

return RewardService

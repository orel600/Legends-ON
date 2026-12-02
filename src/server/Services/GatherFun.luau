--!strict
-- The fun layer on top of GatherService (GatherFunConfig, Nir 29.11): lucky hits, Frenzy streaks,
-- golden trees / crystal rocks, rare finds (Amber, Crystal) and tool upgrades at the Timber Trader.
-- Every roll happens here on the server; clients only draw it (client GatherJuice + GatherFx).
-- GatherService calls in at a few points (hit amount, cooldown, break bonus, regrow, the trader).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local GatherFunConfig = require(ReplicatedStorage.Shared.Config.GatherFunConfig)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local PromptGuard = require(script.Parent.PromptGuard)

local FX = "GatherFx"
local Tools = GatherFunConfig.Tools

type Resource = GatherConfig.Resource
type ToolTier = GatherFunConfig.ToolTier

-- What GatherFun needs from GatherService (passed in by init, so the two never require each other).
type Bag = {
	add: (player: Player, item: string, amount: number, reason: string?) -> (),
	spend: (player: Player, costs: { [string]: number }) -> boolean,
	count: (player: Player, item: string) -> number,
	describe: (costs: { [string]: number }) -> string,
}

type Streak = { count: number, last: number, frenzyUntil: number }

local bagApi: Bag = nil :: any
local streaks: { [Player]: Streak } = {}
local random = Random.new()

local GatherFun = {}

local function fill(template: string, values: { [string]: string }): string
	local out = template
	for key, value in values do
		out = string.gsub(out, "{" .. key .. "}", value)
	end
	return out
end

-- ===== Tools =====

local function toolLevel(player: Player): number
	local data = PlayerData.get(player)
	local level = data and data[GatherFunConfig.SaveKey]
	if type(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Tools)
end

function GatherFun.tool(player: Player): ToolTier
	return Tools[toolLevel(player)]
end

local function mirrorTool(player: Player)
	player:SetAttribute(GatherFunConfig.ToolAttribute, toolLevel(player))
end

-- The Timber Trader's second button. Buys the next tier if the player has everything.
local function onUpgrade(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local level = toolLevel(player)
	local nextTier = Tools[level + 1]
	local text = GatherFunConfig.Upgrade.Text
	if not nextTier then
		RewardService.notify(player, text.Max)
		return
	end
	if (data.Coins or 0) < nextTier.Coins then
		RewardService.notify(player, fill(text.NeedCoins, { tool = nextTier.Name, coins = tostring(nextTier.Coins) }))
		return
	end
	for item, amount in nextTier.Cost do
		if bagApi.count(player, item) < amount then
			RewardService.notify(
				player,
				fill(text.NeedItems, { tool = nextTier.Name, items = bagApi.describe(nextTier.Cost) })
			)
			return
		end
	end
	-- Coins were checked first, so once the items are taken the coins can always be paid.
	if not bagApi.spend(player, nextTier.Cost) then
		return
	end
	if nextTier.Coins > 0 and not RewardService.spendCoins(player, nextTier.Coins, "tool upgrade") then
		for item, amount in nextTier.Cost do
			bagApi.add(player, item, amount, "refund") -- exactly what was taken: no pet bonus on a refund
		end
		return
	end
	data[GatherFunConfig.SaveKey] = level + 1
	mirrorTool(player)
	RewardService.notify(player, fill(text.Done, { tool = nextTier.Name }))
	Remotes.fireAll(FX, "upgrade", { player = player, level = level + 1 })
end

-- Puts the Upgrade button on the trader (next to his Sell button).
function GatherFun.addUpgradePrompt(part: BasePart, objectText: string, distance: number)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = GatherFunConfig.Upgrade.PromptName
	prompt.ObjectText = objectText
	prompt.ActionText = GatherFunConfig.Upgrade.ActionText
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = GatherFunConfig.Upgrade.HoldSeconds
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E is Sell
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.UIOffset = Vector2.new(0, 90) -- under the Sell button with a clear gap (Asta 29.11: 70 touched it)
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = part
	prompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, prompt) then
			onUpgrade(player)
		end
	end)
end

-- ===== Frenzy and lucky hits =====

local function streakOf(player: Player): Streak
	local streak = streaks[player]
	if not streak then
		streak = { count = 0, last = 0, frenzyUntil = 0 }
		streaks[player] = streak
	end
	return streak
end

local function inFrenzy(player: Player): boolean
	local streak = streaks[player]
	return streak ~= nil and os.clock() < streak.frenzyUntil
end

-- The swing cooldown for this player: faster with better tools and during a Frenzy.
function GatherFun.cooldown(player: Player, config: Resource): number
	local cooldown = config.Cooldown * GatherFun.tool(player).CooldownMult
	if inFrenzy(player) then
		cooldown *= GatherFunConfig.FrenzyCooldownMult
	end
	return cooldown
end

-- One landed hit: how many items it gives and whether it was a lucky hit. Also grows the streak.
function GatherFun.rollHit(player: Player, config: Resource): (number, boolean)
	local tier = GatherFun.tool(player)
	local now = os.clock()
	local streak = streakOf(player)
	if now - streak.last > GatherFunConfig.StreakWindow then
		streak.count = 0
	end
	streak.last = now

	local amount = config.PerHit + tier.ExtraPerHit
	if now < streak.frenzyUntil then
		amount += GatherFunConfig.FrenzyExtraPerHit
	else
		streak.count += 1
		if streak.count >= GatherFunConfig.FrenzyAt then
			streak.count = 0
			streak.frenzyUntil = now + GatherFunConfig.FrenzySeconds
			Remotes.fireAll(FX, "frenzy", { player = player, seconds = GatherFunConfig.FrenzySeconds })
		end
	end
	player:SetAttribute("GatherStreak", streak.count)

	local crit = random:NextNumber() < tier.CritChance
	if crit then
		amount *= GatherFunConfig.CritMult
	end
	return amount, crit
end

-- ===== Golden nodes and rare finds =====

function GatherFun.isGolden(model: Model): boolean
	return model:GetAttribute(GatherFunConfig.GoldenAttribute) == true
end

-- Called when a node is placed and every time it grows back.
function GatherFun.rollGolden(model: Model)
	model:SetAttribute(GatherFunConfig.GoldenAttribute, random:NextNumber() < GatherFunConfig.GoldenChance)
end

-- The break bonus for this node (golden ones give much more).
function GatherFun.breakBonus(model: Model, bonus: number): number
	return if GatherFun.isGolden(model) then bonus * GatherFunConfig.GoldenBonusMult else bonus
end

-- The node just broke: maybe a rare find, landing with the pieces (`delaySeconds` from now).
-- The glow goes out now; GatherService re-rolls it when the node grows back.
function GatherFun.onBreak(model: Model, kind: string, chopper: Player, position: Vector3, delaySeconds: number)
	local golden = GatherFun.isGolden(model)
	model:SetAttribute(GatherFunConfig.GoldenAttribute, false)
	local item = GatherFunConfig.Rare[kind]
	if not item then
		return
	end
	local chance = if golden then 1 else GatherFun.tool(chopper).RareChance
	if random:NextNumber() >= chance then
		return
	end
	task.delay(delaySeconds, function()
		if not chopper.Parent then
			return
		end
		bagApi.add(chopper, item, 1)
		Remotes.fireAll(FX, "rare", { chopper = chopper, item = item, position = position })
		RewardService.notify(chopper, fill(GatherFunConfig.RareFindText, { item = item }))
	end)
end

-- ===== Setup =====

function GatherFun.init(api: Bag)
	bagApi = api
	PlayerData.onLoaded(mirrorTool)
	Players.PlayerRemoving:Connect(function(player: Player)
		streaks[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if PlayerData.get(player) then
			mirrorTool(player)
		end
	end
end

return GatherFun

--!strict
-- Hero stat points (Nir 30.11). Replaces the automatic per-level bonus (old LevelPower): each level
-- gives StatsConfig.PointsPerLevel points the player spends on Vitality (max health), Might (damage
-- to monsters) or Swiftness (move speed). A reset gives every point back for coins (first one free).
-- Server only decides; the client asks through the "StatRequest" remote function:
--   ("Add", statId) -> ok, message      ("Reset") -> ok, message
-- Saved in PlayerData.HeroStats = { Version, Spent = { [statId] = points }, Respecs }.
-- Unspent points are not saved: they are earned(level) minus what is spent, so they can never drift.
-- Mirrored to the player as attributes StatPoints (unspent), Stat_<Id> (spent), StatRespecCost.
-- Numbers in StatsConfig. Bumping StatsConfig.Version refunds everybody on their next join.
--
-- API: HeroStatsService.healthScale(player), damageScale(player), speedScale(player).
-- KitService.walkSpeed reads the "SpeedScale" attribute set here (no require loop).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local StatsConfig = require(ReplicatedStorage.Shared.Config.StatsConfig)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

local HeroStatsService = {}

type Saved = { Version: number, Spent: { [string]: number }, Respecs: number }

-- ===== Saved data =====

local function fresh(): Saved
	return { Version = StatsConfig.Version, Spent = {}, Respecs = 0 }
end

-- The player's stat data, made valid. Returns nil while data loads. `refunded` is true when the
-- saved points were given back (new Version, or a save that no longer fits the rules).
local function saved(player: Player): (Saved?, boolean)
	local data = PlayerData.get(player)
	if not data then
		return nil, false
	end
	local stats = data.HeroStats
	if type(stats) ~= "table" then
		stats = fresh()
		data.HeroStats = stats
		return stats, false
	end
	local respecs = if type(stats.Respecs) == "number" and stats.Respecs == stats.Respecs
		then math.max(0, math.floor(stats.Respecs))
		else 0
	if stats.Version ~= StatsConfig.Version or type(stats.Spent) ~= "table" then
		local hadPoints = type(stats.Spent) == "table" and next(stats.Spent) ~= nil
		stats = fresh()
		stats.Respecs = respecs
		data.HeroStats = stats
		return stats, hadPoints
	end
	stats.Respecs = respecs
	-- Points in a stat that no longer exists, above a lowered cap, or more than earned: refund all.
	local total = 0
	local broken = false
	for id, points in stats.Spent do
		local stat = if type(id) == "string" then StatsConfig.get(id) else nil
		if not stat or type(points) ~= "number" or points ~= points or points < 0 or points > stat.MaxPoints then
			broken = true
		else
			total += math.floor(points)
		end
	end
	if broken or total > StatsConfig.earned(LevelService.getLevel(player)) then
		stats.Spent = {}
		return stats, true
	end
	return stats, false
end

local function spent(stats: Saved, id: string): number
	local points = stats.Spent[id]
	return if type(points) == "number" then math.floor(points) else 0
end

local function unspent(player: Player, stats: Saved): number
	local total = 0
	for _, stat in StatsConfig.Stats do
		total += spent(stats, stat.Id)
	end
	return math.max(0, StatsConfig.earned(LevelService.getLevel(player)) - total)
end

-- Bonus share for a stat (0.2 = +20%). 0 while data loads.
local function bonus(player: Player, id: string): number
	local data = PlayerData.get(player)
	local stats = if data and type(data.HeroStats) == "table" then data.HeroStats else nil
	local stat = StatsConfig.get(id)
	if not stats or type(stats.Spent) ~= "table" or not stat then
		return 0
	end
	local points = stats.Spent[id]
	if type(points) ~= "number" or points ~= points then
		return 0
	end
	return math.clamp(math.floor(points), 0, stat.MaxPoints) * stat.PerPoint
end

function HeroStatsService.healthScale(player: Player): number
	return 1 + bonus(player, "Vitality")
end

function HeroStatsService.damageScale(player: Player): number
	return 1 + bonus(player, "Might")
end

function HeroStatsService.speedScale(player: Player): number
	return 1 + bonus(player, "Swiftness")
end

-- ===== Applying =====

local function applyHealth(player: Player)
	local character = player.Character
	if character and HealthService.get(character) then
		HealthService.setMaxHealth(
			character,
			math.round(KitService.maxHealth(player) * HeroStatsService.healthScale(player))
		)
	end
end

-- Speed: KitService.walkSpeed reads SpeedScale. Only a hero walking at their normal speed is
-- updated now; one slowed by an attack, guard or downed state gets it when that ends.
local function applySpeed(player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local before = if character then KitService.walkSpeed(character) else 0
	player:SetAttribute("SpeedScale", HeroStatsService.speedScale(player))
	if character and humanoid and math.abs(humanoid.WalkSpeed - before) < 0.01 then
		humanoid.WalkSpeed = KitService.walkSpeed(character)
	end
end

local function show(player: Player)
	local stats = saved(player)
	if not stats then
		return
	end
	for _, stat in StatsConfig.Stats do
		player:SetAttribute(StatsConfig.attribute(stat.Id), spent(stats, stat.Id))
	end
	player:SetAttribute("StatRespecCost", StatsConfig.respecCost(LevelService.getLevel(player), stats.Respecs))
	player:SetAttribute("StatPoints", unspent(player, stats)) -- last: the client refreshes on it
end

local function applyAll(player: Player)
	applyHealth(player)
	applySpeed(player)
	show(player)
end

-- ===== Requests =====

local function add(player: Player, id: string): (boolean, string)
	local stats = saved(player)
	local stat = StatsConfig.get(id)
	if not stats or not stat then
		return false, "Not ready yet"
	end
	if unspent(player, stats) < 1 then
		return false, "No points left. Level up to earn more!"
	end
	local now = spent(stats, id)
	if now >= stat.MaxPoints then
		return false, `{stat.Name} is maxed`
	end
	stats.Spent[id] = now + 1
	applyAll(player)
	return true, `{stat.Name} +1`
end

local function reset(player: Player): (boolean, string)
	local stats = saved(player)
	if not stats then
		return false, "Not ready yet"
	end
	if next(stats.Spent) == nil then
		return false, "Nothing to reset"
	end
	local cost = StatsConfig.respecCost(LevelService.getLevel(player), stats.Respecs)
	if cost > 0 and not RewardService.spendCoins(player, cost, "stat reset") then
		return false, `Reset costs {cost} coins`
	end
	stats.Spent = {}
	stats.Respecs += 1
	print(`[Stats] {player.Name} reset their stat points ({cost} coins)`)
	applyAll(player)
	return true, "Points returned. Spend them again!"
end

-- The same as a client request (also used by StudioTestHooks): ("Add", statId) | ("Reset").
function HeroStatsService.request(player: Player, kind: string, id: string?): (boolean, string)
	if kind == "Reset" then
		return reset(player)
	end
	return add(player, id or "")
end

local function validateRequest(kind: unknown, id: unknown): boolean
	if kind == "Reset" then
		return id == nil
	end
	return kind == "Add" and type(id) == "string" and StatsConfig.get(id) ~= nil
end

-- Call after LevelService.start() and before PlayerData.start() (registers onLoaded).
function HeroStatsService.start()
	HealthService.addDamageModifier(
		"hero stats",
		function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
			local attacker = info.attackerPlayer
			if attacker and target.player == nil then
				return amount * HeroStatsService.damageScale(attacker)
			end
			return amount
		end
	)
	HealthService.onSpawned(function(combatant: HealthService.Combatant)
		local player = combatant.player
		if player then
			task.defer(applyAll, player) -- after the registering code has finished
		end
	end)
	for level = 2, LevelConfig.MaxLevel do
		LevelService.addUnlock(level, `+{StatsConfig.PointsPerLevel} stat point`)
	end

	PlayerData.onLoaded(function(player: Player)
		local _, refunded = saved(player)
		applyAll(player)
		if refunded then
			player:SetAttribute("StatsRefunded", true) -- the client's StatsPanel shows a note
		end
	end)
	-- A level up earns points (and changes the reset price).
	LevelService.onLevelUp(function(player: Player)
		show(player)
	end)

	Remotes.onInvoke("StatRequest", validateRequest, function(player: Player, kind: any, id: any): any
		return { HeroStatsService.request(player, kind, id) }
	end)
end

return HeroStatsService

--!strict
-- Hero levels 1-50 and XP (Nir 29.11). Server only: no remote can grant XP. Numbers in LevelConfig.
-- Saved in PlayerData: Level (1-50) and Xp (progress inside the current level).
-- Mirrored to the player as attributes Level, Xp, XpNext (0 at max level) and as a "Level"
-- column in the player list. Every client plays the level-up burst when a hero's Level rises;
-- the hero also gets StageEvent "LevelUp" { level, unlocks } for the popup.
--
-- API for other systems (open world threads):
--   LevelService.addXp(player, amount, source)  -> XP actually added (0 if not loaded / max level)
--   LevelService.reward(player, source, scale?) -> addXp with LevelConfig.Xp[source]
--   LevelService.getLevel(player)               -> 1..50 (1 while data is loading)
--   LevelService.atLeast(player, level)         -> true if the hero is that level or higher
--   LevelService.onLevelUp(fn(player, newLevel, oldLevel))
--   LevelService.addUnlock(level, text)         -> extra line in that level's popup (e.g. a zone)
-- Client side: read the player's "Level" attribute.
--
-- XP sources wired here without touching their code: creature kills (HealthService.onDied),
-- wild camp clears (WildService.onCampCleared), arena waves and stages (RewardService.onProgress).
-- Gathering, bounties and quests call LevelService.reward from their own services.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local FriendBonusService = require(script.Parent.FriendBonusService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local WildService = require(script.Parent.WildService)
local Boosts = require(script.Parent.Boosts)

local LevelService = {}

type LevelUpListener = (player: Player, newLevel: number, oldLevel: number) -> ()
local levelUpListeners: { LevelUpListener } = {}
local extraUnlocks: { [number]: { string } } = {}

-- ===== Saved data =====

-- The player's level data, made valid (old saves get Level 1, Xp 0 from the template).
local function saved(player: Player): { [string]: any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.Level) ~= "number" or data.Level ~= data.Level then
		data.Level = 1
	end
	data.Level = math.clamp(math.floor(data.Level), 1, LevelConfig.MaxLevel)
	if type(data.Xp) ~= "number" or data.Xp ~= data.Xp or data.Xp < 0 then
		data.Xp = 0
	end
	return data
end

local function showLevel(player: Player, level: number, xp: number)
	player:SetAttribute("Xp", xp)
	player:SetAttribute("XpNext", LevelConfig.need(level))
	player:SetAttribute("Level", level) -- last: clients react to Level with Xp already set
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	local value = stats:FindFirstChild("Level")
	if not value then
		local created = Instance.new("IntValue")
		created.Name = "Level"
		created.Parent = stats
		value = created
	end
	(value :: IntValue).Value = level
end

-- ===== Aura (cosmetic, from LevelConfig.Unlocks) =====

local function applyAura(player: Player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local old = root:FindFirstChild(LevelConfig.AuraName)
	local level = player:GetAttribute("Level")
	local auraId = if type(level) == "number" then LevelConfig.auraAt(level) else nil
	local aura = if auraId then LevelConfig.Auras[auraId] else nil
	if old and old:GetAttribute("Aura") == auraId then
		return
	end
	if old then
		old:Destroy()
	end
	if not aura then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = LevelConfig.AuraName
	attachment:SetAttribute("Aura", auraId)
	attachment.Position = Vector3.new(0, -1.5, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(aura.Color)
	emitter.LightEmission = 1
	emitter.Rate = aura.Rate
	emitter.Lifetime = NumberRange.new(1, 1.6)
	emitter.Speed = NumberRange.new(1.5, 3)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = attachment
	attachment.Parent = root
end

local function watchCharacter(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if root and player.Character == character then
			applyAura(player)
		end
	end)
	if player.Character then
		task.spawn(applyAura, player)
	end
end

-- ===== Levels =====

local function unlockLines(level: number): { string }
	local lines = {}
	local unlock = LevelConfig.Unlocks[level]
	if unlock then
		table.insert(lines, unlock.Text)
	end
	for _, text in extraUnlocks[level] or {} do
		table.insert(lines, text)
	end
	return lines
end

-- Adds XP to a loaded player and levels them up. Returns the XP actually added.
function LevelService.addXp(player: Player, amount: number, source: string): number
	local data = saved(player)
	amount = math.floor(if amount == amount then amount else 0)
	if not data or amount <= 0 or data.Level >= LevelConfig.MaxLevel or not player.Parent then
		return 0
	end
	amount = FriendBonusService.apply(player, "xp", source, amount) -- +10% with a friend (open world only)
	amount = Boosts.apply(player, "Xp", amount) -- pet bonus
	local oldLevel = data.Level
	local xp = data.Xp + amount
	local level = oldLevel
	local unlocks = {}
	while level < LevelConfig.MaxLevel and xp >= LevelConfig.need(level) do
		xp -= LevelConfig.need(level)
		level += 1
		for _, line in unlockLines(level) do
			table.insert(unlocks, line)
		end
	end
	if level >= LevelConfig.MaxLevel then
		xp = 0
	end
	data.Level, data.Xp = level, xp
	showLevel(player, level, xp)
	if level > oldLevel then
		print(`[Level] {player.Name} level {oldLevel} -> {level} ({source})`)
		Remotes.fireClient("StageEvent", player, "LevelUp", { level = level, unlocks = unlocks })
		applyAura(player)
		for _, listener in levelUpListeners do
			local ok, err = pcall(listener, player, level, oldLevel)
			if not ok then
				warn(`LevelService: level-up listener failed: {err}`)
			end
		end
	end
	return amount
end

-- addXp with the LevelConfig.Xp amount for `source` (times scale). Unknown sources give nothing.
function LevelService.reward(player: Player, source: string, scale: number?): number
	local base = LevelConfig.Xp[source]
	if not base then
		warn(`LevelService: no XP for source "{source}" (add it to LevelConfig.Xp)`)
		return 0
	end
	return LevelService.addXp(player, base * (scale or 1), source)
end

function LevelService.getLevel(player: Player): number
	local data = saved(player)
	return if data then data.Level else 1
end

-- XP still needed to reach `target` level (0 when already there).
function LevelService.xpTo(player: Player, target: number): number
	local data = saved(player)
	if not data or data.Level >= target then
		return 0
	end
	local left = LevelConfig.need(data.Level) - data.Xp
	for level = data.Level + 1, target - 1 do
		left += LevelConfig.need(level)
	end
	return math.max(0, left)
end

function LevelService.atLeast(player: Player, level: number): boolean
	return LevelService.getLevel(player) >= level
end

function LevelService.onLevelUp(listener: LevelUpListener)
	table.insert(levelUpListeners, listener)
end

-- An extra line in the level-up popup for `level`, e.g. LevelService.addUnlock(10, "Zone: Ember Wastes").
function LevelService.addUnlock(level: number, text: string)
	extraUnlocks[level] = extraUnlocks[level] or {}
	table.insert(extraUnlocks[level], text)
end

local function isBoss(model: Model): boolean
	local typeId = model:GetAttribute("Creature")
	local def = if type(typeId) == "string" then WaveConfig.CreatureTypes[typeId] else nil
	return def ~= nil and def.Role == "Boss"
end

-- Call before PlayerData.start() (registers onLoaded).
function LevelService.start()
	PlayerData.onLoaded(function(player: Player)
		local data = saved(player)
		if data then
			showLevel(player, data.Level, data.Xp)
			applyAura(player)
		end
	end)
	Players.PlayerAdded:Connect(watchCharacter)
	for _, player in Players:GetPlayers() do
		watchCharacter(player)
	end

	-- Creature kills: the player whose hit finished it (arena and wild alike), plus in the wild
	-- everyone who helped (KillCredit).
	HealthService.onDied(function(target: HealthService.Combatant, info: HealthService.DamageInfo?)
		if target.team ~= "Creatures" then
			return
		end
		for _, player in KillCredit.credited(target, info) do
			LevelService.reward(player, if isBoss(target.model) then "BossKill" else "CreatureKill")
		end
	end)

	WildService.onCampCleared(function(player: Player, _campId: string, night: boolean)
		LevelService.reward(player, "CampClear", if night then LevelConfig.Xp.CampNightScale else 1)
	end)

	-- Arena progress (Orel's stages): listened to only, RewardService is unchanged.
	RewardService.onProgress(function(player: Player, kind: string, _amount: number)
		if kind == "WaveCleared" then
			LevelService.reward(player, "WaveCleared")
		elseif kind == "StageWon" or kind == "NightmareWon" or string.match(kind, "^Stage%d+Won$") then
			LevelService.reward(player, "StageWon")
		end
	end)
end

return LevelService

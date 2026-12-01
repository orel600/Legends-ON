--!strict
-- The shape of saved player data and how old saves are upgraded.
-- v2 (character select): LastClass ("" = none yet) and UnlockedClasses (all five in v1).
-- v3 (rewards): Coins, forge levels, clears and best times (seconds, 0 = none yet), Perks, Quests.
-- When the shape changes: bump VERSION, add migrations[old] that turns version old into old + 1.

export type Data = { [string]: any }

local PlayerDataSchema = {}

PlayerDataSchema.VERSION = 3

local ALL_CLASSES = { "Tank", "Warrior", "Archer", "Mage", "Assassin" }

-- Fresh data for a brand-new player.
function PlayerDataSchema.template(): Data
	return {
		LastClass = "",
		UnlockedClasses = table.clone(ALL_CLASSES),
		Coins = 0,
		Stage1Clears = 0,
		ForgeLevel = 0,
		ArmorLevel = 0,
		NightmareClears = 0,
		BestStage1Seconds = 0,
		BestNightmareSeconds = 0,
		Stage2Clears = 0,
		BestStage2Seconds = 0,
		Stage3Clears = 0,
		BestStage3Seconds = 0,
		Perks = {}, -- { ["Tank.Bulwark"] = true } (PerkConfig)
		Feats = { Done = {}, Count = {} }, -- achievements + secrets (FeatService / FeatConfig)
		Quests = { Day = 0, Ids = {}, Progress = {}, Claimed = {} }, -- today's daily quests (QuestConfig)
		Settings = {}, -- client settings (PrefsService): Music, Effects, Shake, UiSize
		TutorialStep = 0, -- first-time tutorial progress (PrefsService); filled in by migrate() for old saves
		Items = {}, -- town shop consumables { [itemId] = count } (Finral's ShopService)
		Titles = {}, -- owned titles { [titleId] = true } (ShopService)
		Title = "", -- equipped title id ("" = none)
		Resources = {}, -- gathered Wood / Stone { [item] = count } (GatherService); filled in by migrate() for old saves
		GatherTool = 1, -- gathering tool tier (GatherFunConfig.Tools); missing on old saves = 1
		Level = 1, -- hero level 1-50 (LevelService); filled in by migrate() for old saves
		Xp = 0, -- XP inside the current level (LevelService)
		-- Skill buttons per class (ClassSkillService, Gauche 4). V = ClassSkillConfig.SaveVersion: the
		-- sub-record carries its own version so it upgrades without touching the others.
		SkillLoadout = { V = 1, ByClass = {} },
		Daily = { LastDay = 0, Streak = 0 }, -- daily login streak (DailyService); filled in by migrate() for old saves
		Firsts = {}, -- analytics "first time" events already sent { [eventName] = true } (GameAnalytics)
		Pets = {}, -- hatched pets { [PetId] = count } (PetService)
		Pet = "", -- equipped pet id ("" = none)
		PetPity = {}, -- hatches in a row without each rarity { Epic = n, Legendary = n } (PetConfig.Pity)
		-- stat points (HeroStatsService / StatsConfig); its own Version refunds points when the system changes
		HeroStats = { Version = 1, Spent = {}, Respecs = 0 },
	}
end

-- migrations[n] upgrades data from version n to version n + 1.
local migrations: { [number]: (Data) -> Data } = {
	-- 1 -> 2: character select fields.
	[1] = function(data: Data): Data
		if type(data.LastClass) ~= "string" then
			data.LastClass = ""
		end
		if type(data.UnlockedClasses) ~= "table" then
			data.UnlockedClasses = table.clone(ALL_CLASSES)
		end
		return data
	end,
	-- 2 -> 3: rewards.
	[2] = function(data: Data): Data
		if type(data.Coins) ~= "number" then
			data.Coins = 0
		end
		if type(data.Stage1Clears) ~= "number" then
			data.Stage1Clears = 0
		end
		for _, key in
			{
				"ForgeLevel",
				"ArmorLevel",
				"NightmareClears",
				"BestStage1Seconds",
				"BestNightmareSeconds",
				"Stage2Clears",
				"BestStage2Seconds",
				"Stage3Clears",
				"BestStage3Seconds",
			}
		do
			if type(data[key]) ~= "number" then
				data[key] = 0
			end
		end
		if type(data.Perks) ~= "table" then
			data.Perks = {}
		end
		if type(data.Quests) ~= "table" then
			data.Quests = { Day = 0, Ids = {}, Progress = {}, Claimed = {} }
		end
		return data
	end,
}

-- Brings saved data up to VERSION and fills any top-level fields the save is missing.
-- Returns nil and a reason if the data cannot be upgraded.
function PlayerDataSchema.migrate(data: Data?, fromVersion: number?): (Data?, string?)
	if type(data) ~= "table" or type(fromVersion) ~= "number" then
		return nil, "saved record has no data table or no version"
	end
	if fromVersion > PlayerDataSchema.VERSION then
		return nil, `saved version {fromVersion} is newer than this server ({PlayerDataSchema.VERSION})`
	end
	local version = fromVersion
	while version < PlayerDataSchema.VERSION do
		local step = migrations[version]
		if not step then
			return nil, `no migration from version {version}`
		end
		data = step(data)
		version += 1
	end
	for key, value in PlayerDataSchema.template() do
		if data[key] == nil then
			data[key] = value
		end
	end
	return data, nil
end

return PlayerDataSchema

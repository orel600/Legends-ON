--!strict
-- The shape of saved player data and how old saves are upgraded.
-- v2 (character select): LastClass ("" = none yet) and UnlockedClasses (all five in v1).
-- v3 (rewards): Coins, forge levels, clears and best times (seconds, 0 = none yet), Perks, Quests.
-- When a field CHANGES MEANING or is RENAMED: bump VERSION, add migrations[old] that turns version old
-- into old + 1 (for a rename: copy the old key to the new one, then clear the old key). Never just
-- rename a key in the template: every existing save would start that field from zero.
-- ADDING a TOP-LEVEL field needs no bump and must not get one: migrate() fills every top-level
-- template key a save is missing (see the loop at the end). That loop does NOT go deeper, so a new
-- field INSIDE one of these records never reaches an existing save - the service that owns the
-- record fills its own fields, which is why each of them re-checks them on every access.
-- A save written under a higher VERSION is also REFUSED by any
-- server still running the lower one ("saved version is newer"), which kicks the player. So a bump
-- for a new field would only break the older build, Nir's test place included.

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
		-- Nir's open-world records. Each service still checks and fills its own fields on EVERY access
		-- (they are self-healing), so these defaults only declare the shape in one place and make the
		-- record exist before any service touches it. Empty values only: a default that looks like real
		-- progress would pass a service's own guard and be believed (see WildBounty below).
		Gear = { Owned = {}, Equipped = {} }, -- Armory: { [id] = true } / { [slot] = id } (GearService)
		WildGear = {}, -- bounty gear worn on the character { [gearId] = true } (WildGearService)
		WildTrophies = {}, -- elite trophies { [id] = count } (WildEliteService / GearService)
		-- the main story (StoryService): Chapters / Steps / Seen = { [Id] = true }, StepId "" = none,
		-- Progress 0. No V here on purpose: StoryService writes StoryConfig.Version itself after it has
		-- applied its renames, and a V we invented would make it skip them.
		Story = { Chapters = {}, Seen = {}, Steps = {}, StepId = "", Progress = 0 },
		Errands = { Active = "", Progress = 0, Done = {} }, -- town errands (ErrandService); "" = none
		-- landmarks, waystones, secrets, caches, lore found (WorldDiscoveryService)
		Discovery = { Places = {}, Secrets = {}, Lore = {}, Caches = {} },
		Collection = { Found = {}, Done = {} }, -- the Legends Book's pages (BookService)
		-- the hunter's camp bounty (WildBountyService). Deliberately EMPTY: the first bounty's Id comes
		-- from WildConfig.Bounties, which only that service reads, and its guard replaces a record that
		-- has neither Id nor Index. A placeholder Id = "" would be a string, pass that guard, and stick.
		WildBounty = {},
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

-- Repairs, in place, values a DataStore cannot keep or that would poison the save for good:
-- NaN / infinite numbers become 0 (a NaN coin count never compares, so it could never be spent or
-- fixed), and values of other kinds (Instances, Vector3s, functions...) or keys that are neither
-- strings nor numbers are dropped - one of those makes EVERY later save of the player fail.
-- Returns a list of what it changed ("Coins: NaN -> 0"), empty when the data was already clean.
local MAX_DEPTH = 20 -- deeper than any real record; stops a table that contains itself

local function sanitizeTable(t: { [any]: any }, path: string, depth: number, fixes: { string })
	for key, value in t do
		local keyType = type(key)
		local here = if path == "" then tostring(key) else `{path}.{tostring(key)}`
		if keyType ~= "string" and keyType ~= "number" then
			t[key] = nil
			table.insert(fixes, `{here}: key of type {keyType} dropped`)
		elseif keyType == "number" and (key ~= key or key == math.huge or key == -math.huge) then
			t[key] = nil
			table.insert(fixes, `{here}: bad number key dropped`)
		else
			local valueType = typeof(value)
			if valueType == "number" then
				if value ~= value or value == math.huge or value == -math.huge then
					t[key] = 0
					table.insert(fixes, `{here}: {tostring(value)} -> 0`)
				end
			elseif valueType == "table" then
				if depth >= MAX_DEPTH then
					t[key] = nil
					table.insert(fixes, `{here}: nested too deep, dropped`)
				else
					sanitizeTable(value, here, depth + 1, fixes)
				end
			elseif valueType ~= "string" and valueType ~= "boolean" then
				t[key] = nil
				table.insert(fixes, `{here}: value of type {valueType} dropped`)
			end
		end
	end
end

function PlayerDataSchema.sanitize(data: Data): { string }
	local fixes: { string } = {}
	sanitizeTable(data, "", 0, fixes)
	return fixes
end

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

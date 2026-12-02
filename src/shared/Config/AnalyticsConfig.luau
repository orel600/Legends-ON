--!strict
-- Player analytics (Asta 4, Nir 30.11): what we send to Roblox's built-in Analytics dashboard
-- (Creator Hub > your experience > Analytics > Funnels / Custom events), so we can see where new
-- players stop playing. GameAnalytics sends everything; nothing here changes gameplay.
-- Roblox only shows events from a published place (Studio test sessions send nothing).

local AnalyticsConfig = {
	Enabled = true,

	-- Onboarding funnel: logged once per player, in this order (Roblox counts each player once).
	-- Index = step number. Steps 2-5 follow the first-time tutorial (UiConfig.Tutorial):
	-- TutorialStep 1 -> step 2, 2 -> 3, 3 -> 4, DoneStep -> 5.
	OnboardingSteps = {
		"Joined", -- 1: a brand-new player's data loaded
		"TutorialStarted", -- 2: pressed "Let's go!"
		"LeftTown", -- 3: walked out of the gate
		"FirstWildKill", -- 4: beat a creature outside the walls
		"TutorialDone", -- 5: gathered wood / stone, tutorial finished
	},

	-- Custom events sent once per player EVER (saved in PlayerData.Firsts): the first time each
	-- thing happens. Value sent = minutes since the player first joined this session.
	Firsts = {
		Kill = "First_Kill",
		Gather = "First_Gather",
		Errand = "First_TownQuest",
		CampClear = "First_CampClear",
		ArenaWave = "First_ArenaWave",
		LevelUp = "First_LevelUp",
		DailyClaim = "First_DailyClaim",
	},
	-- First visit to a zone: "First_Zone_" .. zone id (Town, Meadow, FrostfangPeaks, ...).
	FirstZonePrefix = "First_Zone_",

	-- Custom events sent every time.
	Events = {
		LevelUp = "LevelUp", -- value = new level
		ZoneEntered = "ZoneEntered_", -- .. zone id; once per session per zone; value = minutes in session
		Session = "SessionMinutes", -- on leave; value = whole minutes played this session
		TutorialSkipped = "TutorialSkipped", -- value = the step the player skipped at
		DailyClaim = "DailyClaim", -- value = streak day
	},

	-- Economy (Creator Hub > Analytics > Economy): every coin earned (source) or spent (sink), from
	-- RewardService.addCoins / spendCoins. The reason text is matched against these Lua patterns in
	-- order; the first match names the item SKU and Roblox's transaction type
	-- (Enum.AnalyticsEconomyTransactionType: Gameplay, Shop, TimedReward, Onboarding, ...).
	Economy = {
		Currency = "Coins",
		Rules = {
			{ Pattern = "refund", Sku = "Refund", Type = "Gameplay" },
			{ Pattern = "^wave", Sku = "ArenaWave", Type = "Gameplay" },
			{ Pattern = "Stage", Sku = "ArenaStageClear", Type = "Gameplay" },
			{ Pattern = "^wild kill", Sku = "WildKill", Type = "Gameplay" },
			{ Pattern = "^world boss", Sku = "WorldBoss", Type = "Gameplay" },
			{ Pattern = "^wild camp", Sku = "WildCamp", Type = "Gameplay" },
			{ Pattern = "^wild elite", Sku = "WildElite", Type = "Gameplay" },
			{ Pattern = "^wild boss", Sku = "WildBoss", Type = "Gameplay" },
			{ Pattern = "^bounty", Sku = "Bounty", Type = "Gameplay" },
			{ Pattern = "^errand", Sku = "TownQuest", Type = "Gameplay" },
			{ Pattern = "^quest", Sku = "DailyQuest", Type = "TimedReward" },
			{ Pattern = "^daily", Sku = "DailyLogin", Type = "TimedReward" },
			{ Pattern = "^tutorial", Sku = "Tutorial", Type = "Onboarding" },
			{ Pattern = "^trade", Sku = "SellResources", Type = "Gameplay" },
			{ Pattern = "^perk", Sku = "Perk", Type = "Shop" },
			{ Pattern = "^armory", Sku = "Armory", Type = "Shop" },
			{ Pattern = "^tool upgrade", Sku = "GatherTool", Type = "Shop" },
			{ Pattern = "level %d+$", Sku = "ForgeUpgrade", Type = "Shop" }, -- HubService "<track> level N"
		},
		Fallback = { Earn = "OtherEarn", Spend = "TownShop" }, -- unmatched: shop item labels etc.
	},

	MinSessionSeconds = 10, -- shorter sessions (a crash on join) are not reported
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end
deepFreeze(AnalyticsConfig)

return AnalyticsConfig

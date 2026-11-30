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

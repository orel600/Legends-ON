--!strict
-- Feats (achievements) and secrets (Kat's research via Nir 30.11: a few hard goals and hidden ones,
-- shown as Roblox badges). FeatService awards each once, saved in PlayerData.Feats.
-- BadgeId: the Roblox badge to award with it. 0 = no badge yet (the feat still pops in game).
-- Badges are created on the game's Roblox page by its owner (Orel); paste the ids here.
-- Kind = what counts:
--   "Level"        reach hero level Goal
--   "CampClear"    clear wild camps (Goal in total); Night = true: only clears at night count
--   "EliteKill"    defeat elites (Goal in total);  "BossKill": the world boss (Goal times)
--   "StageWon" / "NightmareWon" / "Stage2Won" / "Stage3Won"   win that arena stage
--   "Forge"        reach forge level Goal on the weapon or armor track
--   "BothZones"    stand in Frostfang Peaks and the Ember Wastes in one visit (secret)

export type Feat = {
	Id: string, -- save key: never rename or reuse
	Name: string, -- player-facing
	Text: string, -- player-facing: how to earn it
	Kind: string,
	Goal: number,
	Night: boolean?,
	Secret: boolean?, -- not hinted anywhere until earned
	BadgeId: number,
}

local FeatConfig = {
	Feats = {
		{
			Id = "FirstCamp",
			Name = "Into the Wild",
			Text = "Clear your first creature camp",
			Kind = "CampClear",
			Goal = 1,
			BadgeId = 0,
		},
		{
			Id = "Camps25",
			Name = "Camp Breaker",
			Text = "Clear 25 creature camps",
			Kind = "CampClear",
			Goal = 25,
			BadgeId = 0,
		},
		{ Id = "Level10", Name = "Seasoned", Text = "Reach hero level 10", Kind = "Level", Goal = 10, BadgeId = 0 },
		{ Id = "Level25", Name = "Veteran", Text = "Reach hero level 25", Kind = "Level", Goal = 25, BadgeId = 0 },
		{ Id = "Level50", Name = "Legend", Text = "Reach hero level 50", Kind = "Level", Goal = 50, BadgeId = 0 },
		{
			Id = "Elites10",
			Name = "Elite Hunter",
			Text = "Defeat 10 elite creatures",
			Kind = "EliteKill",
			Goal = 10,
			BadgeId = 0,
		},
		{
			Id = "Gnarlhorn",
			Name = "Hornbreaker",
			Text = "Defeat the Gnarlhorn",
			Kind = "BossKill",
			Goal = 1,
			BadgeId = 0,
		},
		{
			Id = "Stage1",
			Name = "Arena Champion",
			Text = "Win Stage 1 of the arena",
			Kind = "StageWon",
			Goal = 1,
			BadgeId = 0,
		},
		{
			Id = "Nightmare",
			Name = "Nightmare Walker",
			Text = "Win Stage 1 on Nightmare",
			Kind = "NightmareWon",
			Goal = 1,
			BadgeId = 0,
		},
		{
			Id = "Mastery10",
			Name = "Master Smith",
			Text = "Reach forge level 10",
			Kind = "Forge",
			Goal = 10,
			BadgeId = 0,
		},
		-- Secrets
		{
			Id = "NightOwl",
			Name = "Night Owl",
			Text = "Clear 5 camps at night",
			Kind = "CampClear",
			Goal = 5,
			Night = true,
			Secret = true,
			BadgeId = 0,
		},
		{
			Id = "FrostFire",
			Name = "Frost and Fire",
			Text = "Stand in both Frostfang Peaks and the Ember Wastes in one visit",
			Kind = "BothZones",
			Goal = 1,
			Secret = true,
			BadgeId = 0,
		},
	} :: { Feat },
	Text = {
		Earned = "Achievement: {name}! {text}",
		Secret = "Secret found: {name}! {text}",
		-- Asta 2.12 (phone): a long line ran off both screen edges. Past MaxNoticeLength the notice
		-- drops the description (the Legends Book still shows it).
		EarnedShort = "Achievement: {name}!",
		SecretShort = "Secret found: {name}!",
		MaxNoticeLength = 32, -- "Achievement: Hornbreaker! Defeat the Gnarlhorn" (46) still overflowed
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(FeatConfig)
return FeatConfig

--!strict
-- Making gathering fun (Nir 29.11: "as fun and exciting as possible"). Adds on top of GatherConfig:
--  * Lucky hits: a chance on every swing to hit for triple (big gold "CRIT!", stronger shake).
--  * Frenzy: keep gathering without a break and the streak fills up; when it is full you go into a
--    short Frenzy (faster swings, more per hit, a fire badge on screen).
--  * Golden trees and crystal rocks: some nodes grow back glowing. They give much more and always
--    drop a rare find.
--  * Rare finds: Amber from trees, Crystal from rocks. Kept (never sold), used to upgrade tools.
--  * Tool upgrades at the Timber Trader: Steel, Golden, Crystal tools. Each is faster, hits harder,
--    lands more lucky hits and finds more rares, and looks different in your hands.
--  * Sounds for every chop, crack, crash, crit, rare find, Frenzy and upgrade.
-- Server decides every roll (GatherFun); clients only draw it (GatherJuice, GatherFx).
-- All numbers are PROPOSALS: tune after a phone playtest.

export type ToolTier = {
	Name: string, -- player-facing
	Cost: { [string]: number }, -- items to buy this tier (GatherConfig.Items keys); empty for the start tier
	Coins: number, -- coins to buy this tier
	ExtraPerHit: number, -- added to every hit
	CooldownMult: number, -- swing cooldown x this (lower = faster)
	CritChance: number, -- 0..1 per hit
	RareChance: number, -- 0..1 per break (golden nodes always drop)
	Head: Color3, -- axe blade / pickaxe head
	Handle: Color3,
	Glow: boolean, -- the head shines (neon + light)
}

export type SoundDef = {
	Ids: { string }, -- candidates in order; the first that loads is used, none = silent
	Volume: number,
	Pitch: { number }, -- { min, max } random each play
	Range: number, -- studs; silent beyond this
	-- Our own sounds (CustomAudioIds names), each with its own volume. Every one that loads is used,
	-- picked at random per play, with CustomPitch; none loaded = the Ids / Volume / Pitch above.
	Custom: { { Name: string, Volume: number } }?,
	CustomPitch: { number }?,
}

local C = Color3.fromRGB

local GatherFunConfig = {
	-- ===== Lucky hits =====
	CritMult = 3, -- a lucky hit gives this many times the hit

	-- ===== Frenzy =====
	StreakWindow = 6, -- seconds between two hits before the streak is lost (Asta 29.11: 3 s broke on every tree fall)
	FrenzyAt = 10, -- hits in a row to start a Frenzy (about 3 trees or rocks)
	FrenzySeconds = 8,
	FrenzyExtraPerHit = 1, -- added to every hit during a Frenzy
	FrenzyCooldownMult = 0.65, -- swings this much faster during a Frenzy

	-- ===== Golden nodes =====
	GoldenChance = 0.12, -- each tree or rock, when placed and every time it grows back
	GoldenBonusMult = 3, -- break bonus x this
	GoldenAttribute = "Golden", -- on the node's model (clients draw the glow)
	GoldenColor = { Tree = C(255, 196, 60), Rock = C(110, 220, 255) },

	-- ===== Rare finds =====
	Rare = { Tree = "Amber", Rock = "Crystal" }, -- which rare each node kind drops
	RareFindText = "RARE FIND! +1 {item}",

	-- ===== Tools =====
	ToolAttribute = "GatherTool", -- player attribute: the tier index (1 = the starting tools)
	SaveKey = "GatherTool", -- saved data field: tier index
	Tools = {
		{
			Name = "Old Tools",
			Cost = {},
			Coins = 0,
			ExtraPerHit = 0,
			CooldownMult = 1,
			CritChance = 0.1,
			RareChance = 0.05,
			Head = C(170, 172, 180),
			Handle = C(118, 80, 48),
			Glow = false,
		},
		{
			Name = "Steel Tools",
			Cost = { Wood = 30, Stone = 20 },
			Coins = 25,
			ExtraPerHit = 1,
			CooldownMult = 0.9,
			CritChance = 0.14,
			RareChance = 0.07,
			Head = C(215, 225, 235),
			Handle = C(60, 44, 34),
			Glow = false,
		},
		{
			Name = "Golden Tools",
			Cost = { Wood = 80, Stone = 60, Amber = 2, Crystal = 2 },
			Coins = 100,
			ExtraPerHit = 2,
			CooldownMult = 0.8,
			CritChance = 0.18,
			RareChance = 0.1,
			Head = C(255, 196, 60),
			Handle = C(90, 40, 30),
			Glow = false,
		},
		{
			Name = "Crystal Tools",
			Cost = { Wood = 150, Stone = 120, Amber = 5, Crystal = 5 },
			Coins = 300,
			ExtraPerHit = 3,
			CooldownMult = 0.7,
			CritChance = 0.24,
			RareChance = 0.14,
			Head = C(110, 220, 255),
			Handle = C(40, 40, 70),
			Glow = true,
		},
	} :: { ToolTier },

	Upgrade = {
		PromptName = "UpgradePrompt",
		ActionText = "Upgrade tools", -- each client rewrites it with its own next tier and cost
		HoldSeconds = 0.4, -- so it is never bought by accident
		Text = {
			Done = "You got {tool}! Faster swings, more lucky hits.",
			Max = "Your Crystal Tools are the best there are.",
			NeedCoins = "{tool} costs {coins} coins.",
			NeedItems = "{tool} needs {items}.",
		},
	},

	-- ===== Sounds (client) =====
	-- PLACEHOLDERS: sounds that ship inside every Roblox client (always load, no upload).
	-- QUINN: audition on a phone; swap for better library ids here, no code change needed.
	-- Our own sounds (Custom) win once their ids are filled in Config.CustomAudioIds.
	SoundsVolume = 1,
	CustomPitch = { 0.95, 1.05 }, -- default small random pitch for our own sounds
	Sounds = {
		Chop = {
			Ids = { "rbxasset://sounds/hit.wav" },
			Volume = 0.7,
			Pitch = { 0.55, 0.7 },
			Range = 70,
			Custom = { { Name = "lo_chop_1", Volume = 0.4 }, { Name = "lo_chop_2", Volume = 0.4 } },
		},
		Mine = {
			Ids = { "rbxasset://sounds/collide.wav" },
			Volume = 0.8,
			Pitch = { 1.1, 1.35 },
			Range = 70,
			Custom = { { Name = "lo_mine_1", Volume = 0.6 }, { Name = "lo_mine_2", Volume = 1.2 } },
		},
		Crit = {
			Ids = { "rbxasset://sounds/swordlunge.wav" },
			Volume = 0.8,
			Pitch = { 1.1, 1.25 },
			Range = 80,
			Custom = { { Name = "lo_crit", Volume = 0.5 } },
		},
		TreeCrash = {
			Ids = { "rbxasset://sounds/snap.wav" },
			Volume = 1,
			Pitch = { 0.35, 0.45 },
			Range = 120,
			Custom = { { Name = "lo_tree_crash", Volume = 0.5 } },
		},
		RockBurst = {
			Ids = { "rbxasset://sounds/collide.wav" },
			Volume = 1,
			Pitch = { 0.45, 0.55 },
			Range = 120,
			Custom = { { Name = "lo_rock_burst", Volume = 0.6 } },
		},
		Rare = {
			Ids = { "rbxasset://sounds/electronicpingshort.wav" },
			Volume = 0.9,
			Pitch = { 1.45, 1.55 },
			Range = 150,
			Custom = { { Name = "lo_rare", Volume = 0.7 } },
			CustomPitch = { 1, 1 }, -- a melody: keep it in tune
		},
		Frenzy = {
			Ids = { "rbxasset://sounds/unsheath.wav" },
			Volume = 0.9,
			Pitch = { 0.8, 0.85 },
			Range = 80,
			Custom = { { Name = "lo_frenzy", Volume = 0.5 } },
		},
		Upgrade = {
			Ids = { "rbxasset://sounds/electronicpingshort.wav" },
			Volume = 1,
			Pitch = { 0.9, 0.95 },
			Range = 100,
			Custom = { { Name = "lo_upgrade", Volume = 0.6 } },
			CustomPitch = { 1, 1 },
		},
		Golden = {
			Ids = { "rbxasset://sounds/electronicpingshort.wav" },
			Volume = 0.5,
			Pitch = { 2, 2.1 },
			Range = 60,
			Custom = { { Name = "lo_golden", Volume = 1.5 } },
			CustomPitch = { 1, 1 },
		},
	} :: { [string]: SoundDef },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(GatherFunConfig)
return GatherFunConfig

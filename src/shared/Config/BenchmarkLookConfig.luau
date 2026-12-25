--!strict
-- The Stormguard + Skyfall benchmark A/B switch (Orel 12-05: the benchmark is the only mission until he
-- reviews it). One runtime switch, live, no respawn: the workspace attribute below (set it on the
-- SERVER in Studio Play so every client gets it). true = the benchmark look: HeroSurface on the
-- Warrior body (even with HeroSurfaceConfig.Enabled false), the Warrior's cyan rim (HeroRimConfig),
-- and the EnergyImpact binding on Skyfall (VFXLibraryConfig.Bindings, Benchmark = true). false = exactly
-- the old look.
-- LO-STAGE0 (Orel 12-25, item 1): the benchmark look GRADUATED: it is the live Warrior configuration
-- (Live below). Unset attribute = Live; the attribute still forces it for an A/B film (false = the old
-- look, true = the benchmark look). Every look piece above is Warrior-only data, so no other class
-- changes. Rollback: Live = false (or git revert of the Stage 0 commit).

local StormrendConfig = require(script.Parent.StormrendConfig)

local BenchmarkLookConfig = {
	Attribute = "BenchmarkLook",
	Live = true, -- LO-STAGE0: the look with the attribute unset (every live server)
	-- Skyfall with the library impact on: EnergyImpact owns the screen layer of the landing (its grade +
	-- 2 invert frames, its light, its shake), so WarriorFX's own Skyfall_Base drops these (one designed
	-- hit, not two competing ones). WarriorFX keeps its WN2 frames, its world bursts and rings, its sounds.
	SkyfallAction = "ClassWarriorSkyfall",
	SkyfallDrops = { Shake = true, Light = true, Post = true } :: { [string]: boolean },
	-- DANA A3 (12-05): under the benchmark look the weapon loses its purple (BenchmarkRetint): Exact
	-- colours first, then any colour in the purple hue band (ToHSV hue, 0-1) with at least SatMin
	-- saturation becomes Dark (value below DarkBelow) or Light. Live; originals restored when off.
	WeaponRetint = {
		Warrior = {
			Exact = {
				{ From = StormrendConfig.Colors.Hilt, To = Color3.fromHex("1A1D24") }, -- gunmetal guard / hilt
				{ From = StormrendConfig.Colors.Core, To = Color3.fromHex("4DE8FF") }, -- cyan gem / pommel
			},
			Band = {
				HueMin = 0.68, -- violet ...
				HueMax = 0.95, -- ... to magenta-pink
				SatMin = 0.2,
				DarkBelow = 0.3,
				Dark = Color3.fromHex("1A1D24"),
				Light = Color3.fromHex("4DE8FF"),
			},
		},
	} :: {
		[string]: {
			Exact: { { From: Color3, To: Color3 } },
			Band: {
				HueMin: number,
				HueMax: number,
				SatMin: number,
				DarkBelow: number,
				Dark: Color3,
				Light: Color3,
			},
		},
	},
	-- Studio only (RunService:IsStudio()): workspace attribute true = no cooldowns (QA films a skill
	-- several times in a row). Live servers ignore it.
	QANoCooldownAttribute = "QANoCooldown",
	-- Real-phone benchmark test (MAX 12-05). ONLY in these places AND for these accounts: the hero's
	-- skill unlock level is treated as Level (session only, never saved: the real level, XP and the
	-- saved skill loadout are untouched) and Skills[class] is put on skill button 1. In these places
	-- the benchmark look is also on by default (workspace attribute set at server start, if unset).
	-- Everyone else, and every other place (live included), gets nothing.
	-- TO REMOVE after the benchmark: empty PlaceIds (or delete this block and the
	-- BenchmarkLookConfig.isTester calls in ClassSkillService and BenchmarkWeapon).
	Tester = {
		PlaceIds = { 76422502174850 }, -- the LegendsOn group test place
		UserIds = { 11982446898, 11983118048 }, -- Orel's and Nir's accounts
		Level = 30,
		Skills = { Warrior = "ClassWarriorSkyfall" } :: { [string]: string },
	},
	WeaponOriginalAttribute = "BenchOrigColor",
}

-- A benchmark tester here and now (Tester above): this place AND this account.
function BenchmarkLookConfig.isTester(userId: number): boolean
	local tester = BenchmarkLookConfig.Tester
	return table.find(tester.PlaceIds, game.PlaceId) ~= nil and table.find(tester.UserIds, userId) ~= nil
end

-- This place turns the benchmark look on by default (a tester place).
function BenchmarkLookConfig.testerPlace(): boolean
	return table.find(BenchmarkLookConfig.Tester.PlaceIds, game.PlaceId) ~= nil
end

-- The benchmark look now: the workspace attribute when set (the A/B switch), else Live.
function BenchmarkLookConfig.on(): boolean
	local forced = workspace:GetAttribute(BenchmarkLookConfig.Attribute)
	if type(forced) == "boolean" then
		return forced
	end
	return BenchmarkLookConfig.Live
end

return BenchmarkLookConfig

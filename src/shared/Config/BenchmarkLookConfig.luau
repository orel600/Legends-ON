--!strict
-- The Stormguard + Skyfall benchmark A/B switch (Orel 12-05: the benchmark is the only mission until he
-- reviews it). One runtime switch, live, no respawn: the workspace attribute below (set it on the
-- SERVER in Studio Play so every client gets it). true = the benchmark look: HeroSurface on the
-- Warrior body (even with HeroSurfaceConfig.Enabled false), the Warrior's cyan rim (HeroRimConfig),
-- and the EnergyImpact binding on Skyfall (VFXLibraryConfig.Bindings, Benchmark = true). false (or
-- unset) = exactly the old look.

local StormrendConfig = require(script.Parent.StormrendConfig)

-- PER CLASS (MAX 12-05: Orel approved the benchmark; the other classes follow one at a time, Tank first).
-- A class joins the benchmark look with DATA only, all keyed by class name:
--   Classes[class] = true                     this switch covers it (false = always its old look)
--   ModelSwapConfig.BenchmarkRigs[class]      its benchmark body (template name + group asset id)
--   HeroSurfaceConfig.ByClass[class]          its body's PBR maps (Rig = that body, Template = Surfaces/<name>)
--   ArmorSetConfig.BenchmarkWorn[class]       the armour set it wears (a Sets entry with Build pieces)
--   HeroRimConfig.ByClass / BenchmarkOnly     its rim lights (BenchmarkOnly = only under this switch)
--   WeaponRetint[class]                       its weapon recolour (BenchmarkWeapon / BenchmarkRetint)
--   HeroImpact[class]                         the skill whose impact the VFX library owns (+ Bindings)
--   Tester.Skills[class]                      the skill the testers get on button 1
-- Nothing listed = nothing changes for that class.

local BenchmarkLookConfig = {
	Attribute = "BenchmarkLook",
	-- which classes the switch covers (the workspace attribute AND this; onFor below)
	Classes = {
		Warrior = true,
		Tank = true, -- ON (MAX 12-05): Benchmark A body + ClaudeV2 graded set (ARI art/tank-bench-a @ 90c7258)
		Archer = false,
		Mage = false,
		Assassin = false,
	} :: { [string]: boolean },
	-- Per class: the skill whose impact the VFX library owns under the look (VFXLibraryConfig.Bindings,
	-- Benchmark = true) and what the class's own FX drops on it so there is one designed hit, not two.
	-- Warrior: EnergyImpact owns Skyfall's screen layer (its grade + 2 invert frames, its light, its
	-- shake), so WarriorFX's own Skyfall_Base drops these; it keeps its WN2 frames, world bursts, rings,
	-- sounds.
	HeroImpact = {
		Warrior = { Action = "ClassWarriorSkyfall", Drops = { Shake = true, Light = true, Post = true } },
	} :: { [string]: { Action: string, Drops: { [string]: boolean } } },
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

-- The switch itself (the workspace attribute), for every class.
function BenchmarkLookConfig.on(): boolean
	return workspace:GetAttribute(BenchmarkLookConfig.Attribute) == true
end

-- The benchmark look for this class right now: the switch is on AND the class is in Classes.
function BenchmarkLookConfig.onFor(class: unknown): boolean
	return type(class) == "string" and BenchmarkLookConfig.Classes[class] == true and BenchmarkLookConfig.on()
end

-- The class's HeroImpact drops when `actionId` is its benchmark impact skill and the look is on, else nil.
function BenchmarkLookConfig.impactDrops(class: string, actionId: string): { [string]: boolean }?
	local spec = BenchmarkLookConfig.HeroImpact[class]
	if spec and spec.Action == actionId and BenchmarkLookConfig.onFor(class) then
		return spec.Drops
	end
	return nil
end

return BenchmarkLookConfig

--!strict
-- The Stormguard + Skyfall benchmark A/B switch (Orel 12-05: the benchmark is the only mission until he
-- reviews it). One runtime switch, live, no respawn: the workspace attribute below (set it on the
-- SERVER in Studio Play so every client gets it). true = the benchmark look: HeroSurface on the
-- Warrior body (even with HeroSurfaceConfig.Enabled false), the Warrior's cyan rim (HeroRimConfig),
-- and the EnergyImpact binding on Skyfall (VFXLibraryConfig.Bindings, Benchmark = true). false (or
-- unset) = exactly the old look.

local BenchmarkLookConfig = {
	Attribute = "BenchmarkLook",
	-- Skyfall with the library impact on: EnergyImpact owns the screen layer of the landing (its grade +
	-- 2 invert frames, its light, its shake), so WarriorFX's own Skyfall_Base drops these (one designed
	-- hit, not two competing ones). WarriorFX keeps its WN2 frames, its world bursts and rings, its sounds.
	SkyfallAction = "ClassWarriorSkyfall",
	SkyfallDrops = { Shake = true, Light = true, Post = true } :: { [string]: boolean },
}

function BenchmarkLookConfig.on(): boolean
	return workspace:GetAttribute(BenchmarkLookConfig.Attribute) == true
end

return BenchmarkLookConfig

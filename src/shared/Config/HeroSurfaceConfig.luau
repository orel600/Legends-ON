--!strict
-- PBR SurfaceAppearance on a class's rigged hero body (Benchmark A, docs/art/benchmark-a-warrior.md,
-- art/char/warrior/benchmark_a/README.md). Applied by the server to the body MeshPart of each spawned
-- rigged visual (HeroSurface.luau), so every player sees it. OFF by default: on once the maps are
-- uploaded to LegendsOn and the ids filled in below (PC operator, after ARI's export).
-- Map ids: "" = not uploaded (that map is left out); a class with no ColorMap id is skipped whole,
-- since an empty ColorMap would blank the body's own texture.

export type Surface = {
	-- the body these maps are painted for (their UV layout): the rig template ModelSwap uses for the class
	-- under the benchmark look (ModelSwapConfig.BenchmarkRigs); the maps go on that body only
	Rig: string,
	-- the pre-authored SurfaceAppearance to clone (ServerStorage.Models.Surfaces.<Template>, from
	-- assets/models/Surfaces/<Template>.rbxmx): scripts may not write the map Content properties (they
	-- need the Plugin capability), so the maps below are only the fallback attempt
	Template: string,
	ColorMap: string,
	RoughnessMap: string,
	MetalnessMap: string,
	NormalMap: string,
	EmissiveMask: string, -- SurfaceAppearance.EmissiveMaskContent (glow colour comes from the ColorMap)
	EmissiveStrength: number,
	EmissiveTint: Color3,
}

local HeroSurfaceConfig = {
	Enabled = false,
	Name = "HeroSurface", -- the SurfaceAppearance instance's name
	SurfacesFolder = "Surfaces", -- ServerStorage.Models.<this>: the cloned SurfaceAppearance templates
	ByClass = {
		-- Body v3 (art/benchmark-a-warrior @ e98b48a, eyes + emissive v3; LegendsOn uploads 12-05). These
		-- maps fit the re-unwrapped benchA body only (char_warrior_rig_benchA), never the old rig's UVs.
		Warrior = {
			Rig = "SwordFighterRigBenchA",
			Template = "WarriorBenchA",
			ColorMap = "122435652542449",
			RoughnessMap = "82505186929396",
			MetalnessMap = "102729789231404",
			NormalMap = "", -- (none)
			EmissiveMask = "94167157403587",
			EmissiveStrength = 3, -- 2-4
			EmissiveTint = Color3.new(1, 1, 1),
		},
		-- Tank Benchmark A (art/tank-bench-a @ 29e1dd4, LegendsOn uploads 12-05, tank-benchA-ids.json): fits
		-- the re-unwrapped benchA body only (char_tank_rig_benchA).
		Tank = {
			Rig = "TankRigBenchA",
			Template = "TankBenchA",
			ColorMap = "90277403641862",
			RoughnessMap = "74284607513130",
			MetalnessMap = "70779878263992",
			NormalMap = "", -- (none)
			EmissiveMask = "99525797849554",
			EmissiveStrength = 3, -- 2-4
			EmissiveTint = Color3.new(1, 1, 1),
		},
		-- Next class: Rig = its ModelSwapConfig.BenchmarkRigs name, Template = its
		-- assets/models/Surfaces/<Template>.rbxmx (ARI, maps authored in Studio), map ids from the upload.
	} :: { [string]: Surface },
}

return HeroSurfaceConfig

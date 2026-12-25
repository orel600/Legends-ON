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
	-- LO-STAGE0 (Orel 12-25, item 1): ON for the live Warrior (ByClass has the Warrior only). HeroSurface
	-- still puts the maps only on the body they were painted for (Rig), so a non-V6 body stays bare.
	Enabled = true,
	Name = "HeroSurface", -- the SurfaceAppearance instance's name
	SurfacesFolder = "Surfaces", -- ServerStorage.Models.<this>: the cloned SurfaceAppearance templates
	ByClass = {
		-- Body v3 (art/benchmark-a-warrior @ e98b48a, eyes + emissive v3; LegendsOn uploads 12-05). These
		-- maps fit the re-unwrapped benchA body only (char_warrior_rig_benchA), never the old rig's UVs.
		Warrior = {
			-- Warrior AAA (12-10): the Stormforged trimmed body keeps the benchA UVs (hidden faces removed only);
			-- rollback = "SwordFighterRigBenchA"
			-- Correction pass v4 (12-10): the full benchA body in a dark quilted gambeson (the old texture had the
			-- previous armour painted on it). Rollback: Rig "SwordFighterRigStormforged", Template "WarriorBenchA".
			-- V6 (12-10): black cloth / leather gloves / dark hair, face kept (WAR6_Body_ColorMap), no helmet.
			-- Rollback: Rig "SwordFighterRigBenchA", Template "WarriorUndersuit5".
			-- LO-STAGE0 (12-25, film finding): the TEMPLATE is what renders (HeroSurface clones it; scripts
			-- cannot write map Content). The ids below now match assets/models/Surfaces/WarriorUndersuit6.rbxmx:
			-- the V6 body colour map (WAR6_Body_ColorMap, armor_stormforged6/ids_textures.json) and the v4 body
			-- normal (WAR4_Body_normal). No V6 body roughness / metalness / emissive map exists yet; adding one
			-- is an art + template change (new maps, group upload, re-saved template), not code.
			-- The ids listed here before (Color 122435652542449, Rough 82505186929396, Metal 102729789231404,
			-- Emissive 94167157403587) never rendered on V6; the last three are WarriorBenchA's (benchA paint).
			Rig = "SwordFighterRigV6",
			Template = "WarriorUndersuit6",
			ColorMap = "80362342429535",
			RoughnessMap = "", -- (none in the template)
			MetalnessMap = "", -- (none in the template)
			NormalMap = "70657666384020",
			EmissiveMask = "", -- (none in the template)
			EmissiveStrength = 3, -- 2-4
			EmissiveTint = Color3.new(1, 1, 1),
		},
	} :: { [string]: Surface },
}

return HeroSurfaceConfig

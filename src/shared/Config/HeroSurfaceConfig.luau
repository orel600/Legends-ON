--!strict
-- PBR SurfaceAppearance on a class's rigged hero body (Benchmark A, docs/art/benchmark-a-warrior.md,
-- art/char/warrior/benchmark_a/README.md). Applied by the server to the body MeshPart of each spawned
-- rigged visual (HeroSurface.luau), so every player sees it. OFF by default: on once the maps are
-- uploaded to LegendsOn and the ids filled in below (PC operator, after ARI's export).
-- Map ids: "" = not uploaded (that map is left out); a class with no ColorMap id is skipped whole,
-- since an empty ColorMap would blank the body's own texture.

export type Surface = {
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
	ByClass = {
		-- assets/char/warrior/benchmark_a/: warrior_color_v2.png, warrior_roughness.png,
		-- warrior_metalness.png, warrior_emissive_mask.png (README: strength ~2-4, tint white)
		Warrior = {
			ColorMap = "",
			RoughnessMap = "",
			MetalnessMap = "",
			NormalMap = "",
			EmissiveMask = "",
			EmissiveStrength = 3,
			EmissiveTint = Color3.new(1, 1, 1),
		},
	} :: { [string]: Surface },
}

return HeroSurfaceConfig

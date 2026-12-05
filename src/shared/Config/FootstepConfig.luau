--!strict
-- Footsteps by ground (feel pass 5.12, Nir yes). Client only, cosmetic. The ground comes from MoveFx's
-- probe (zone kind first, then the material under the feet), so no extra raycasts.
-- Silent until our own takes are uploaded (CustomAudioIds lo_step_*): until then Roblox's default
-- running sound keeps playing as before. Once a surface loads, the default one is muted.

local FootstepConfig = {
	StrideStuds = 5.2, -- one step per this many studs run (walk 16 = about 3 steps a second)
	MinSpeed = 4, -- studs/s on the ground before steps play
	Range = 45, -- studs from the camera: other heroes' steps past this are not played
	MaxHeroes = 6, -- other heroes with steps at once (your own always plays)
	OwnVolume = 0.32, -- under combat (swings 0.5, hits 0.3-0.5): steps are texture, not a feature
	OtherVolume = 0.22,
	Pitch = { 0.92, 1.08 }, -- random per step
	LandVolumeScale = 1.6, -- a jump landing: one louder, lower step
	LandPitch = 0.85,
	LandMinFall = 18, -- studs/s down at touch-down before the landing step plays
	RollOffMaxDistance = 50,

	-- Ground key (zone Kind or material name) -> surface. Missing = Default.
	Surfaces = {
		Frost = "Snow",
		Ember = "Ash",
		Grass = "Grass",
		LeafyGrass = "Grass",
		Ground = "Grass",
		Mud = "Grass",
		Pebble = "Ash",
		Sand = "Ash",
		Sandstone = "Ash",
		Salt = "Ash",
		Basalt = "Ash",
		CrackedLava = "Ash",
		Snow = "Snow",
		Glacier = "Snow",
		Ice = "Snow",
		Wood = "Wood",
		WoodPlanks = "Wood",
		Fabric = "Wood", -- rugs and tents sit on wooden floors
		Slate = "Stone",
		Rock = "Stone",
		Cobblestone = "Stone",
		Brick = "Stone",
		Concrete = "Stone",
		Asphalt = "Stone",
		Limestone = "Stone",
		Granite = "Stone",
		Marble = "Stone",
		Metal = "Stone",
		DiamondPlate = "Stone",
		Plastic = "Stone",
		SmoothPlastic = "Stone",
	} :: { [string]: string },
	Default = "Grass",
	Silent = { Water = true, Air = true } :: { [string]: boolean },

	-- Surface -> our takes (CustomAudioIds names) and a volume trim per surface (evened out by
	-- measured loudness after upload). Never the same take twice in a row.
	Takes = {
		Grass = { Names = { "lo_step_grass_1", "lo_step_grass_2", "lo_step_grass_3" }, Volume = 1 },
		Stone = { Names = { "lo_step_stone_1", "lo_step_stone_2", "lo_step_stone_3" }, Volume = 1 },
		Wood = { Names = { "lo_step_wood_1", "lo_step_wood_2", "lo_step_wood_3" }, Volume = 1 },
		Snow = { Names = { "lo_step_snow_1", "lo_step_snow_2", "lo_step_snow_3" }, Volume = 1 },
		Ash = { Names = { "lo_step_ash_1", "lo_step_ash_2", "lo_step_ash_3" }, Volume = 1 },
	} :: { [string]: { Names: { string }, Volume: number } },
}

return FootstepConfig

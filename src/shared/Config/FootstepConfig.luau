--!strict
-- Footsteps by ground (feel pass 5.12, Nir yes). Client only, cosmetic. The ground comes from MoveFx's
-- probe (zone kind first, then the material under the feet), so no extra raycasts.
-- Silent until our own takes are uploaded (CustomAudioIds lo_step_*): until then Roblox's default
-- running sound keeps playing as before. Once a surface loads, the default one is muted.

local FootstepConfig = {
	StrideStuds = 5.2, -- one step per this many studs at walk speed 16 (about 3 steps a second)
	-- Faster = longer strides, not just more steps (Kat 5.12): stride grows with sqrt(speed / 16).
	StrideSpeedRef = 16,
	StrideScale = { 0.75, 1.5 }, -- clamp of that growth
	-- Foot plants (Kat 5.12): a step plays the frame a foot stops coming down near the ground.
	FootParts = { "LeftFoot", "RightFoot" },
	PlantFallEpsilon = 0.01, -- studs per frame a foot must drop to count as coming down
	-- Asta 3 5.12: at 0.45 the left foot's mid-swing pause (0.43 up) counted as a plant -> a limp.
	PlantBand = 0.25, -- studs above the lowest recent foot height that still counts as the ground
	StepMinGap = 0.12, -- seconds between any two steps of one hero (no double step at walk start)
	PlantLowDrift = 0.01, -- studs per frame the remembered lowest height creeps back up
	PlantMinGap = 0.16, -- seconds between two plants of the same foot (jitter guard)
	MinSpeed = 4, -- studs/s on the ground before steps play
	Range = 45, -- studs from the camera: other heroes' steps past this are not played
	MaxHeroes = 6, -- other heroes with steps at once (your own always plays)
	-- Felt, not heard (Kat 5.12): the walk files' steps land near -10 dB peak, so 0.18 puts them about
	-- 8 dB under the hit impacts. Others' steps quieter still.
	OwnVolume = 0.18,
	OtherVolume = 0.12,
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

	-- Surface -> takes. One uploaded file per surface holds a slow walk of several steps (ElevenLabs
	-- gave silence or several steps for "one single footstep", 5.12); each take plays one step of it
	-- through a PlaybackRegion (Start, Length in seconds; onsets measured by Asta 3 with ffmpeg on the PC, 5.12,
	-- each cut starts 10-20 ms before its onset and ends before the next one).
	-- Grass: both grass tries came out silent (-40 dB), so grass borrows the ash/gravel walk, softer
	-- and lower (a dirt crunch). Volume = a trim per surface. Never the same take twice in a row.
	Takes = {
		Stone = {
			File = "lo_steps_stone",
			Volume = 1,
			Steps = {
				{ 0.25, 0.3 },
				{ 0.6, 0.3 },
				{ 0.98, 0.3 },
				{ 1.32, 0.3 },
				{ 1.68, 0.3 },
				{ 2.05, 0.3 },
				{ 2.39, 0.3 },
				{ 2.73, 0.25 },
			},
		},
		Wood = {
			File = "lo_steps_wood",
			Volume = 0.9,
			Steps = { { 1.08, 0.35 }, { 1.67, 0.35 }, { 2.29, 0.35 } },
		},
		Snow = {
			File = "lo_steps_snow",
			Volume = 1.1,
			Steps = { { 0.11, 0.45 }, { 1.17, 0.5 }, { 1.91, 0.5 } },
		},
		Ash = {
			File = "lo_steps_ash",
			Volume = 1,
			Steps = { { 0, 0.24 }, { 1.61, 0.4 }, { 2.21, 0.4 }, { 2.66, 0.3 } },
		},
		Grass = {
			File = "lo_steps_ash",
			Volume = 0.55,
			Pitch = 0.85, -- times the random step pitch: a duller, softer crunch
			Steps = { { 0, 0.24 }, { 1.61, 0.4 }, { 2.21, 0.4 }, { 2.66, 0.3 } },
		},
	} :: { [string]: { File: string, Volume: number, Pitch: number?, Steps: { { number } } } },

	-- Per class (the player's "Class" attribute): an extra layer on every step of that hero, on top of the
	-- surface step (Tank overhaul, Orel 12-09: the Tank's steps must carry his weight). Region = the part of
	-- the file to play (Start, Length); Armor = a plate-rattle take mixed in on some steps.
	ClassLayers = {
		Tank = {
			File = "lo_tank_footstep", -- an armoured sabaton on stone, -17 LUFS (0.03 s to the hit)
			Volume = 0.7, -- times the step volume (OwnVolume / OtherVolume)
			Region = { 0, 0.6 },
			Armor = { File = "lo_tank_armor_shift", Volume = 0.45, Region = { 0.3, 0.8 }, Chance = 0.3 },
		},
	} :: {
		[string]: {
			File: string,
			Volume: number,
			Region: { number },
			Armor: {
				File: string,
				Volume: number,
				Region: { number },
				Chance: number,
			}?,
		},
	},
}

return FootstepConfig

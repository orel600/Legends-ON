--!strict
-- The Tank "look" sample (LOOK_SPEC.md, /mnt/project-files/tank): Orel's colours, black + purple + red.
-- Client only, local screen only (TankLook.luau). Lighting.Technology = Future is set in
-- default.project.json (Technology cannot be changed by a script).

local TankLookConfig = {
	Enabled = true,
	-- the local hero's Class attribute must be one of these
	Classes = { "Tank" },

	-- arena run only (RunView.inRun + Arena_Dark): drawn after ArenaLook, over the room's own light
	Arena = {
		Ambient = Color3.fromHex("2A2433"),
		OutdoorAmbient = Color3.fromHex("3A3048"),
		Brightness = 2,
		Contrast = 0.1,
		Saturation = 0.1,
	},

	-- two SpotLights behind the local hero's HumanoidRootPart, aimed at the torso
	Rims = {
		Back = 3, -- studs behind the root part
		Up = 2,
		Side = 1.5, -- studs to each side
		AimUp = 0.5, -- aim point above the root part's centre
		Range = 12,
		Angle = 70,
		Purple = { Color = Color3.fromHex("8A2BFF"), Brightness = 3, Side = 1 }, -- right
		Red = { Color = Color3.fromHex("FF1A2E"), Brightness = 2, Side = -1 }, -- left
		-- saved graphics level 1..LowQuality (or a touch-only device on Automatic): the red rim is dropped
		LowQuality = 3,
	},

	-- arena bloom: a high threshold, so only the glowing rod heads and FX bloom
	Bloom = { Intensity = 0.6, Size = 24, Threshold = 0.95 },
}

return TankLookConfig

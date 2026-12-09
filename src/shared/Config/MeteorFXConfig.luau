--!strict
-- The Mage's Lv 30 Meteor look (ClassMageMeteor, Nir 12-09: "a blazing meteor falls from the sky and explodes,
-- movie-level"). THE numbers to tune; logic in src/client/VFX/MeteorFX.luau, the landing explosion is the
-- library effect MeteorImpact (src/shared/VFXLibrary/Fire). Client only, cosmetic: damage, timing and the area
-- stay in ClassSkillConfig (the rock lands exactly when the server's hit lands).
--
-- Beats (the server's AreaPulses.Delay, 1.0 s, from the area landing to the hit):
--   0.00 warning circle at the real hit radius + the sky above glows; the rock appears high up, far side
--   0.00 -> 1.00 the burning rock falls at an angle, faster and faster, fire comet trail, embers, smoke, roar
--   1.00 MeteorImpact (flash, fireball, flame ring to the area's edge, rocks, smoke column)
--   1.00 -> +BurnSeconds the crater keeps burning (small flames inside the area, glowing cracks)

local MeteorFXConfig = {
	ActionId = "ClassMageMeteor",
	Palette = "Inferno", -- VFXLibraryConfig.Palettes
	AreaStuds = 8, -- the radius MeteorImpact is drawn for at Scale 1 (ClassSkillConfig AreaPulses.Radius)

	-- where the rock starts, seen from this player's camera: Height studs up, Away studs beyond the target and
	-- Side studs to the camera's right, so the whole fall crosses the screen from the top corner to the target
	Fall = {
		-- low and far (a shallow comet streak): a steep start sat above the top of the screen (take 3, 12-09)
		Height = 26,
		Away = 38,
		Side = 22,
		Ease = 1.25, -- the fall's power curve: >1 accelerates into the ground
		Spin = 4, -- rad/s tumble
		MinSeconds = 0.35, -- a very short delay still shows a fall
	},

	Rock = {
		Size = 4.2, -- the main stone (studs); two smaller chunks stick to it
		Color = Color3.fromRGB(92, 38, 20),
		Material = Enum.Material.CrackedLava, -- dark stone with glowing cracks
		LightRange = 18,
		LightBrightness = 2.5,
		-- a molten glow shell around the stone: the dark rock alone read as a brown ball
		Glow = { Scale = 1.35, Color = Color3.fromRGB(255, 120, 40), Transparency = 0.45 },
	},

	-- comet trail: a Beam from the tail to the rock (painted fire_comet, head at the rock) + a thin streak
	Trail = {
		Length = 22,
		HeadWidth = 5, -- 7 read as a pale cone once the painted comet was in (12-09)
		CometBrightness = 1.1,
		TailWidth = 2.5,
		StreakLength = 34,
		StreakWidth = 1.6,
		StreakScroll = 2.5,
		CoreLength = 18, -- the untextured hot streak behind the rock (always on)
		CoreWidth = 2.6,
	},

	-- colours of the fire on the rock and in the crater (multiplied over the painted fire; the fallback engine
	-- fire is grey, so the tint is what makes it fire)
	FireColor = { Color3.fromRGB(255, 225, 150), Color3.fromRGB(255, 95, 30) },
	-- particles on the rock (per second at full quality; Low graphics x LowScale)
	Flames = 50,
	Embers = 35,
	Smoke = 14,
	LowScale = 0.45,

	-- the warning circle: the area's real size, fades in, its fill grows to the edge as the rock arrives
	Warning = { Transparency = 0.25, FillTransparency = 0.9, FillEnd = 0.7, Pulse = 9 },
	-- the sky glow where the rock appears
	SkyGlow = { Size = 26, Seconds = 0.6 },

	-- the burning crater after the hit
	BurnSeconds = 2.4, -- ClassSkillConfig Burn: 4 ticks x 0.5 s, plus the fade
	CraterFlames = 7, -- flame spots inside the area (Low graphics: 3)
	CraterFlameRate = 4,
	CraterLight = { Brightness = 1.4, Range = 14 },

	-- sounds (3D): the roar rides on the rock; the boom is MeteorImpact's (VFXLibraryConfig.Sounds)
	FallSound = "rbxassetid://102531447119160", -- meteor roar (sfx-designer fireball A, LegendsOn 12-09)
	FallVolume = 0.9,
	SoundRange = 140,
}

return table.freeze(MeteorFXConfig)

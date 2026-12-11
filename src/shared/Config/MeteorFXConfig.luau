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
		Size = 5.5, -- the stone (studs); 4.2 was small on screen once it was a real rock (12-09)
		Color = Color3.fromRGB(92, 38, 20),
		Material = Enum.Material.CrackedLava, -- dark stone with glowing cracks
		LightRange = 18,
		LightBrightness = 2.5,
		-- FALLBACK ONLY (mesh not loaded): a molten glow shell around the ball stone
		Glow = { Scale = 1.35, Color = Color3.fromRGB(255, 120, 40), Transparency = 0.45 },
		-- the lava rock (Nir 12-09: "the rock itself should look better, with lava"): a Blender mesh cracked
		-- into chunks with gaps (art/meteor/meteor_rock.fbx), painted black basalt with glowing lava veins,
		-- and a neon molten core that shows through the gaps. Empty ids = the ball stone above.
		MeshId = "rbxassetid://104479302782754", -- from model 112866403935509 (LegendsOn 12-09)
		TextureId = "rbxassetid://130084600328296",
		MeshColor = Color3.fromRGB(255, 255, 255), -- the painted texture keeps its own colours
		Core = { Scale = 0.5, Color = Color3.fromRGB(255, 120, 30) }, -- 0.78 poked through the flat stone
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
	Flames = 34, -- fewer and smaller than the ball's: the lava rock must stay visible
	FlameSize = { 2.2, 0.7 },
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

	-- SKINS (Nir 12-09: "5 versions, potentially skins"). Looks only: damage, area and timing never change.
	-- The player's skin is the Player attribute "MeteorSkin" (a key below; missing / unknown = Lava). Nothing
	-- sets it in live play yet: choosing or buying a skin is a later decision (Studio tests set it on the server).
	-- A skin overrides the Lava look above:
	--   Palette        library palette for the landing (VFXLibraryConfig.Palettes)
	--   White          true = every painted-fire texture is drawn from its white copy, tinted by the palette
	--   Sound          the landing boom (VFXLibraryConfig.Sounds key; "" there = the Lava boom plays)
	--   RockTexture    painted rock colour map ("" until uploaded: the rock is drawn in RockColor + RockMaterial)
	--   Fire           { hot, cool } colours of the flames, comet and crater
	--   Core, Light, Sky, Ember, Smoke{2}  the molten core, its light, the sky glow, sparks and the smoke trail
	--   Shower         { Count, Scale, Spread, Stagger }: extra smaller rocks around the main one
	Skins = {
		Lava = { Name = "Lava Meteor" },
		Frost = {
			Name = "Ice Meteor",
			Palette = "Glacier",
			White = true,
			Sound = "MeteorImpactFrost",
			RockTexture = "rbxassetid://98526698513488",
			RockColor = Color3.fromRGB(160, 215, 255),
			RockMaterial = Enum.Material.Ice,
			Fire = { Color3.fromRGB(180, 230, 255), Color3.fromRGB(40, 150, 255) }, -- deep blue: paler read as white
			Core = Color3.fromRGB(150, 230, 255),
			Light = Color3.fromRGB(140, 210, 255),
			Sky = Color3.fromRGB(150, 210, 255),
			Ember = Color3.fromRGB(200, 240, 255),
			Smoke = { Color3.fromRGB(200, 225, 245), Color3.fromRGB(150, 190, 225) },
		},
		Void = {
			Name = "Dark Meteor",
			Palette = "Abyss",
			White = true,
			Sound = "MeteorImpactVoid",
			RockTexture = "rbxassetid://71757302131865",
			RockColor = Color3.fromRGB(28, 14, 40),
			RockMaterial = Enum.Material.Basalt,
			Fire = { Color3.fromRGB(235, 190, 255), Color3.fromRGB(150, 50, 255) },
			Core = Color3.fromRGB(170, 60, 255),
			Light = Color3.fromRGB(170, 80, 255),
			Sky = Color3.fromRGB(150, 70, 255),
			Ember = Color3.fromRGB(210, 130, 255),
			Smoke = { Color3.fromRGB(30, 14, 45), Color3.fromRGB(70, 35, 100) },
		},
		Holy = {
			Name = "Holy Gold Meteor",
			Palette = "Radiant",
			White = true,
			Sound = "MeteorImpactHoly",
			RockTexture = "rbxassetid://105222586774365",
			RockColor = Color3.fromRGB(255, 225, 150),
			RockMaterial = Enum.Material.Marble,
			Fire = { Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 190, 60) },
			Core = Color3.fromRGB(255, 235, 160),
			Light = Color3.fromRGB(255, 220, 130),
			Sky = Color3.fromRGB(255, 230, 150),
			Ember = Color3.fromRGB(255, 240, 180),
			Smoke = { Color3.fromRGB(250, 238, 205), Color3.fromRGB(230, 210, 165) },
		},
		Venom = {
			Name = "Poison Meteor",
			Palette = "Venom",
			White = true,
			Sound = "MeteorImpactVenom",
			RockTexture = "rbxassetid://127505193227526",
			RockColor = Color3.fromRGB(45, 70, 30),
			RockMaterial = Enum.Material.Slate,
			Fire = { Color3.fromRGB(220, 255, 170), Color3.fromRGB(90, 220, 40) },
			Core = Color3.fromRGB(130, 255, 60),
			Light = Color3.fromRGB(130, 255, 80),
			Sky = Color3.fromRGB(140, 255, 90),
			Ember = Color3.fromRGB(180, 255, 110),
			Smoke = { Color3.fromRGB(55, 85, 35), Color3.fromRGB(95, 130, 60) },
		},
		Shower = {
			Name = "Meteor Shower",
			-- 2 extra lava rocks (Low graphics: 1), smaller, landing around the main one just before and after it
			Shower = { Count = 2, Scale = 0.55, Spread = 0.6, Stagger = 0.28 },
		},

		-- FIVE VERSIONS OF THE LAVA METEOR for Nir to pick from (12-11: "5 versions of the same meteor, to pick
		-- the most impressive"). Same art; Tune multiplies the Lava numbers above (missing key = 1):
		--   Rock (stone size), Molten (core size), Light, Trail (comet length + width), Sky (sky glow),
		--   Flames / Embers / Smoke (particles on the rock), Crater (flame spots after the hit),
		--   Height / Away / Side (where it starts), Ease (>1 = slower start, harder slam), Spin (tumble),
		--   Impact (landing effect size), Intensity (landing brightness, shake, boom volume)
		-- 1 = Lava itself (the current Meteor).
		LavaTitan = { -- 2: a huge boulder, steep and heavy, the biggest landing
			Name = "Titan",
			Tune = {
				Rock = 1.8,
				Molten = 1.1,
				Light = 1.6,
				Trail = 1.5,
				Sky = 1.8,
				Height = 1.6,
				Away = 0.7,
				Side = 0.8,
				Ease = 1.6,
				Spin = 0.35,
				Smoke = 1.5,
				Impact = 1.35,
				Intensity = 1.3,
				Crater = 1.4,
			},
		},
		LavaComet = { -- 3: a fast comet streaking low across the whole screen with a very long fire tail
			Name = "Comet",
			Tune = {
				Rock = 0.85,
				Trail = 2.0,
				Height = 0.75,
				Away = 1.8,
				Side = 1.5,
				Ease = 0.8,
				Spin = 2.2,
				Flames = 1.4,
				Embers = 2.2,
				Impact = 1.1,
			},
		},
		LavaInferno = { -- 4: the rock burns hard all the way down: thick fire, sparks, black smoke, wide fire crater
			Name = "Inferno",
			Tune = {
				Rock = 1.25,
				Molten = 1.25,
				Light = 2,
				Trail = 1.25,
				Flames = 2.2,
				Embers = 2.5,
				Smoke = 2.2,
				Sky = 1.3,
				Impact = 1.15,
				Intensity = 1.2,
				Crater = 2,
			},
		},
		LavaBarrage = { -- 5: four small burning rocks hit around the area, then the big one lands last
			Name = "Barrage",
			Tune = { Rock = 1.2, Trail = 1.1, Impact = 1.1, Intensity = 1.15 },
			Shower = { Count = 4, Scale = 0.5, Spread = 0.7, Stagger = 0.16, Before = true },
		},
	},
}

return table.freeze(MeteorFXConfig)

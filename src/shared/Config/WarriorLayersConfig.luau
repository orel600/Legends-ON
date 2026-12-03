--!strict
-- The Warrior's attack effects built from the NEW toolkit, layer by layer (Orel 12.03: "every VFX in
-- an attack from the new tools, not only one of them; where tools do the same thing, show me a
-- sample of each"). The five systems: ParticleEmitter, Flipbooks (WarriorFlipbook), Trails / Beams,
-- Meshes + Tween, and Post-processing (Lighting effects). Nothing here uses the pre-12.03 recipes
-- (WarriorFXConfig.Swings / Impacts, CombatVFX, StormrendFX): those stay off while a layer plays.
--
-- WN1 is the pilot (the three combo cuts). Each layer names the system that draws it; where two
-- systems can draw the same layer there is one sample per system, picked here (or in Studio by the
-- ReplicatedStorage attributes "WN1Slash" / "WN1Impact", which "/dbg wfx wn1" sets).
--
-- Geometry is the concept's (claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b, card WN1), in knight heights
-- (the concept knight = 0.46 H = 368 px; in game the hero is WarriorFlipbookConfig.KnightStuds).

local WarriorLayersConfig = {
	-- Orel 12.03 (a project rule): no pre-toolkit Warrior effect anywhere while the new effects are
	-- on. WarriorFX then never draws its old trail, crescent, smear, whirl rings, casts, impact
	-- recipes or bubble; an action without a new layer yet shows nothing but its sounds.
	LegacyOff = true,
	WN1 = {
		Enabled = true,
		-- The cut (crescent): "Flipbook" = the concept's own frames (they carry the impact too, so
		-- Impact is ignored then), "Beam" = curved camera-facing Beams, "Mesh" = blade-shaped parts
		-- grown and faded by TweenService.
		-- Orel picked sample 1/7 (12.03): the concept frames (slash and impact), with the particle
		-- sparks and the screen grade on top. The other samples stay for "/dbg wfx wn1".
		Slash = "Flipbook",
		-- The hit on the enemy: "Flipbook" = the concept's impact frames (WN2_Hit), "Particles" =
		-- ParticleEmitter bursts, "Mesh" = flash ball + shock rings of parts, tweened.
		Impact = "Particles",
		SparksOn = true, -- red / purple sparks thrown off the arc (ParticleEmitter, every sample)
		Post = true, -- the hit grades the screen (Bloom + ColorCorrection), the attacker's own screen

		-- The arc: centre ahead of and above the feet, radius, angles (the concept's canvas: 0 =
		-- forward, + = DOWN), thickness. Cut 3 is the finisher.
		CentreAhead = 0.12,
		CentreUp = 0.54,
		Cuts = {
			{ From = -2.4, To = 0.55, Radius = 0.5, Thick = 0.141, Body = "Body", EdgeColor = "Edge" },
			{ From = 0.7, To = -2.25, Radius = 0.5, Thick = 0.141, Body = "Body", EdgeColor = "Edge" },
			{ From = -3.3, To = 0.9, Radius = 0.65, Thick = 0.24, Body = "Fury", EdgeColor = "Core" },
		},
		SweepSeconds = 0.1, -- the arc draws on (ease out)
		HoldSeconds = 0.1, -- then holds fully
		FadeSeconds = 0.3, -- then fades
		Segments = 14, -- arc pieces (Beam and Mesh)
		ShadowScale = 1.35, -- the black shadow behind the red body
		EdgeScale = 0.25, -- the bright edge on the outer rim
		ImpactDelay = 0.08, -- the hit lands this long after the cut starts (the concept)

		-- Sparks off the arc (concept: 10 squares, 18 on the finisher; red and purple).
		Sparks = {
			Count = { 10, 10, 18 },
			Colors = { "Fury", "Energy" },
			Speed = { 6, 14 },
			Size = 0.25,
			Lifetime = { 0.25, 0.4 },
		},

		-- Impact (concept impact(): flash, black star, red / black sparks; finisher adds rings, smoke,
		-- bolts). Size in knight heights: 0.14 H (0.3 knight), finisher 0.22 H (0.48 knight).
		ImpactSize = { 0.3, 0.3, 0.48 },
		Particles = {
			FlashSeconds = 0.08,
			SparkCount = { 14, 14, 24 },
			SparkSpeed = { 10, 24 },
			SmokeCount = 8, -- finisher only
		},
		Mesh = {
			RingParts = 18,
			RingSeconds = 0.3,
			FlashSeconds = 0.1,
		},

		-- Post-processing on the hit, the attacker's own screen only, eased back to nothing.
		PostGrade = {
			{ Seconds = 0.12, Bloom = 0.6, Brightness = 0.06, Contrast = 0.15, Saturation = 0.1, Tint = "Fury" },
			{ Seconds = 0.12, Bloom = 0.6, Brightness = 0.06, Contrast = 0.15, Saturation = 0.1, Tint = "Fury" },
			{ Seconds = 0.3, Bloom = 1.2, Brightness = 0.12, Contrast = 0.3, Saturation = 0.25, Tint = "Fury" },
		},
	},

	-- "/dbg wfx wn1 samples": every sample, in this order, one combo each (QUINN films them side by
	-- side for Orel). { Slash, Impact }.
	WN1Samples = {
		{ "Flipbook", "Flipbook" },
		{ "Beam", "Particles" },
		{ "Beam", "Mesh" },
		{ "Beam", "Flipbook" },
		{ "Mesh", "Particles" },
		{ "Mesh", "Mesh" },
		{ "Mesh", "Flipbook" },
	},
	-- Over the other concept flipbooks: layers from the other systems that play WITH each base
	-- flipbook (Orel 12.03: flipbook as the base, the other systems blended on top). Where two systems
	-- draw the same layer (the shock rings) there is one sample of each: "A" = Mesh + Tween rings,
	-- "B" = ParticleEmitter rings plus the Beam streak on WN4. Studio: "/dbg wfx layers a|b|samples".
	OverEnabled = true,
	Sample = "B", -- Orel 12.03 picked B (particle rings + WN4 Beam streak)
	-- Sizes in studs (the hero is 6.5 tall). Bursts / Rings: Delay in seconds after the base starts.
	-- Ring.Plane "Camera" = facing the camera at the anchor, "Ground" = flat at the owner's feet.
	Over = {
		WN2_Hit = { -- every other hit: 3D sparks + embers, a red shock ring, the attacker's grade
			Bursts = {
				{
					Count = 14,
					Colors = { "Fury", "Dark" },
					Size = 0.4,
					Speed = { 10, 22 },
					Lifetime = { 0.2, 0.4 },
					Gravity = -30,
				},
				{
					Count = 5,
					Colors = { "Ember" },
					Size = 0.25,
					Speed = { 2, 5 },
					Lifetime = { 0.5, 0.9 },
					Gravity = 6,
					Delay = 0.05,
				},
			},
			Rings = { { Plane = "Camera", Color = "Fury", Radius = 0.6, Reach = 2.6, Thick = 0.25, Seconds = 0.28 } },
			Post = { Seconds = 0.12, Bloom = 0.5, Brightness = 0.05, Contrast = 0.12, Saturation = 0.1, Tint = "Fury" },
		},
		WN3_Release = { -- the spin: ground rings round him, sparks flung out, a stronger grade
			Bursts = {
				{
					Count = 22,
					Colors = { "Fury", "Energy", "Dark" },
					Size = 0.35,
					Speed = { 14, 26 },
					Lifetime = { 0.25, 0.45 },
					Gravity = -20,
					AtFeet = true,
					Spread = 80,
				},
			},
			Rings = {
				{ Plane = "Ground", Color = "Fury", Radius = 1.5, Reach = 7, Thick = 0.35, Seconds = 0.4, Pieces = 28 },
				{
					Plane = "Ground",
					Color = "Dark",
					Radius = 1.5,
					Reach = 8.5,
					Thick = 0.5,
					Seconds = 0.55,
					Pieces = 28,
					Delay = 0.08,
				},
			},
			Post = { Seconds = 0.25, Bloom = 0.8, Brightness = 0.08, Contrast = 0.2, Saturation = 0.2, Tint = "Fury" },
		},
		WN4_Lunge = { -- the pierce: sparks at the end of the dash, a ring there, the Beam streak (B)
			Bursts = {
				{
					Count = 16,
					Colors = { "Fury", "Edge" },
					Size = 0.35,
					Speed = { 12, 24 },
					Lifetime = { 0.2, 0.4 },
					Gravity = -25,
					Delay = 0.12,
				},
			},
			Rings = {
				{ Plane = "Camera", Color = "Fury", Radius = 0.6, Reach = 3, Thick = 0.3, Seconds = 0.3, Delay = 0.12 },
			},
			Streak = { Color = "Fury", Core = "Edge", Width = 1.2, Seconds = 0.35, Up = 3.2 },
			Post = {
				Seconds = 0.15,
				Bloom = 0.6,
				Brightness = 0.06,
				Contrast = 0.15,
				Saturation = 0.15,
				Tint = "Fury",
				Delay = 0.12,
			},
		},
		WN5_Hit = { -- a blocked hit: hex chips off the rim and a small ring there (no grade)
			Bursts = {
				{
					Count = 8,
					Colors = { "Fury", "Dark" },
					Size = 0.3,
					Speed = { 6, 12 },
					Lifetime = { 0.2, 0.35 },
					Gravity = -20,
				},
			},
			Rings = { { Plane = "Camera", Color = "Fury", Radius = 0.4, Reach = 1.8, Thick = 0.2, Seconds = 0.22 } },
		},
		WN6_Burst = { -- the parry (its own dim pulse is the grade): sparks and a white + red ring
			Bursts = {
				{
					Count = 18,
					Colors = { "Fury", "Core" },
					Size = 0.35,
					Speed = { 12, 26 },
					Lifetime = { 0.2, 0.4 },
					Gravity = -15,
				},
			},
			Rings = {
				{ Plane = "Camera", Color = "Core", Radius = 0.5, Reach = 3.4, Thick = 0.2, Seconds = 0.25 },
				{
					Plane = "Camera",
					Color = "Fury",
					Radius = 0.5,
					Reach = 4.2,
					Thick = 0.35,
					Seconds = 0.35,
					Delay = 0.05,
				},
			},
		},
		Cry_Base = { -- Battle Cry: a roar wave on the ground and in the air, embers rising
			Bursts = {
				{
					Count = 10,
					Colors = { "Ember", "Fury" },
					Size = 0.3,
					Speed = { 3, 7 },
					Lifetime = { 0.6, 1.1 },
					Gravity = 8,
					AtFeet = true,
					Spread = 40,
				},
			},
			Rings = {
				{
					Plane = "Ground",
					Color = "Fury",
					Radius = 1.5,
					Reach = 10,
					Thick = 0.35,
					Seconds = 0.5,
					Pieces = 32,
				},
				{ Plane = "Camera", Color = "Dark", Radius = 1, Reach = 6, Thick = 0.4, Seconds = 0.45, Delay = 0.06 },
			},
			Post = { Seconds = 0.35, Bloom = 0.7, Brightness = 0.05, Contrast = 0.25, Saturation = 0.3, Tint = "Fury" },
		},
		Skyfall_Base = { -- Skyfall's landing: dust, debris, a ground shock, the heaviest grade
			Bursts = {
				{
					Count = 10,
					Colors = { "Dark" },
					Size = 1.2,
					EndSize = 3,
					Speed = { 4, 9 },
					Lifetime = { 0.5, 0.9 },
					Gravity = 2,
					AtFeet = true,
					Spread = 70,
					Smoke = true,
					Transparency = 0.3,
				},
				{
					Count = 16,
					Colors = { "Fury", "Dark" },
					Size = 0.4,
					Speed = { 12, 24 },
					Lifetime = { 0.3, 0.5 },
					Gravity = -40,
					AtFeet = true,
					Spread = 60,
				},
			},
			Rings = {
				{ Plane = "Ground", Color = "Fury", Radius = 1.5, Reach = 9, Thick = 0.4, Seconds = 0.4, Pieces = 30 },
				{
					Plane = "Ground",
					Color = "Dark",
					Radius = 1.5,
					Reach = 11,
					Thick = 0.6,
					Seconds = 0.6,
					Pieces = 30,
					Delay = 0.08,
				},
			},
			Post = { Seconds = 0.35, Bloom = 1, Brightness = 0.1, Contrast = 0.3, Saturation = 0.25, Tint = "Fury" },
		},
	} :: { [string]: any },
	-- "/dbg wfx layers samples": each action in sample A, then in sample B.
	LayerActions = { "combo", "special", "charge", "whirl", "cry", "skyfall", "blocked", "parry" },
}

return WarriorLayersConfig

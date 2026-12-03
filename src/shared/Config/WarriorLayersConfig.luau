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
		Slash = "Flipbook", -- (the approved 1:1 look stays until Orel picks a sample)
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
}

return WarriorLayersConfig

--!strict
-- The mage's spell looks (client MageSpellFX; purely visual, nothing is sent). Outside Orel's arena
-- only (ArenaToo = false): the arena keeps its VFX Studio effects.
--   * Staff Shock / Arcane Bolt (the basic attack): a bolt of arcane light leaves the staff crystal
--     and flies to every monster the hit landed on; nothing hit = it flies out and fizzles.
--   * Cold Burst (the special): a frost orb arcs from the crystal to the spot, then bursts: a
--     shockwave ring, ice spikes bursting out of the ground, frost on the ground (the slow area),
--     snow sparks and a blue flash.

local MageSpellFXConfig = {
	ArenaToo = false,

	Bolt = {
		Actions = "^MageCombo", -- the basic attack's action ids
		Color = Color3.fromRGB(185, 120, 255), -- arcane violet (the Crystal Staff's glow)
		CoreColor = Color3.fromRGB(255, 240, 255), -- white-hot centre
		Size = 0.9, -- studs, the glowing ball
		Speed = 120, -- studs / second (a 10 stud cone hit lands in under 0.1 s)
		MinSeconds = 0.13, -- even point blank the bolt is seen leaving the staff (Asta: invisible when wolves touch the hero)
		Arc = 0.8, -- studs of sideways curve at the middle (alternates per bolt: reads as magic)
		-- Closer than CloseRange the flight loops up and out (Asta 2.12: with wolves touching the hero
		-- the bolt was only a violet puff). At 0 studs: +CloseLift up, +CloseSide sideways, +CloseExtraSeconds.
		CloseRange = 7,
		CloseLift = 3,
		CloseSide = 1.5,
		CloseExtraSeconds = 0.09,
		TrailSeconds = 0.18,
		LightRange = 10,
		LightBrightness = 3,
		MuzzleSize = 1.6, -- the flash at the crystal on release
		ImpactSize = 5, -- the burst sphere's final size
		ImpactSeconds = 0.25,
		ImpactSparks = 18,
		FizzleDistance = 10, -- no hit: flies this far along the facing and pops small
		WaitForHitSeconds = 0.12, -- after the windup, how long to wait for the server's hits
	},

	ColdBurst = {
		Color = Color3.fromRGB(70, 160, 255), -- saturated: pale ice read white / cream in daylight (Asta)
		IceColor = Color3.fromRGB(110, 195, 255),
		OrbSize = 1.1,
		OrbSeconds = 0.2, -- crystal -> spot
		OrbArcHeight = 3,
		RingSeconds = 0.3, -- shockwave: 0 -> full radius
		RingThickness = 0.35,
		Spikes = 14, -- around the edge
		InnerSpikes = 5,
		SpikeHeight = { 2.2, 3.6 },
		SpikeWidth = 1.1,
		SpikeRiseSeconds = 0.1,
		SpikeHoldSeconds = 0.9,
		SpikeSinkSeconds = 0.35,
		FrostSeconds = 2.2, -- the frosted ground (shows the slowed area) stays this long, then fades
		FrostTransparency = 0.35,
		FrostPatches = 26, -- scattered ice patches over the slowed area
		FrostPatchSize = { 1.2, 3 },
		Sparks = 40,
		FlashBrightness = 6,
		FlashSeconds = 0.45,
	},
}

return MageSpellFXConfig

--!strict
-- Ground warnings for creature gap-closers (Nir 24.11, stage 2): a glowing circle where a LEAP will
-- land and a glowing lane along a CHARGE's path, shown for the attack's windup. Client only, look
-- only: the server still decides every hit. Off for stage 1 slots by default (Orel's team tuned their
-- reads); turn on per slot here, or AllCreatures = true for everyone.

local CreatureTelegraphConfig = {
	Enabled = true,
	AllCreatures = false,
	Slots = { -- creature slots that show the warnings
		W13 = true,
		W15 = true,
		W17 = true,
		W18 = true,
		W19 = true,
		W27 = true, -- stage 3
	} :: { [string]: boolean },
	-- The open-world boss (WildBoss attribute, the Gnarlhorn) always shows its leap / charge and also
	-- a ring for its slam: Kat's boss research (Nir 30.11), at least two cues per big hit.
	WildBoss = true,
	SlamColor = Color3.fromRGB(255, 110, 60),
	LeapColor = Color3.fromRGB(255, 70, 50),
	ChargeColor = Color3.fromRGB(255, 160, 40),
	Transparency = 0.55, -- at the start; fades in to FinalTransparency as the hit nears
	FinalTransparency = 0.25,
	Thickness = 0.2,
	HeightAboveGround = 0.15,
}

return table.freeze(CreatureTelegraphConfig)

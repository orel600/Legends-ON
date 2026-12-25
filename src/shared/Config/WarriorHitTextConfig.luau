--!strict
-- The Warrior's hit text (Warrior AAA Phase 5, ui-designer; Orel's pick 10C: brighter, bold hit text).
-- V6 (Gate 7, ui-designer, 2026-12-10): re-cut for the V6 hero: blackened steel tag with a silver trim line, and on
-- a finisher / ability hit the cyan rune diamond from the V6 greatsword's blade stamped at the tag's left end.
-- Only a Warrior's own hits use it (WarriorFX.owns): every other class keeps CombatFeedback's number.
--
-- Theme card
--   Object: a smith's stamp struck into a blackened-steel tag with a silver trim line; the cyan crystal lights its
--     edge. A heavy hit carries the rune diamond, the same cut stone set five times along the V6 greatsword.
--   Symbol: the crystal-runed blade (blackened steel, silver, cyan crystal: the V6 hero's own palette).
--   Type: Sarpanch Black (angular, cut like a blade bevel; 1 vs 7 and 0 vs O checked at 22 px), the word tag in
--     Oswald Bold (stamped signage caps).
--   Colours, each with one meaning:
--     storm cyan  = the Warrior's damage (nothing else)
--     ice white   = the core of a finisher / ability number (the storm at full strength)
--     blackened steel + silver trim = the tag and every outline (neutral, carries no meaning)
--     rune diamond = this hit was a finisher or an ability (the blade's own stone)
--     gold and red keep the game's meanings: crit / killing blow = gold (CritConfig, KillJuice), damage you take = red
--   Motion (art-direction "Damage numbers"): 0 -> 1.4 in 2 frames, hold 3 frames, 1.0 by 120 ms; rise 1.6 studs over
--     0.7 s; fade the last 0.2 s. Finisher / ability: +40 % size, a tilt that snaps level, a stamped word above.
--   Signature moment: the finisher's tag slams in tilted 9 degrees, the cyan edge and the rune diamond flash ice
--     white for 2 frames.
--   Plain: normal combo hits (no tag word, no tilt).
-- No gameplay number lives here: sizes, colours and timings only.

local WarriorHitTextConfig = {
	Font = Font.fromName("Sarpanch", Enum.FontWeight.Heavy),
	TagFont = Font.fromName("Oswald", Enum.FontWeight.Bold),

	Cyan = Color3.fromRGB(80, 205, 255), -- the Warrior's damage
	Ice = Color3.fromRGB(225, 248, 255), -- finisher / ability core
	Steel = Color3.fromRGB(11, 14, 19), -- blackened steel: tag + outlines
	SteelEdge = Color3.fromRGB(46, 54, 64), -- the tag's upper bevel
	Silver = Color3.fromRGB(176, 188, 200), -- the trim line inside the cyan edge
	RuneSize = 0.42, -- the rune diamond, as a share of the tag's height
	Gold = Color3.fromRGB(255, 200, 60), -- crit / killing blow (the game's meaning)

	BaseSize = Vector2.new(84, 40), -- px at scale 1 (a combo hit)
	BigHit = 60, -- damage at which a normal hit reaches MaxScale (same as UiConfig.DamageNumbers)
	MaxScale = 1.5,
	HeavyScale = 1.4, -- finisher / ability multiplier
	Overshoot = 1.4,
	PopFrames = 2,
	HoldFrames = 3,
	SettleSeconds = 0.12,
	RiseStuds = 1.6,
	LifeSeconds = 0.7,
	FadeSeconds = 0.2,
	TiltDegrees = 9,
	MaxDistance = 120,
	PoolSize = 12,
	WordRepeatSeconds = 0.8, -- a multi-hit move stamps its word once per this window

	-- the stamped word over a finisher / ability hit (actionId pattern -> word). Combo hits have none.
	Words = {
		{ Pattern = "^ClassWarriorSkyfall$", Word = "SKYFALL" },
		{ Pattern = "^ClassWarriorWhirl$", Word = "WHIRLWIND" },
		{ Pattern = "^ClassWarriorCry$", Word = "BATTLE CRY" },
		{ Pattern = "^WarriorSpecial$", Word = "PIERCE" },
		{ Pattern = "^WarriorCharge$", Word = "SPIN" },
	},
	FinisherWord = "BREAK",
}

return WarriorHitTextConfig

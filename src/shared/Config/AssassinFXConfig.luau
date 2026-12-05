--!strict
-- The Assassin's attack effects: Orel's and Nir's picks 4.12.2026, AS1-AS7 in style C ("shining blade"),
-- set crimson, in the picked "Neon Toon" look (picks page section 13), played 1:1 from the sample: the
-- sample's own drawing code (art/vfx/class-preview-3d, assassin.js + engine.js setLook(2)) recorded
-- effect-only, frame by frame, into flipbook sheets (tools/assassin-fx). Sound = each sample's final
-- clip (/mnt/project-files/sfx-picked/final/AS<n>.mp4, chosen versions in AUDIO_SOURCES.md) on the same
-- clock. The sheets and the per-frame grading / camera numbers are generated into AssassinFXSheets.
-- Numbers only; the logic is src/client/VFX/AssassinFX.luau. Client only, cosmetic.

export type Wrap = { Main: Color3, Hot: Color3, Core: Color3 }

local DaggerC = require(script.Parent.DaggerCConfig)

local AssassinFXConfig = {
	Enabled = false, -- off until the 1:1 gate passes, MAX 12-05

	-- Colourway -> live colours (blade trails, tip glints). The sheets are recorded in crimson, the
	-- picked set; another colourway keeps the crimson sheets until it is recorded too.
	ColorwayAttribute = "ArmorColorway",
	DefaultColorway = "crimson",
	Wraps = {
		crimson = { Main = Color3.fromHex("FF1A2E"), Hot = Color3.fromHex("FF5060"), Core = Color3.fromHex("FFFFFF") },
	} :: { [string]: Wrap },
	Black = Color3.fromHex("030104"),

	-- 1 sample unit = UnitStuds studs (the sample assassin is 5.2 units tall, the rigged one ~6 studs).
	UnitStuds = 1.15,
	MaxDistance = 150,
	-- Which recording: "back" (behind the hero) when the camera looks along the hero's forward within
	-- this dot, else "side" (the sample's own camera), mirrored when the hero faces screen-left.
	BackViewDot = 0.6,
	-- A move pinned "on the target" with no target in the payload looks for an enemy this far ahead.
	TargetStuds = 14,
	TargetCone = 0.3, -- min dot of (to target) with the forward

	-- Action -> sample move. Each move's clock is synced so the sample's hit lands on the action's
	-- Active state (Windup from the kit / skill). Times below are sample seconds (assassin.js HITS).
	Moves = {
		AssassinStab1 = "AS1",
		AssassinStab2 = "AS1",
		AssassinStab3 = "AS1",
		AssassinStab4 = "AS1",
		AssassinBackstab = "AS2",
		AssassinSmoke = "AS3",
		AssassinDash = "AS4",
		ClassAssassinStep = "AS5",
		ClassAssassinVenom = "AS6",
		ClassAssassinReaper = "AS7",
	} :: { [string]: string },
	-- The clip's clock follows the body clips (ARI's natural pass, Orel 4.12: every clip 20% longer):
	-- the build-up before a hit is stretched or squeezed so the hit lands on the action's Active state
	-- (never faster than MaxCatchUp: beyond that the clip starts part-way), and after the hit it plays
	-- at Pace, the clips' own pace, so the hero effects stay on screen as long as the motion.
	Pace = 1 / 1.2,
	BrokenChargeFade = 0.12, -- AS2: a charge broken by a stun / stagger fades its clip this fast
	MaxCatchUp = 4,
	Sync = {
		-- four stabs: stab N lands on Steps[N]; with no next stab before the next cut, the cuts stop
		AS1 = { Steps = { 0.3, 0.55, 0.8, 1.05 }, FadeSeconds = 0.12 },
		-- charged: the sample's 0 -> 1.05 is fitted into charge (AssassinKitConfig.Backstab.ChargeSeconds)
		-- + release grace (CombatConfig.ChargeReleaseGraceSeconds) + windup
		AS2 = { Hit = 1.05 },
		AS3 = { Hit = 0.32 },
		AS4 = { Hit = 0.62 },
		-- Shadow Step: through the target at 0.42, then the afterimage waits (HoldAt) for the ambush hit
		-- (the next direct hit within HoldSeconds), which plays from AmbushFrom (its strike lands at 1.3)
		AS5 = { Hit = 0.42, HoldAt = 1.12, HoldSeconds = 3, AmbushFrom = 1.27 },
		AS6 = { Hit = 0.62 },
		AS7 = { Hit = 0.75 },
	},
	BigHits = { AS1 = false, AS2 = true, AS3 = true, AS4 = false, AS5 = true, AS6 = true, AS7 = true },

	-- live layers on the in-game daggers (they follow the real blades, so they are not recorded):
	-- the sample's blade trails (white core -> crimson, black twin inside) and its wind-up glints
	Trails = { Width = 0.7, CoreWidth = 0.28, Lifetime = 0.12, Before = 0.14, After = 0.12 },
	Glints = { Count = 6, Size = 0.35, Lifetime = 0.25, Speed = 3 },
	BladeModels = if DaggerC.Enabled then { DaggerC.RightName, DaggerC.LeftName } else { "BladeL", "BladeR" },

	-- Sound: the sample's chosen cues (AUDIO_SOURCES.md "Chosen versions"), split so they follow the game's
	-- clip timing (Orel 4.12: slower, longer motions): the windup cue starts Windup.Lead seconds before the
	-- move's first hit (Sync), the hit cue starts Hit.Lead before the move's main hit (negative = after it;
	-- AS1: EVERY stab at the same gain (Orel's Warrior notes 4.12: each hit of a chain equally loud),
	-- AS2: the stab, AS5: the ambush), as in the final mix. Leads and gains measured from the final mixes
	-- (/mnt/project-files/sfx-picked/final/AS<n>.mp4) by cross-correlation.
	Sound = { Volume = 0.9, Range = 80 },
	Cues = {
		AS1 = { Windup = { Lead = 0.295, Gain = 0.59 }, Hit = { Lead = -0.001, Gain = 0.71 } },
		-- AS2 +8 dB (x2.5, QUINN 12-04: 4-12 dB under the rest of the set in game)
		AS2 = { Windup = { Lead = 1.045, Gain = 1.1 }, Hit = { Lead = -0.001, Gain = 2.45 } },
		AS3 = { Windup = { Lead = 0.315, Gain = 0.77 }, Hit = { Lead = 0.045, Gain = 1.08 } },
		AS4 = { Windup = { Lead = 0.615, Gain = 0.92 }, Hit = { Lead = -0.165, Gain = 0.98 } },
		AS5 = { Windup = { Lead = 0.015, Gain = 0.55 }, Hit = { Lead = 0.015, Gain = 0.64 } },
		AS6 = { Windup = { Lead = 0.615, Gain = 0.32 }, Hit = { Lead = 0.202, Gain = 0.97 } },
		AS7 = { Windup = { Lead = 0.745, Gain = 0.63 }, Hit = { Lead = 0.745, Gain = 0.92 } },
	} :: { [string]: { Windup: { Lead: number, Gain: number }, Hit: { Lead: number, Gain: number } } },

	-- the look's inverted impact frames (AssassinFXSheets Grade.Inv: AS1 f32-33, AS2 f32-33, AS3 f10-11,
	-- AS5 f39-41, AS6 f19-20, AS7 f23-24), with the Tank's TN4 filter (TankFlipbookConfig.Invert)
	Invert = { Name = "AssassinInvertFrame", Brightness = 0.35, Contrast = 1, Saturation = -1 },

	-- hit-stop as in the sample (its time warp freezes 0.1 s on a big hit, 0.05 s on a small one)
	HitStop = { Enabled = true, Big = 0.1, Small = 0.05, Speed = 0.05 },
	-- the sample's own grading, punch zoom, kick and shake per frame (AssassinFXSheets.Grade), for the
	-- local player when they are the attacker or the target, or within Range of the effect
	Post = { Range = 45, KickStuds = 1.2, ShakeScale = 1, LightScale = 0.3, LightRange = 16 },

	-- Venom's poison on a monster (it ticks while PoisonStacks > 0) and its spread on a kill, rebuilt in the
	-- set's colours (no old green bubbles): embers that rise and cool from hot crimson into the black core
	-- (Rate per stack), and a black-cored crimson streak to each monster it spreads to.
	Poison = {
		RatePerStack = 5,
		Size = 0.32,
		Lifetime = 0.9,
		Rise = 2.5,
		SpreadSeconds = 0.25,
		SpreadWidth = 0.35,
		SpreadCore = 0.14,
		SpreadBurst = 14,
	},

	-- graphics tiers (SavedQualityLevel; Automatic: phones count as AutomaticPhone). Low: 15 fps from
	-- the even frames (the first half of each view's sheets), no light.
	AutomaticQuality = 6,
	AutomaticQualityPhone = 3,
	Quality = {
		{ Max = 3, HalfRate = true, Lights = false, Glints = false },
		{ Max = 10, HalfRate = false, Lights = true, Glints = true },
	},
}

return AssassinFXConfig

--!strict
-- The approved Warrior concept effects (WN1-WN6, claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b) played
-- 1:1 in game: the concept's own drawing code rendered frame by frame (transparent background, no
-- knight / enemy / backdrop) into sprite sheets, shown on a camera-facing billboard at the concept's
-- timing and scale (Orel 3.12: "transplant exactly what we built", one effect first: WN1).
-- The renderer is tools/wn-render (see its README). Player: src/client/VFX/WarriorFlipbook.luau.
--
-- Pixels below are in the cropped concept frame (the render is 1280x800, cropped to SizePx); the
-- concept knight is KnightPx tall, so 1 px = KnightStuds / KnightPx studs in game.
-- Images "" = not uploaded yet: that effect falls back to the hand-built WarriorFX look. Mirrors =
-- the same sheets flipped (for a strike to the screen's left); {} = the effect is symmetric.
-- KnightPx per effect: the concept's knight differs in size between cards (H * 0.42 - 0.46).

local WarriorFlipbookConfig = {
	Enabled = true,
	KnightPx = 368, -- the concept knight's height in the 1280x800 render (WN1: H * 0.46)
	KnightStuds = 6.5, -- the hero's height in game (the rigged Warrior at 1.25x)
	MaxDistance = 150,
	MaxHoldSeconds = 0.6, -- a FromWindup sheet waits at most this long past its HitAt for the clip's hit
	-- Where the hit lands in front of the hero, in concept pixels (the enemy's chest: 358 px ahead of
	-- the knight's feet, 202 px up). The billboard's AnchorPx goes there.
	ImpactAheadPx = 358,
	ImpactUpPx = 202,
	-- A tagged combatant in front within TargetStuds takes the impact instead: its PrimaryPart (or pivot) + TargetChestUp.
	TargetStuds = 14,
	TargetChestUp = 1,

	Effects = {
		-- WN1 combo: each cut from its start (frame 0 = the arc starts, the hit lands at +0.08 s).
		-- Events fire from the frame clock: sounds as the concept plays them, the finisher's shake,
		-- the enemy's white flash and one red light.
		WN1_Cut1 = {
			Anchor = "Impact",
			Images = { "rbxassetid://97108908771426" },
			Mirrors = { "rbxassetid://72270114532314" },
			Cols = 3,
			PerSheet = 15,
			CellW = 341,
			CellH = 203,
			Frames = 13,
			Fps = 30,
			SizePx = { 1184, 706 },
			AnchorPx = { 723, 375.6 }, -- the impact point (the concept enemy's chest)
			Events = {
				{ At = 0.07, Sound = "HitBody" },
			},
		},
		WN1_Cut2 = {
			Anchor = "Impact",
			Images = { "rbxassetid://108649778510145" },
			Mirrors = { "rbxassetid://88134568246376" },
			Cols = 3,
			PerSheet = 15,
			CellW = 341,
			CellH = 203,
			Frames = 13,
			Fps = 30,
			SizePx = { 1184, 706 },
			AnchorPx = { 723, 375.6 },
			Events = {
				{ At = 0.07, Sound = "HitBody" },
			},
		},
		WN1_Finisher = {
			Anchor = "Impact",
			Images = { "rbxassetid://72385409692956" },
			Mirrors = { "rbxassetid://111083441411642" },
			Cols = 3,
			PerSheet = 15,
			CellW = 341,
			CellH = 203,
			Frames = 13,
			Fps = 30,
			SizePx = { 1184, 706 },
			AnchorPx = { 723, 375.6 },
			Events = {
				{ At = 0.07, Sound = "FinisherBody" },
				{ At = 0.08, Shake = { Seconds = 0.3, Strength = 1.6, Studs = 45 } },
				{ At = 0.08, Light = { Brightness = 3, Range = 14, Color = "Fury", Seconds = 0.3 } },
				{ At = 0.1, Sound = "Lightning" },
			},
		},
		WN2_Hit = { -- the hit (the concept's impact, from the hit; the action keeps its own swing)
			Images = { "rbxassetid://83484820273054", "rbxassetid://102893539267378" },
			Mirrors = {},
			Cols = 3,
			CellW = 341,
			CellH = 201,
			PerSheet = 15,
			Frames = 21,
			Fps = 30,
			SizePx = { 1142, 674 },
			AnchorPx = { 630, 343.6 },
			KnightPx = 368,
			Events = {
				{ At = 0, Sound = "HitBody" },
				{ At = 0, Light = { Brightness = 2, Range = 12, Color = "Fury", Seconds = 0.15 } },
				{ At = 0, Shake = { Seconds = 0.18, Strength = 0.6, Studs = 45 } },
				{ At = 0.01, Sound = "Lightning" },
			},
		},
		WN3_Charge = { -- while "Charging" (Spin pick), at the feet
			Images = { "rbxassetid://136442997641394" },
			Mirrors = {},
			Cols = 5,
			CellW = 204,
			CellH = 131,
			PerSheet = 35,
			Frames = 29,
			Fps = 30,
			SizePx = { 734, 473 },
			AnchorPx = { 354, 313 },
			KnightPx = 336,
			LoopFrom = 19, -- held longer than the concept's 1 s: the last third loops
			Events = {
				{ At = 0, Sound = "WhirlCharge" },
				{ At = 0.55, Sound = "Lightning" },
			},
		},
		WN3_Release = { -- the release: ring, 360 cut, cracks, debris
			Anchor = "Feet",
			OwnSwingSound = true,
			Images = {
				"rbxassetid://78953102380707",
				"rbxassetid://76784062862322",
				"rbxassetid://78013527273809",
				"rbxassetid://123951483596967",
			},
			Mirrors = {},
			Cols = 3,
			CellW = 341,
			CellH = 152,
			PerSheet = 18,
			Frames = 68,
			Fps = 30,
			SizePx = { 1280, 573 },
			AnchorPx = { 640, 413 },
			KnightPx = 336,
			Events = {
				{ At = 0.03, Sound = "Spin" },
				{ At = 0.05, Shake = { Seconds = 0.3, Strength = 1.6, Studs = 45 } },
				{ At = 0.05, Light = { Brightness = 3, Range = 16, Color = "Fury", Seconds = 0.3 } },
			},
		},
		WN4_Lunge = { -- the dash's END at the hero's feet, riding with him: streak and afterimages behind
			Anchor = "Feet",
			Follow = true, -- (QUINN 12.03: anchored at the dash start it played ~9 studs ahead, off screen)
			FlipMirror = true, -- (QUINN 12.03: the mirror uploads showed unmirrored: flip the cells)
			HideTrails = true, -- (QUINN 12.03: the blade trails stretched a cyan line over the dash)
			OwnSwingSound = true,
			Images = { "rbxassetid://101388934746205", "rbxassetid://110027813589967" },
			Mirrors = { "rbxassetid://79304468293672", "rbxassetid://94491780429548" },
			Cols = 3,
			CellW = 341,
			CellH = 184,
			PerSheet = 15,
			Frames = 26,
			Fps = 30,
			SizePx = { 1155, 624 },
			AnchorPx = { 591.8, 509 }, -- the concept's dash end x1 = 716.8 (the crop starts at x 125)
			KnightPx = 352,
			Events = {
				{ At = 0, Sound = "Lunge" },
				{ At = 0.12, Shake = { Seconds = 0.25, Strength = 1, Studs = 45 } },
				{ At = 0.12, Light = { Brightness = 3, Range = 14, Color = "Fury", Seconds = 0.25 } },
				{ At = 0.13, Sound = "HitBody" },
			},
		},
		WN5_Base = { -- the bubble (no hits)
			Images = { "rbxassetid://132264368395544" },
			Mirrors = {},
			Cols = 4,
			CellW = 255,
			CellH = 255,
			PerSheet = 16,
			Frames = 14,
			Fps = 30,
			SizePx = { 569, 569 },
			AnchorPx = { 284.8, 284.7 },
			KnightPx = 336,
			Raise = { 0, 8 }, -- frames: grow, then frame 8 holds while guarding
			Drop = { 9, 13 },
			Events = {
				{ At = 0, Sound = "GuardRaise" },
			},
		},
		WN5_Hit = { -- what one blocked hit adds, on the attacker's side
			Images = { "rbxassetid://114054423293478" },
			Mirrors = { "rbxassetid://110124784908074" },
			Cols = 5,
			CellW = 204,
			CellH = 191,
			PerSheet = 25,
			Frames = 18,
			Fps = 30,
			SizePx = { 566, 532 },
			AnchorPx = { 105.8, 267.7 },
			KnightPx = 336,
			HitPx = { 350, 237 }, -- the struck point on the rim (the concept's hit flash)
			Boost = 2,
			Events = {
				{ At = 0, Sound = "BlockRing" },
			},
		},
		WN6_Burst = { -- the parry: dim, X, star ring, sparks
			Images = { "rbxassetid://77473759981015", "rbxassetid://130450582405582" },
			Mirrors = { "rbxassetid://122941174235745", "rbxassetid://103707666228600" },
			Cols = 3,
			CellW = 341,
			CellH = 241,
			PerSheet = 12,
			Frames = 16,
			Fps = 30,
			SizePx = { 1131, 800 },
			AnchorPx = { 565.2, 336 },
			KnightPx = 352,
			Boost = 2,
			Events = {
				{ At = 0, Sound = "Parry" },
				{ At = 0, Shake = { Seconds = 0.25, Strength = 1.4, Studs = 45 } },
				{
					At = 0,
					Pulse = { Seconds = 0.3, Brightness = -0.6, Contrast = 0, Saturation = 0, TintColor = "Dark" },
				},
				{ At = 0.2, Stars = true },
				{ At = 0.3, Sound = "Stun" },
			},
		},
		-- WB-B "Thunder Blade" in the picked Neon Toon look (picks-final: Warrior basic WB B; look
		-- "anime" = neon toon for all classes), rendered from the sample's own code
		-- (art/vfx/class-preview-3d warrior.js MOVES.WB style B, engine look 2, branch
		-- claude/project-thread-ot3xmq) by tools/class-fx-render (effect layers only, its base camera).
		-- Each sheet starts with the clip's windup and is re-synced on the clip's hit (Orel 12-04: VFX and
		-- SFX follow the clip timing, not the sample's absolute times). Sheets: assets/fx/WB/.
		-- Invert = the look's inverted impact frames (the finisher only: small hits have none in the look).
		WB_Cut1 = {
			Anchor = "Impact",
			HitAt = 0.15, -- the sheet second of the recorded hit (synced to the clip's hit)
			FromWindup = true, -- starts with the clip's windup (CharacterAnimator phase 1)
			-- the picked windup take: its start sits LeadSeconds before the hit, as in the sample mix
			-- (QUINN 12-04: 0.294 s), timed from the clip's hit. When the action's windup is shorter than
			-- that, the local player's take starts on input instead (WarriorFX.predict); it always plays
			-- from its first sample.
			Windup = { Sound = "WBWindup", LeadSeconds = 0.294 },
			Images = { "rbxassetid://101812289152010", "rbxassetid://110913334883601" },
			Mirrors = { "rbxassetid://109019218090291", "rbxassetid://99821729648994" },
			Cols = 2,
			CellW = 276,
			CellH = 304,
			PerSheet = 6,
			Frames = 12,
			Fps = 30,
			SizePx = { 461, 507 },
			AnchorPx = { 224.8, 287.3 },
			KnightPx = 328.6,
			-- QUINN 12-04: the per-cut arcs read small at the follow camera (~20 studs): 1x at 8 studs to 1.8x at 20
			DistanceScale = { Near = 8, Far = 20, Max = 1.8 },
			Events = {
				{ At = 0.15, Sound = "HitBody" },
				{ At = 0.15, Sound = "Lightning" }, -- the forked bolt from the sky
				-- 12-04 impact pass (Orel: "less impressive in the game"): a small kick and a darker bolt
				{ At = 0.15, Shake = { Seconds = 0.15, Strength = 0.6, Studs = 30 } },
				{ At = 0.15, Punch = { Fov = -3, Seconds = 0.15 } },
				{
					At = 0.15,
					Pulse = {
						Name = "WBBolt",
						Seconds = 0.3,
						Brightness = -0.08,
						Contrast = 0.2,
						Saturation = -0.1,
						TintColor = "Core",
						Bloom = 0.6,
					},
				},
			},
		},
		WB_Cut2 = {
			Anchor = "Impact",
			HitAt = 0.15, -- the sheet second of the recorded hit (synced to the clip's hit)
			FromWindup = true, -- starts with the clip's windup (CharacterAnimator phase 1)
			Images = { "rbxassetid://73936468381009", "rbxassetid://136060057511141" },
			Mirrors = { "rbxassetid://111713422921630", "rbxassetid://95357747410856" },
			Cols = 2,
			CellW = 255,
			CellH = 310,
			PerSheet = 6,
			Frames = 11,
			Fps = 30,
			SizePx = { 425, 517 },
			AnchorPx = { 234.8, 287.3 },
			KnightPx = 328.6,
			-- QUINN 12-04: the per-cut arcs read small at the follow camera (~20 studs): 1x at 8 studs to 1.8x at 20
			DistanceScale = { Near = 8, Far = 20, Max = 1.8 },
			Events = {
				{ At = 0.15, Sound = "HitBody" },
				{ At = 0.15, Sound = "Lightning" },
				-- 12-04 impact pass (Orel: "less impressive in the game"): a small kick and a darker bolt
				{ At = 0.15, Shake = { Seconds = 0.15, Strength = 0.6, Studs = 30 } },
				{ At = 0.15, Punch = { Fov = -3, Seconds = 0.15 } },
				{
					At = 0.15,
					Pulse = {
						Name = "WBBolt",
						Seconds = 0.3,
						Brightness = -0.08,
						Contrast = 0.2,
						Saturation = -0.1,
						TintColor = "Core",
						Bloom = 0.6,
					},
				},
			},
		},
		WB_Finisher = {
			Anchor = "Impact",
			HitAt = 0.25, -- the sheet second of the recorded hit (synced to the clip's hit)
			FromWindup = true, -- starts with the clip's windup (CharacterAnimator phase 1)
			Images = {
				"rbxassetid://91890144051181",
				"rbxassetid://103756419659365",
				"rbxassetid://82653888812030",
			},
			Mirrors = {
				"rbxassetid://72509840937296",
				"rbxassetid://113094020416211",
				"rbxassetid://112834776145884",
			},
			Cols = 4,
			CellW = 256,
			CellH = 181,
			PerSheet = 20,
			Frames = 50,
			Fps = 30,
			SizePx = { 847, 600 },
			AnchorPx = { 472.8, 287.3 },
			KnightPx = 328.6,
			Events = {
				{ At = 0, Sound = "WBHit" }, -- picked take, trimmed so it sits where the sample mixes it
				{ At = 0.25, Sound = "FinisherBody" },
				{ At = 0.25, Invert = { Frames = 3 } }, -- QUINN 12-04: the reference holds 3 frames at 30 fps
				-- 12-04 impact pass (Orel: "less impressive in the game"): harder shake, FOV punch, a freeze,
				-- a brighter light, bloom on the flash and a deeper drain so the strike pops off the town
				{ At = 0.25, Shake = { Seconds = 0.35, Strength = 2.4, Studs = 45 } },
				{ At = 0.25, Punch = { Fov = -7, Seconds = 0.25 } },
				{ At = 0.25, Stop = 0.08 },
				{ At = 0.25, Light = { Brightness = 5, Range = 22, Color = "Edge", Seconds = 0.45 } },
				-- the sample's post: a white-cyan flash (0.1 s), then the colour drains and comes back
				{
					At = 0.25,
					Pulse = {
						Name = "WBFlash",
						Seconds = 0.12,
						Brightness = 0.3,
						Contrast = 0.15,
						Saturation = 0,
						TintColor = "Edge",
						Bloom = 1.4,
					},
				},
				{
					At = 0.35,
					Pulse = {
						Name = "WBDrain",
						Seconds = 0.8,
						Brightness = -0.06,
						Contrast = 0.2,
						Saturation = -0.6,
						TintColor = "Core",
					},
				},
			},
		},
		-- WB_Finisher without its floor layers (Orel 12-04: ground effects lie ON the floor): the billboard
		-- part; the crack, rings and ground bolts are WB_FinisherGround, laid flat on the ground (Ground).
		WB_FinisherAir = {
			Anchor = "Impact",
			HitAt = 0.25, -- the sheet second of the recorded hit (synced to the clip's hit)
			FromWindup = true, -- starts with the clip's windup (CharacterAnimator phase 1)
			-- the floor part: Offset = sample studs (forward, right) from this sheet's anchor to the floor point
			Ground = { Effect = "WB_FinisherGround", Offset = { -0.6, 0 }, SampleHeroStuds = 5.5 },
			Images = {
				"rbxassetid://136094279659496",
				"rbxassetid://89140805863682",
				"rbxassetid://71053306815920",
				"rbxassetid://132470559158152",
			}, -- assets/fx/WB/WB_FinisherAir_0..3.png
			Mirrors = {
				"rbxassetid://115043618441380",
				"rbxassetid://111893143021774",
				"rbxassetid://125225703398332",
				"rbxassetid://109566453930869",
			}, -- WB_FinisherAir_0..3_mirror.png
			Cols = 4,
			CellW = 256,
			CellH = 208,
			PerSheet = 16,
			Frames = 50,
			Fps = 30,
			SizePx = { 736, 600 },
			AnchorPx = { 361.8, 287.3 },
			KnightPx = 328.6,
			Events = {
				{ At = 0, Sound = "WBHit" }, -- picked take, trimmed so it sits where the sample mixes it
				{ At = 0.25, Sound = "FinisherBody" },
				{ At = 0.25, Invert = { Frames = 3 } }, -- QUINN 12-04: the reference holds 3 frames at 30 fps
				-- 12-04 impact pass (Orel: "less impressive in the game"): harder shake, FOV punch, a freeze,
				-- a brighter light, bloom on the flash and a deeper drain so the strike pops off the town
				{ At = 0.25, Shake = { Seconds = 0.35, Strength = 2.4, Studs = 45 } },
				{ At = 0.25, Punch = { Fov = -7, Seconds = 0.25 } },
				{ At = 0.25, Stop = 0.08 },
				{ At = 0.25, Light = { Brightness = 5, Range = 22, Color = "Edge", Seconds = 0.45 } },
				-- the sample's post: a white-cyan flash (0.1 s), then the colour drains and comes back
				{
					At = 0.25,
					Pulse = {
						Name = "WBFlash",
						Seconds = 0.12,
						Brightness = 0.3,
						Contrast = 0.15,
						Saturation = 0,
						TintColor = "Edge",
						Bloom = 1.4,
					},
				},
				{
					At = 0.35,
					Pulse = {
						Name = "WBDrain",
						Seconds = 0.8,
						Brightness = -0.06,
						Contrast = 0.2,
						Saturation = -0.6,
						TintColor = "Core",
					},
				},
			},
		},
		-- WB_Finisher's floor layers, recorded straight down (tools/class-fx-render pass "ground"): played
		-- flat on the floor with WB_FinisherAir's clock. Sheet +x = the hero's forward, +y = his right;
		-- AnchorPx = the sample's floor point under the slam (WB_FinisherAir's Ground.Offset from its anchor).
		WB_FinisherGround = {
			Images = {
				"rbxassetid://80585662700315",
				"rbxassetid://108724170254351",
				"rbxassetid://118367864948644",
				"rbxassetid://74372639630334",
			}, -- assets/fx/WB/WB_FinisherGround_0..3.png
			Mirrors = {},
			Cols = 4,
			CellW = 256,
			CellH = 261,
			PerSheet = 12,
			Frames = 46,
			Fps = 30,
			SizePx = { 504, 515 },
			AnchorPx = { 194, 253 },
			KnightPx = 159.8,
			Events = {},
		},
		WN6_Stars = { -- over the stunned attacker's head
			Images = { "rbxassetid://122693626941933" },
			Mirrors = {},
			Cols = 1,
			CellW = 130,
			CellH = 67,
			PerSheet = 15,
			Frames = 10,
			Fps = 31.831,
			SizePx = { 218, 112 },
			AnchorPx = { 109.2, 55.8 },
			KnightPx = 352,
			Scale = 2.5, -- (QUINN 12.03: 1:1 they read tiny over a game-sized head)
			LoopFrom = 0,
			Seconds = 1.85, -- the concept's stun
			Events = {},
		},
	} :: { [string]: any },

	-- Which action plays which effect (the hand-built WarriorFX look plays for the rest). Combo: odd
	-- steps cut 1, even steps cut 2, the last step the finisher (the concept's three cuts).
	-- Each slot lists effects in order of preference: the first with all its sheets uploaded plays
	-- (WB-B, the pick; the WN1 cuts until WB's sheets are in).
	-- Floor sheets (a spec's Ground, GroundSheet): turned about their anchor by this much should a client
	-- show the sheet turned.
	GroundTurnDegrees = 0,

	Combo = {
		Pattern = "^WarriorCombo(%d+)$",
		Odd = { "WB_Cut1", "WN1_Cut1" },
		Even = { "WB_Cut2", "WN1_Cut2" },
		Finisher = { "WB_FinisherAir", "WB_Finisher", "WN1_Finisher" }, -- (Air + Ground once uploaded)
	},
	-- The Neon Toon look's inverted impact frames, on the attacker's own screen. Roblox can't invert
	-- the picture, so this is the nearest: a stark white, colourless frame held for Frames / 30 s.
	Invert = { Name = "WarriorInvertFrame", Brightness = 0.35, Contrast = 1, Saturation = -1, Fps = 30 },
	-- Sounds loaded at start so the first play is on time (QUINN 12-04: the WB windup started ~0.18 s late).
	PreloadSounds = { "WBWindup", "WBHit" },
	Strikes = {
		{ Pattern = "^WarriorSpecial$", Pick = { Name = "Special", Value = "Lunge" }, Effect = "WN4_Lunge" },
		{ Pattern = "^WarriorCharge$", Pick = { Name = "Charge", Value = "Spin" }, Effect = "WN3_Release" },
		-- the Whirlwind skill is the same spin (QUINN 12.03: it still drew the old whirl rings)
		{ Pattern = "^ClassWarriorWhirl$", Effect = "WN3_Release" },
		-- Battle Cry and Skyfall have no concept card of their own: the concept's hit (WN2) is their
		-- base, bigger (Cry_Base / Skyfall_Base below), with WarriorLayersConfig.Over on top
		{ Pattern = "^ClassWarriorCry$", Effect = "Cry_Base" },
		{ Pattern = "^ClassWarriorSkyfall$", Effect = "Skyfall_Base" },
	},
	Charge = { Pick = { Name = "Charge", Value = "Spin" }, Effect = "WN3_Charge" }, -- while "Charging"
	Hit = "WN2_Hit", -- every other Warrior hit (the skills, Rising Cut, Overhead Break)
	Guard = "WN5_Base",
	Blocked = "WN5_Hit",
	Parry = "WN6_Burst",
	Stars = "WN6_Stars",
	-- WN5: the bubble's centre this far up the hero, in knight heights. The concept has 0.48, which
	-- sank the rim ~2 studs into the ground in game (QUINN 12.03): 0.8 puts it just below the feet
	-- (rim radius 0.79 knight).
	GuardCentreUp = 0.8,
	-- WN5: the blocked hit draws this many studs nearer the camera than the bubble, so it is on top.
	BlockedNearer = 2,
	-- WN6: the stars circle this far above the attacker's pivot (the concept: head height, 1.08 of
	-- the knight's height above the feet, ~0.58 above the waist).
	StarsUp = 0.58,
	-- WN6: the clash point from the parrier's feet, in concept pixels (towards the attacker, and up).
	-- The concept's clash is at head height (336 px, ~6 studs in game, QUINN 12.03): chest height.
	ParryAheadPx = 204.8,
	ParryUpPx = 162,
}

-- The skills' bases, from WN2's frames: Battle Cry at the chest, Skyfall on the ground it lands on.
-- Scale draws them bigger; Up (studs) raises the anchor.
do
	local effects = WarriorFlipbookConfig.Effects
	local cry = table.clone(effects.WN2_Hit)
	cry.Anchor = "Chest"
	cry.Scale = 1.6
	effects.Cry_Base = cry
	local skyfall = table.clone(effects.WN2_Hit)
	skyfall.Anchor = "Feet"
	skyfall.Up = 1.2
	skyfall.Scale = 1.8
	effects.Skyfall_Base = skyfall
end

return WarriorFlipbookConfig

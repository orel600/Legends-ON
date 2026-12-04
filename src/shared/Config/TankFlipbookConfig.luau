--!strict
-- The Tank's eight picked moves (TN1-TN8, style C) in the picked Neon Toon look and the void set
-- colour (purple-cyan), 1:1 like the samples (Orel 12-04: "one to one like the examples, no
-- differences"): the sample's own code (art/vfx/class-preview-3d tank.js, engine look 2, way "void",
-- branch claude/project-thread-ot3xmq) rendered frame by frame into sprite sheets by
-- tools/class-fx-render (effect layers only, the move's base camera). Played by SampleFlipbook on a
-- billboard at the Tank's feet; TankFX keeps the sounds, hit-stop and camera kick, and skips its
-- hand-built shapes while a flipbook plays.
--
-- HitAt = seconds into the sheet where the hit lands. At AttackStarted the sheet starts at
-- HitAt - the action's Windup and holds before its hit until the clip's hit (CharacterAnimator
-- phase 2; the server's Active when no clip plays it), so the recorded hit follows the clip's timing
-- (Orel 12-04: slower, longer clips keep the effects aligned). Guard / parry / counter
-- effects start at HitAt - ReactLead when the event arrives.
-- Images "" = not uploaded yet: that effect falls back to TankFX's hand-built look. Sheets:
-- assets/fx/TN/ (layout.json). Mirrors = the same sheets flipped (a move toward the screen's left).

local TankFlipbookConfig = {
	Enabled = true,
	KnightStuds = 6.5, -- the hero's height in game
	MaxDistance = 150,
	ReactLead = 0.03,
	MaxHoldSeconds = 0.6, -- a recording waits at most this long before its hit for the clip's hit
	-- The look's inverted impact frames on a big hit (engine.js lookPost, look 2: 2 frames at 30 fps),
	-- on the Tank's own screen: an event { Invert = frames } at the sheet's HitAt. The same filter as
	-- WarriorFlipbookConfig.Invert (Roblox has no true invert: bright, desaturated, full contrast).
	Invert = { Name = "TankInvertFrame", Brightness = 0.35, Contrast = 1, Saturation = -1, Fps = 30 },

	-- Action -> effect (combo: by step; the TwoHeavy choice's step 2 is its finisher).
	Actions = {
		TankCombo1 = "TN1_Cut1",
		TankCombo2 = "TN1_Cut2",
		TankCombo3 = "TN1_Big",
		TankEarthBreaker = "TN4_Slam",
		TankHook = "TN5_Hook",
		TankThrow = "TN5_Throw",
		ClassTankQuake = "TN6_Quake",
		ClassTankBulwark = "TN7_Bulwark",
		ClassTankTitan = "TN8_Titan",
	} :: { [string]: string },
	ComboFinisher = "TN1_Big", -- the combo's last step, whichever its number
	Guarded = "TN2_Block",
	Parried = "TN3_Parry",
	Counter = "TN7_Counter",
	ShieldHold = "TN7_Bulwark", -- the look held on every shielded hero (Hold), no bubble

	Effects = {
		TN1_Cut1 = { -- tank TN1 C look 2 t 0.000-0.440
			Images = { "rbxassetid://126678792861608", "rbxassetid://78409420359595" },
			Mirrors = { "rbxassetid://115882886354589", "rbxassetid://124667068038894" },
			Cols = 3,
			CellW = 324,
			CellH = 272,
			PerSheet = 9,
			Frames = 13,
			Fps = 30,
			SizePx = { 540, 454 },
			AnchorPx = { 83.0, 416.6 },
			KnightPx = 373.0,
			HitAt = 0.27,
			Events = {},
		},
		TN1_Cut2 = { -- tank TN1 C look 2 t 0.370-0.920
			Images = { "rbxassetid://85267775273365", "rbxassetid://80505694224131" },
			Mirrors = { "rbxassetid://79528109218017", "rbxassetid://73103665777132" },
			Cols = 3,
			CellW = 341,
			CellH = 200,
			PerSheet = 15,
			Frames = 17,
			Fps = 30,
			SizePx = { 795, 467 },
			AnchorPx = { 126.0, 412.6 },
			KnightPx = 373.0,
			HitAt = 0.27,
			Events = {},
		},
		TN1_Big = { -- tank TN1 C look 2 t 0.740-3.100
			Images = {
				"rbxassetid://77089829723768",
				"rbxassetid://92295101844216",
				"rbxassetid://79864120577284",
				"rbxassetid://105979314489562",
			},
			Mirrors = {
				"rbxassetid://105858806770963",
				"rbxassetid://82946478841527",
				"rbxassetid://98953613858892",
				"rbxassetid://83597727501055",
			},
			Cols = 4,
			CellW = 256,
			CellH = 194,
			PerSheet = 20,
			Frames = 71,
			Fps = 30,
			SizePx = { 791, 600 },
			AnchorPx = { 98.0, 439.6 },
			KnightPx = 373.0,
			HitAt = 0.53,
			Events = { { At = 0.53, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
		TN2_Block = { -- tank TN2 C look 2 t 0.620-1.620
			Images = { "rbxassetid://71569840464665", "rbxassetid://126569021417940" },
			Mirrors = { "rbxassetid://78412849459837", "rbxassetid://71086757366569" },
			Cols = 4,
			CellW = 256,
			CellH = 167,
			PerSheet = 24,
			Frames = 30,
			Fps = 30,
			SizePx = { 655, 428 },
			AnchorPx = { 211.8, 419.1 },
			KnightPx = 374.7,
			HitAt = 0.07,
			Events = {},
		},
		TN3_Parry = { -- tank TN3 C look 2 t 0.450-3.300
			Images = { "rbxassetid://131669292665884", "rbxassetid://102007342541935", "rbxassetid://137085737493495" },
			Mirrors = { "rbxassetid://107443357601909", "rbxassetid://87848398101235", "rbxassetid://110036088003464" },
			Cols = 5,
			CellW = 204,
			CellH = 149,
			PerSheet = 30,
			Frames = 85,
			Fps = 30,
			SizePx = { 819, 600 },
			AnchorPx = { 118.3, 447.6 },
			KnightPx = 373.5,
			HitAt = 0.08,
			Events = { { At = 0.08, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
		TN4_Slam = { -- tank TN4 C look 2 t 0.820-4.000
			Images = {
				"rbxassetid://109127878413167",
				"rbxassetid://93842506880704",
				"rbxassetid://90019274927224",
				"rbxassetid://115603326245328",
			},
			Mirrors = {
				"rbxassetid://136964571683160",
				"rbxassetid://79794045279852",
				"rbxassetid://86158778464212",
				"rbxassetid://80670624902059",
			},
			Cols = 4,
			CellW = 256,
			CellH = 160,
			PerSheet = 24,
			Frames = 95,
			Fps = 30,
			SizePx = { 960, 600 },
			AnchorPx = { 362.6, 433.3 },
			KnightPx = 262.3,
			HitAt = 0.6,
			Events = { { At = 0.6, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
		TN5_Hook = { -- tank TN5 C look 2 t 0.000-2.100
			Images = { "rbxassetid://128309956236855", "rbxassetid://84724745037404", "rbxassetid://102762310278129" },
			Mirrors = { "rbxassetid://93246210640797", "rbxassetid://92310805185999", "rbxassetid://116631069606973" },
			Cols = 4,
			CellW = 256,
			CellH = 157,
			PerSheet = 24,
			Frames = 63,
			Fps = 30,
			SizePx = { 651, 401 },
			AnchorPx = { 102.8, 373.7 },
			KnightPx = 218.6,
			HitAt = 0.55,
			Events = {},
		},
		TN5_Throw = { -- tank TN5 C look 2 t 2.160-4.600
			Images = {
				"rbxassetid://132952437969841",
				"rbxassetid://86596384373468",
				"rbxassetid://83796779504831",
				"rbxassetid://97231952853014",
			},
			Mirrors = {
				"rbxassetid://90889447287208",
				"rbxassetid://115064726947232",
				"rbxassetid://99058148291516",
				"rbxassetid://99219162208867",
			},
			Cols = 4,
			CellW = 256,
			CellH = 195,
			PerSheet = 20,
			Frames = 73,
			Fps = 30,
			SizePx = { 744, 569 },
			AnchorPx = { 111.8, 403.7 },
			KnightPx = 218.6,
			HitAt = 0.6,
			Events = { { At = 0.6, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
		TN6_Quake = { -- tank TN6 C look 2 t 0.000-3.000
			Images = {
				"rbxassetid://122752383671679",
				"rbxassetid://74729942586421",
				"rbxassetid://113142676210293",
				"rbxassetid://72367234625287",
			},
			Mirrors = {
				"rbxassetid://88058859543349",
				"rbxassetid://70723559046922",
				"rbxassetid://71919856124251",
				"rbxassetid://127403120093952",
			},
			Cols = 4,
			CellW = 256,
			CellH = 160,
			PerSheet = 24,
			Frames = 90,
			Fps = 30,
			SizePx = { 960, 600 },
			AnchorPx = { 347.8, 351.2 },
			KnightPx = 300.3,
			HitAt = 0.42,
			Events = { { At = 0.42, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
		TN7_Bulwark = { -- tank TN7 C look 2 t 0.000-1.450
			Images = { "rbxassetid://81787487432812", "rbxassetid://72281138161781" },
			Mirrors = { "rbxassetid://116517763928750", "rbxassetid://106689228505414" },
			Cols = 4,
			CellW = 256,
			CellH = 146,
			PerSheet = 28,
			Frames = 44,
			Fps = 30,
			SizePx = { 887, 506 },
			AnchorPx = { 322.9, 304.8 },
			KnightPx = 312.7,
			HitAt = 0.27,
			Events = { { At = 0.27, Invert = 2 } }, -- the sample's white invert frames at its big hit
			-- Held while the shield is up (Orel 12-04: "more screen time"): sheet seconds looped, the
			-- rune circle and pillars standing at full strength (sample g = 1 from 0.6 s)
			Hold = { 0.75, 1.4 },
		},
		TN7_Counter = { -- tank TN7 C look 2 t 1.500-2.200
			Images = { "rbxassetid://129634434324811", "rbxassetid://128308247272213" },
			Mirrors = { "rbxassetid://130563587002629", "rbxassetid://98154157719989" },
			Cols = 3,
			CellW = 341,
			CellH = 228,
			PerSheet = 12,
			Frames = 21,
			Fps = 30,
			SizePx = { 683, 458 },
			AnchorPx = { 320.9, 256.8 },
			KnightPx = 312.7,
			HitAt = 0.05,
			Events = {},
		},
		TN8_Titan = { -- tank TN8 C look 2 t 0.780-4.200
			Images = { "rbxassetid://90306646127788", "rbxassetid://92384781102912", "rbxassetid://129445535217220" },
			Mirrors = { "rbxassetid://93675335569137", "rbxassetid://82990953367744", "rbxassetid://99500859678448" },
			Cols = 5,
			CellW = 204,
			CellH = 144,
			PerSheet = 35,
			Frames = 103,
			Fps = 30,
			SizePx = { 849, 600 },
			AnchorPx = { 227.4, 455.5 },
			KnightPx = 193.5,
			HitAt = 0.6,
			Events = { { At = 0.6, Invert = 2 } }, -- the sample's white invert frames at its big hit
		},
	} :: { [string]: any },
}

return TankFlipbookConfig

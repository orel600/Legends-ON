--!strict
-- The approved Warrior concept effects (WN1-WN6, claude.ai/artifact/SeUHMdCxo3B23zp7Kzhz8b) played
-- 1:1 in game: the concept's own drawing code rendered frame by frame (transparent background, no
-- knight / enemy / backdrop) into sprite sheets, shown on a camera-facing billboard at the concept's
-- timing and scale (Orel 3.12: "transplant exactly what we built", one effect first: WN1).
-- The renderer is tools/wn-render (see its README). Player: src/client/VFX/WarriorFlipbook.luau.
--
-- Pixels below are in the cropped concept frame (the render is 1280x800, cropped to SizePx); the
-- concept knight is KnightPx tall, so 1 px = KnightStuds / KnightPx studs in game.
-- Image "" = no sheet uploaded yet: that action falls back to the hand-built WarriorFX look.

local WarriorFlipbookConfig = {
	Enabled = true,
	KnightPx = 368, -- the concept knight's height in the 1280x800 render (H * 0.46)
	KnightStuds = 6.5, -- the hero's height in game (the rigged Warrior at 1.25x)
	MaxDistance = 150,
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
			Image = "rbxassetid://97108908771426",
			ImageMirror = "rbxassetid://72270114532314",
			Cols = 3,
			Rows = 5,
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
			Image = "rbxassetid://108649778510145",
			ImageMirror = "rbxassetid://88134568246376",
			Cols = 3,
			Rows = 5,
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
			Image = "rbxassetid://72385409692956",
			ImageMirror = "rbxassetid://111083441411642",
			Cols = 3,
			Rows = 5,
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
	} :: { [string]: any },

	-- Which action plays which effect. Combo: odd steps cut 1, even steps cut 2, the last step the
	-- finisher (as the concept's three cuts).
	Combo = { Pattern = "^WarriorCombo(%d+)$", Odd = "WN1_Cut1", Even = "WN1_Cut2", Finisher = "WN1_Finisher" },
}

return WarriorFlipbookConfig

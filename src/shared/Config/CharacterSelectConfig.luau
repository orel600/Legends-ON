--!strict
-- Character select (docs/concept/character-select-v1.md). Everything is a proposal until Orel decides.
--
-- OREL'S 4 PICKS = the 4 lines in Choices. Each answer is a one-line change:
--   Q1 WhenChoose  : "EachRun" (A)  | "Once" (B: first choice is final)  | "EachRunRemember" (C, recommended)
--   Q2 Duplicates  : "AllowedWithWarning" (A, recommended)  | "Forbidden" (B)
--   Q3 WhereSwitch : "StartAreaOnly" (A, recommended)  | "BetweenRooms" (B: also in the pause before a new room)
--   Q4 Remember    : true (A: the last class is remembered between sessions)  | false (B)

export type WhenChoose = "EachRun" | "Once" | "EachRunRemember"
export type Duplicates = "AllowedWithWarning" | "Forbidden"
export type WhereSwitch = "StartAreaOnly" | "BetweenRooms"

export type Difficulty = "Easy" | "Medium" | "Hard"

-- The picker's showcase (player-facing, English). Ratings are 1..5 pips, relative between the five
-- classes (Health from MaxHealth, Speed from WalkSpeedMultiplier, the rest by how the kit plays).
export type Ratings = { Health: number, Damage: number, Speed: number, Range: number }

export type ClassInfo = {
	Id: string, -- = the kit name in Shared.Kits (when Available)
	Name: string, -- player-facing, English
	Blurb: string, -- a few words, player-facing
	Available: boolean, -- false = shown as "coming soon"
	Role: string, -- one word under the name ("Defender")
	Difficulty: Difficulty,
	Ratings: Ratings,
	Strengths: { string }, -- 3 short lines, what the class is great at
}

local CharacterSelectConfig = {
	Choices = {
		WhenChoose = "EachRunRemember" :: WhenChoose, -- Q1
		Duplicates = "AllowedWithWarning" :: Duplicates, -- Q2
		WhereSwitch = "StartAreaOnly" :: WhereSwitch, -- Q3
		Remember = true, -- Q4
	},

	-- The five classes, in screen order.
	Classes = {
		{
			Id = "Tank",
			Name = "Tank",
			Blurb = "Takes hits, grabs foes",
			Available = true,
			Role = "Defender",
			Difficulty = "Easy" :: Difficulty,
			Ratings = { Health = 5, Damage = 3, Speed = 2, Range = 1 }, -- 200 HP, speed x0.85
			Strengths = { "The most health of any hero", "Hook pulls enemies to you", "Parry at the right moment" },
		},
		{
			Id = "Warrior",
			Name = "Sword Fighter",
			Blurb = "Fast blade, timed guard",
			Available = true,
			Role = "Fighter",
			Difficulty = "Easy" :: Difficulty,
			Ratings = { Health = 3, Damage = 4, Speed = 3, Range = 2 }, -- 120 HP, speed x1
			Strengths = { "Fast sword combos", "A heavy slash that breaks armor", "Block to stay alive" },
		},
		{
			Id = "Archer",
			Name = "Archer",
			Blurb = "Far and precise",
			Available = true,
			Role = "Ranger",
			Difficulty = "Medium" :: Difficulty,
			Ratings = { Health = 2, Damage = 3, Speed = 4, Range = 5 }, -- 90 HP, speed x1.05
			Strengths = { "Hits from far away", "Charged arrows pierce a line", "Leaps away from danger" },
		},
		{
			Id = "Mage",
			Name = "Mage",
			Blurb = "Freezes and blasts",
			Available = true,
			Role = "Spellcaster",
			Difficulty = "Hard" :: Difficulty,
			Ratings = { Health = 1, Damage = 5, Speed = 3, Range = 4 }, -- 80 HP, speed x1
			Strengths = { "Freezes groups of enemies", "Ice wall slows foes down", "Blinks out of trouble" },
		},
		{
			Id = "Assassin",
			Name = "Assassin",
			Blurb = "Fast and fragile",
			Available = true,
			Role = "Striker",
			Difficulty = "Hard" :: Difficulty,
			Ratings = { Health = 1, Damage = 5, Speed = 5, Range = 1 }, -- 70 HP, speed x1.15
			Strengths = { "The fastest hero", "Backstabs for huge damage", "Smoke bomb to vanish" },
		},
	} :: { ClassInfo },

	-- Picker look and feel (client CharacterSelect + ClassPreview). Sizes in px, times in seconds.
	Look = {
		FirstPreview = "Warrior", -- the class shown first to a brand-new player (an Easy one)
		MaxWidth = 760,
		MaxHeight = 300,
		ListWidth = 150, -- the class list on the left
		ListWidthCompact = 124, -- below CompactWidth
		HeroWidth = 210, -- the 3D hero preview
		HeroWidthCompact = 170,
		CompactWidth = 700, -- panel narrower than this = compact columns
		StatLabels = { "Health", "Damage", "Speed", "Range" },
		DifficultyColors = {
			Easy = Color3.fromRGB(132, 222, 120),
			Medium = Color3.fromRGB(246, 202, 92),
			Hard = Color3.fromRGB(236, 96, 80),
		} :: { [string]: Color3 },
		-- 3D preview
		HeroYawDegrees = 25, -- turned a little toward the camera's left (weapon hand shows)
		HeroSwayDegrees = 14, -- slow turn back and forth
		HeroSwaySeconds = 6, -- one full sway
		BreatheDegrees = 2.5, -- chest rise
		BreatheSeconds = 3,
		CameraFov = 30,
		FrameMargin = 1.12, -- the hero fills this much less than the view
		HeroTopRoom = 0.14, -- this share of the view's top stays free for the message line
		PowerPoseSeconds = 1.1, -- after a pick, the class's charge pose is held this long
		-- the pick moment
		CelebrateSeconds = 1.5, -- the arrival picker closes after this (never sooner than UiConfig's)
		GlowFlashSeconds = 0.6, -- the character's class-colour glow in the world fades over this
	},

	PadCountdownSeconds = 5, -- tuning-v1.1: everyone on the start pad -> run starts after this
	PadHeight = 8, -- studs above the pad that still count as "on the pad"
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(CharacterSelectConfig)

return CharacterSelectConfig

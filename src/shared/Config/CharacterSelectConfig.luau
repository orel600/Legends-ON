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

export type ClassInfo = {
	Id: string, -- = the kit name in Shared.Kits (when Available)
	Name: string, -- player-facing, English
	Blurb: string, -- a few words, player-facing
	Available: boolean, -- false = shown as "coming soon"
}

local CharacterSelectConfig = {
	Choices = {
		WhenChoose = "EachRunRemember" :: WhenChoose, -- Q1
		Duplicates = "AllowedWithWarning" :: Duplicates, -- Q2
		WhereSwitch = "StartAreaOnly" :: WhereSwitch, -- Q3
		Remember = true, -- Q4
	},

	-- The five classes, in screen order. Only the tank is built so far.
	Classes = {
		{ Id = "Tank", Name = "Tank", Blurb = "Takes hits, grabs foes", Available = true },
		{ Id = "Warrior", Name = "Sword Fighter", Blurb = "Fast blade, timed guard", Available = false },
		{ Id = "Archer", Name = "Archer", Blurb = "Far and precise", Available = false },
		{ Id = "Mage", Name = "Mage", Blurb = "Freezes and blasts", Available = false },
		{ Id = "Assassin", Name = "Assassin", Blurb = "Fast and fragile", Available = false },
	} :: { ClassInfo },

	PadCountdownSeconds = 5, -- BOB PLACEHOLDER: everyone on the start pad -> run starts after this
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

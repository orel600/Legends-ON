--!strict
-- Shopkeeper looks: rigged 3D keepers (Meshy rigs, 24 bones) that replace the greybox body of some
-- town keepers. Looks only: the keeper's Talk / errand prompt, name and lines do not change.
--   ServerStorage.Models.Keepers.<Template>  -> the rigged model, imported into the place
-- A missing template is normal: that keeper keeps its greybox look.
-- The calm idle (breathing, a slow sway, the head turning to a nearby player, a nod when talked
-- to) is written in code (client KeeperAnimator), so no animation is uploaded.

export type Keeper = {
	Template: string, -- model name in ServerStorage.Models.Keepers
	Height: number, -- studs, feet to top of the model's box
	ArmDropDegrees: number, -- the arms hang this far below level at rest (wide bodies need less)
	FootOffset: number, -- studs up (+) or down (-) after standing on the box bottom (measured in Studio)
	StandOffset: Vector3?, -- moves the whole keeper (prompt too) in its own space, studs
}

local KeeperLookConfig = {
	FolderName = "Keepers", -- ServerStorage.Models.<FolderName>
	Tag = "KeeperLook", -- CollectionService tag on a keeper that wears a rigged model
	VisualName = "KeeperVisual", -- the rigged clone inside the keeper model
	FrameAttribute = "KeeperFrame", -- on the visual: the model frame (front +Z, up +Y, left +X) in world space
	BodyCenterHeight = 3.65, -- greybox: studs from the feet to the centre of the "Body" part (TownProps.person)

	-- Keeper Name (TownConfig) -> look. First three: the Meshy pilot cast (thread "Nacht").
	Keepers = {
		["Barkeep Hilda"] = { Template = "Hilda", Height = 6.2, ArmDropDegrees = 62, FootOffset = -0.1 },
		["Alchemist Orrin"] = { Template = "Orrin", Height = 6.4, ArmDropDegrees = 66, FootOffset = -0.1 },
		["Weaver Ida"] = {
			Template = "Ida",
			Height = 5,
			ArmDropDegrees = 62,
			FootOffset = 0.1,
			-- Studio 30.11: behind the 3-stud counter only her head showed. She stands in front of the
			-- stall, beside its right post (keeper space: X sideways, -Z towards the street).
			StandOffset = Vector3.new(5, 0, -4.4),
		},
	} :: { [string]: Keeper },

	-- Client idle
	AnimateMaxDistance = 70, -- studs from the camera; farther keepers hold their rest pose
	AnimateMaxDistanceTouch = 50, -- phones
	BreathSeconds = 4.2, -- one breath
	BreathDegrees = 1.6, -- chest lean in and out
	SwaySeconds = 7, -- one slow side-to-side sway
	SwayDegrees = 1.4,
	LookDistance = 16, -- a player closer than this gets looked at
	LookMaxDegrees = 55, -- the head never turns further than this
	LookBlendPerSecond = 3, -- how fast the head turns to a player and back
	NeckShare = 0.4, -- of the look turn: on the neck (the rest on the head)
	NodSeconds = 0.7, -- a nod when the player talks to the keeper
	NodDegrees = 12,
	BoneWaitTries = 40, -- a model still streaming in: look for its bones again this many times
	BoneWaitSeconds = 0.25,
}

return KeeperLookConfig

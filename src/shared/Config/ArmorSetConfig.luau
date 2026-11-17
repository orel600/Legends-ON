--!strict
-- Armour sets worn on RIGGED character visuals (Orel 17.11: the tank armour set goes in). Visual only:
-- no stats, slots or inventory. Every piece is non-colliding, Massless and never queried.
-- Templates: ServerStorage.Models.ArmorSets.<Set>.<Piece> (MAX imports ARI's REV D3 export).
-- Each piece rides ONE Bone of the rig (BoneMount, a RigidConstraint), at `Offset` from the Bone's
-- rest pose. The shoulder caps instead follow UpperTorso fully plus the upper arm's rotation
-- relative to the torso, scaled per torso axis, about the shoulder joint, every frame on the client
-- (ArmorCapFollow; ARI's FIT_NOTES "Cap mount for BOB").
-- Region -> bone, item grouping and the cap factors: art/char/tank/armor_fit/FIT_NOTES.md REV D3.
-- All Offsets BOB PLACEHOLDER until ARI's region -> bone / offset table.

export type Follow = {
	Torso: string, -- the torso Bone (followed fully)
	Arm: string, -- the upper-arm Bone whose rotation relative to the torso is followed, scaled
	-- Scale of that rotation's axis-angle per TORSO axis: X lateral (forward / back swing), Y vertical
	-- (twist), Z front (sideways raise). ARI: 0.30 / 0.40 / 0.85.
	Scale: Vector3,
}

export type Piece = {
	Model: string, -- the template's name in the set folder
	Bone: string, -- the rig Bone it rides (for a Follow piece: where its rest pose is measured from)
	Offset: CFrame, -- from the Bone's rest pose to the piece's pivot
	Follow: Follow?, -- set = client-driven (the shoulder caps)
}

export type ArmorSet = {
	Items: { [string]: { Piece } }, -- swap units (one item = pieces worn together)
	Equip: { string }, -- the items worn
}

local CAP_SCALE = Vector3.new(0.30, 0.40, 0.85)
local REST = CFrame.identity -- BOB PLACEHOLDER (ARI's table)

local ArmorSetConfig = {
	-- Per kit: the set worn, or nil (off). Off until ARI's offsets + MAX's import land; then "Claude".
	Worn = {
		Tank = nil :: string?,
	} :: { [string]: string? },

	Folder = "ArmorSets", -- under ServerStorage.Models
	ContainerName = "KitArmor", -- the model holding a character's pieces (hidden in first person)
	CapFollowTag = "ArmorCapFollow", -- CollectionService tag the client's cap follow looks for

	Sets = {
		Claude = {
			Items = {
				Chest = { { Model = "Chest", Bone = "UpperTorso", Offset = REST } }, -- incl. the belt
				Back = { { Model = "Back", Bone = "UpperTorso", Offset = REST } },
				Hip = {
					{ Model = "Hip_L", Bone = "LowerTorso", Offset = REST },
					{ Model = "Hip_R", Bone = "LowerTorso", Offset = REST },
				},
				-- One swap unit (MAX / ARI): Thigh + Knee + Shin + Boot, left and right together.
				Legs = {
					{ Model = "Thigh_L", Bone = "LeftUpperLeg", Offset = REST },
					{ Model = "Thigh_R", Bone = "RightUpperLeg", Offset = REST },
					{ Model = "Knee_L", Bone = "LeftLowerLeg", Offset = REST },
					{ Model = "Knee_R", Bone = "RightLowerLeg", Offset = REST },
					{ Model = "Shin_L", Bone = "LeftLowerLeg", Offset = REST },
					{ Model = "Shin_R", Bone = "RightLowerLeg", Offset = REST },
					{ Model = "Boot_L", Bone = "LeftFoot", Offset = REST },
					{ Model = "Boot_R", Bone = "RightFoot", Offset = REST },
				},
				-- Two-part shoulder: the sleeve rides the upper arm, the cap follows (see top).
				Shoulders = {
					{ Model = "Shoulder_L", Bone = "LeftUpperArm", Offset = REST },
					{ Model = "Shoulder_R", Bone = "RightUpperArm", Offset = REST },
					{
						Model = "ShoulderCap_L",
						Bone = "UpperTorso",
						Offset = REST,
						Follow = { Torso = "UpperTorso", Arm = "LeftUpperArm", Scale = CAP_SCALE },
					},
					{
						Model = "ShoulderCap_R",
						Bone = "UpperTorso",
						Offset = REST,
						Follow = { Torso = "UpperTorso", Arm = "RightUpperArm", Scale = CAP_SCALE },
					},
				},
				Forearms = {
					{ Model = "Forearm_L", Bone = "LeftLowerArm", Offset = REST },
					{ Model = "Forearm_R", Bone = "RightLowerArm", Offset = REST },
				},
			},
			Equip = { "Chest", "Back", "Hip", "Legs", "Shoulders", "Forearms" },
		},
	} :: { [string]: ArmorSet },
}

return ArmorSetConfig

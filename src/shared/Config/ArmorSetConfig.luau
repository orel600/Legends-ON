--!strict
-- Armour sets worn on RIGGED character visuals (Orel 17.11: the tank armour set goes in). Visual only:
-- no stats, slots or inventory. Every piece is non-colliding, Massless and never queried.
-- Templates: ServerStorage.Models.ArmorSets.<Set>.<Piece> (MAX imports ARI's REV D3 export).
-- Each piece rides ONE Bone of the rig (BoneMount, a RigidConstraint). Where it sits at rest: the
-- templates keep their RIG-SPACE CFrames from the import (hips at the origin; MAX / ARI), so by
-- default rest = the visual's root Part x RigOrigin^-1 x the template's pivot, computed at spawn; a
-- piece's Offset (from its Bone's rest pose) overrides that. The shoulder caps instead follow
-- UpperTorso fully plus the upper arm's rotation relative to the torso, scaled per torso axis, about
-- the shoulder joint, every frame on the client (ArmorCapFollow; ARI's FIT_NOTES "Cap mount for BOB").
-- Region -> bone, item grouping and the cap factors: art/char/tank/armor_fit/FIT_NOTES.md REV D3.
-- Offsets: ARI's table, measured in Studio on TankRig at rest (Offset = boneRest^-1 * the piece's rest
-- CFrame); the piece's .CFrame = bone * Offset. Without an Offset the rig-space rule applies.

export type Follow = {
	Torso: string, -- the torso Bone (followed fully)
	Arm: string, -- the upper-arm Bone whose rotation relative to the torso is followed, scaled
	-- Scale of that rotation's axis-angle per TORSO axis: X lateral (forward / back swing), Y vertical
	-- (twist), Z front (sideways raise). ARI: 0.30 / 0.40 / 0.85 (confirmed in Studio: the UpperTorso
	-- bone's rest axes are body-aligned, +X right, +Y up, +Z back).
	Scale: Vector3,
	-- The shoulder joint (the UpperArm head) in UpperTorso space; nil = measured from the arm Bone.
	CapPivot: Vector3?,
}

export type Piece = {
	Model: string, -- the template's name in the set folder
	Bone: string, -- the rig Bone it rides (for a Follow piece: where its rest pose is measured from)
	Offset: CFrame?, -- optional: from the Bone's rest pose to the piece's pivot (overrides rig space)
	Follow: Follow?, -- set = client-driven (the shoulder caps)
}

export type ArmorSet = {
	Items: { [string]: { Piece } }, -- swap units (one item = pieces worn together)
	Equip: { string }, -- the items worn
	-- The rig root Part's CFrame in the templates' import space (MAX: hips at the origin = identity).
	RigOrigin: CFrame,
}

local CAP_SCALE = Vector3.new(0.30, 0.40, 0.85)

local ArmorSetConfig = {
	-- Per kit: the set worn, or nil (off). Off until QUINN's test run passes; then "Claude".
	Worn = {
		Tank = "Claude" :: string?, -- TEST ONLY (test/tank-armor-on-v3, never merged)
	} :: { [string]: string? },

	Folder = "ArmorSets", -- under ServerStorage.Models
	ContainerName = "KitArmor", -- the model holding a character's pieces (hidden in first person)
	CapFollowTag = "ArmorCapFollow", -- CollectionService tag the client's cap follow looks for

	Sets = {
		Claude = {
			Items = {
				Chest = {
					{
						Model = "Chest",
						Bone = "UpperTorso",
						Offset = CFrame.new(0.0000, 0.2451, -0.0751, 1, 0, 0, 0, 1, 0, 0, 0, 1),
					},
				}, -- incl. the belt
				Back = {
					{
						Model = "Back",
						Bone = "UpperTorso",
						Offset = CFrame.new(0.0000, 0.3536, 0.8300, 1, 0, 0, 0, 1, 0, 0, 0, 1),
					},
				},
				Hip = {
					{
						Model = "Hip_L",
						Bone = "LowerTorso",
						Offset = CFrame.new(-0.5846, 0.2255, -0.2681, 1, 0, 0, 0, 1, 0, 0, 0, 1),
					},
					{
						Model = "Hip_R",
						Bone = "LowerTorso",
						Offset = CFrame.new(0.5845, 0.2255, -0.2681, 1, 0, 0, 0, 1, 0, 0, 0, 1),
					},
				},
				-- One swap unit (MAX / ARI): Thigh + Knee + Shin + Boot, left and right together.
				Legs = {
					{
						Model = "Thigh_L",
						Bone = "LeftUpperLeg",
						Offset = CFrame.new(
							-0.1703,
							0.4612,
							0.0957,
							0.9535,
							-0.2139,
							0.2123,
							-0.2123,
							-0.9767,
							-0.0303,
							0.2139,
							-0.0162,
							-0.9767
						),
					},
					{
						Model = "Thigh_R",
						Bone = "RightUpperLeg",
						Offset = CFrame.new(
							0.1707,
							0.4594,
							0.0956,
							0.9535,
							0.2139,
							-0.2123,
							0.2123,
							-0.9767,
							-0.0303,
							-0.2139,
							-0.0162,
							-0.9767
						),
					},
					{
						Model = "Knee_L",
						Bone = "LeftLowerLeg",
						Offset = CFrame.new(
							-0.1609,
							-0.1167,
							0.1432,
							0.9966,
							-0.0567,
							0.0604,
							-0.0604,
							-0.9963,
							0.0604,
							0.0567,
							-0.0638,
							-0.9963
						),
					},
					{
						Model = "Knee_R",
						Bone = "RightLowerLeg",
						Offset = CFrame.new(
							0.1609,
							-0.1167,
							0.1432,
							0.9966,
							0.0567,
							-0.0604,
							0.0604,
							-0.9963,
							0.0604,
							-0.0567,
							-0.0638,
							-0.9963
						),
					},
					{
						Model = "Shin_L",
						Bone = "LeftLowerLeg",
						Offset = CFrame.new(
							0.0240,
							0.8775,
							-0.1507,
							0.9966,
							-0.0567,
							0.0604,
							-0.0604,
							-0.9963,
							0.0604,
							0.0567,
							-0.0638,
							-0.9963
						),
					},
					{
						Model = "Shin_R",
						Bone = "RightLowerLeg",
						Offset = CFrame.new(
							-0.0209,
							0.8775,
							-0.1509,
							0.9966,
							0.0567,
							-0.0604,
							0.0604,
							-0.9963,
							0.0604,
							-0.0567,
							-0.0638,
							-0.9963
						),
					},
					{
						Model = "Boot_L",
						Bone = "LeftFoot",
						Offset = CFrame.new(
							-0.1095,
							0.0677,
							-0.0870,
							1.0000,
							0.0000,
							0.0000,
							0.0000,
							-0.5240,
							-0.8517,
							0.0000,
							0.8517,
							-0.5240
						),
					},
					{
						Model = "Boot_R",
						Bone = "RightFoot",
						Offset = CFrame.new(
							0.1095,
							0.0677,
							-0.0870,
							1.0000,
							0.0000,
							0.0000,
							0.0000,
							-0.5240,
							-0.8517,
							0.0000,
							0.8517,
							-0.5240
						),
					},
				},
				-- Two-part shoulder: the sleeve rides the upper arm, the cap follows (see top).
				Shoulders = {
					{
						Model = "Shoulder_L",
						Bone = "LeftUpperArm",
						Offset = CFrame.new(
							-0.1071,
							-0.1300,
							-0.2596,
							0.7914,
							-0.3988,
							0.4633,
							-0.4633,
							-0.8857,
							0.0290,
							0.3988,
							-0.2375,
							-0.8857
						),
					},
					{
						Model = "Shoulder_R",
						Bone = "RightUpperArm",
						Offset = CFrame.new(
							0.1075,
							-0.1299,
							-0.2598,
							0.7914,
							0.3988,
							-0.4633,
							0.4633,
							-0.8857,
							0.0290,
							-0.3988,
							-0.2375,
							-0.8857
						),
					},
					{
						Model = "ShoulderCap_L",
						Bone = "UpperTorso",
						Offset = CFrame.new(-1.1606, 1.1078, 0.1763, 1, 0, 0, 0, 1, 0, 0, 0, 1),
						Follow = {
							Torso = "UpperTorso",
							Arm = "LeftUpperArm",
							Scale = CAP_SCALE,
							CapPivot = Vector3.new(-1.0357, 0.9200, 0.0000),
						},
					},
					{
						Model = "ShoulderCap_R",
						Bone = "UpperTorso",
						Offset = CFrame.new(1.1612, 1.1089, 0.1763, 1, 0, 0, 0, 1, 0, 0, 0, 1),
						Follow = {
							Torso = "UpperTorso",
							Arm = "RightUpperArm",
							Scale = CAP_SCALE,
							CapPivot = Vector3.new(1.0357, 0.9200, 0.0000),
						},
					},
				},
				Forearms = {
					{
						Model = "Forearm_L",
						Bone = "LeftLowerArm",
						Offset = CFrame.new(
							-0.0024,
							0.3874,
							-0.0999,
							0.9722,
							-0.1678,
							0.1633,
							-0.1633,
							-0.9857,
							-0.0408,
							0.1678,
							0.0130,
							-0.9857
						),
					},
					{
						Model = "Forearm_R",
						Bone = "RightLowerArm",
						Offset = CFrame.new(
							0.0024,
							0.3874,
							-0.0999,
							0.9722,
							0.1678,
							-0.1633,
							0.1633,
							-0.9857,
							-0.0408,
							-0.1678,
							0.0130,
							-0.9857
						),
					},
				},
			},
			Equip = { "Chest", "Back", "Hip", "Legs", "Shoulders", "Forearms" },
			RigOrigin = CFrame.identity, -- the TankRig RootPart at the import origin (hips)
		},
	} :: { [string]: ArmorSet },
}

return ArmorSetConfig

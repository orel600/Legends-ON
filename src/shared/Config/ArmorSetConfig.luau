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
-- NO stored per-piece offsets (MAX 17.11): each piece's rest pose comes from its own template at
-- spawn (the rig-space rule above), so a re-exported piece (D4 / D5 sleeves, knees) just works. A
-- stored offset broke when the importer re-centred a changed piece's CFrame on its new bounding box.
-- Offset stays available for a one-off correction only.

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

-- A set built at runtime instead of from a template file: each piece's mesh id, size and rig-space
-- position, and one shared SurfaceAppearance (ColorMap + EmissiveMask). "" = not uploaded.
export type Build = {
	ColorMap: string,
	EmissiveMask: string,
	EmissiveStrength: number,
	EmissiveTint: Color3,
	-- The pre-authored SurfaceAppearance cloned onto every piece (ServerStorage.Models.Surfaces.<this>,
	-- assets/models/Surfaces/<this>.rbxmx; scripts cannot write the map Content properties).
	SurfaceTemplate: string,
	-- No template: TextureID palette over this plain colour, so the set still reads dark.
	FallbackColor: Color3,
	-- The authoring rig's bone heads (rig space, hips at the origin): each piece is placed from its
	-- Bone's live position by (Position - BoneHeads[Bone]) x the hosted rig's scale.
	BoneHeads: { [string]: Vector3 },
	-- Extra size/offset multiplier on top of the measured rig scale (QA tuning; 1 = as measured).
	ScaleTune: number,
	-- Scale: an extra size multiplier on that piece only, about its centre: a number (all axes) or a
	-- Vector3 (per axis). Default 1 (DANA A5 silhouette anchor; round 3: narrower boots).
	-- Surface: this piece's own SurfaceAppearance template instead of SurfaceTemplate, never re-finished
	-- by the grade ladder (the Legendary gold trims).
	Pieces: {
		[string]: { MeshId: string, Size: Vector3, Position: Vector3, Scale: (number | Vector3)?, Surface: string? },
	},
}

export type ArmorSet = {
	Items: { [string]: { Piece } }, -- swap units (one item = pieces worn together)
	Equip: { string }, -- the items worn
	-- The rig root Part's CFrame in the templates' import space (MAX: hips at the origin = identity).
	RigOrigin: CFrame,
	Build: Build?,
	-- The grade ladder's piece groups (ArmorGradeConfig): group -> piece Models; unlisted = Epic.
	Grades: { [string]: { string } }?,
}

local CAP_SCALE = Vector3.new(0.30, 0.40, 0.85)

local ArmorSetConfig = {
	-- Per kit: the set worn, or nil (off).
	Worn = {
		Tank = "Claude" :: string?, -- ON (Orel 18.11, after QUINN's D5 check)
		-- ON (Orel 12-04: "why isn't the Warrior wearing his set?"); missing templates = no armour, one note
		Warrior = "Stormguard" :: string?,
	} :: { [string]: string? },
	-- While workspace "BenchmarkLook" is on (BenchmarkLookConfig, live A/B): these replace Worn.
	-- A class joining the benchmark (BenchmarkLookConfig.Classes): its set name here + a Sets entry with
	-- Build (palette / emissive ids, SurfaceTemplate, BoneHeads, Pieces from ARI's mounts.json).
	BenchmarkWorn = {
		Warrior = "StormguardV2",
		Tank = "ClaudeV2", -- graded (ArmorGradeConfig.Classes.Tank): pieces per grade group
	} :: { [string]: string },

	Folder = "ArmorSets", -- under ServerStorage.Models
	-- Sets kept as model files in the repo (assets/models/ArmorSets/<Set>.rbxmx, mounted by Rojo here, under
	-- ServerStorage): looked up first, so the Studio-only ServerStorage.Models stays untouched.
	TemplatesFolder = "ArmorSetTemplates",
	ContainerName = "KitArmor", -- the model holding a character's pieces (hidden in first person)
	CapFollowTag = "ArmorCapFollow", -- CollectionService tag the client's cap follow looks for

	Sets = {
		Claude = {
			Items = {
				Chest = {
					{
						Model = "Chest",
						Bone = "UpperTorso",
					},
				}, -- incl. the belt
				Back = {
					{
						Model = "Back",
						Bone = "UpperTorso",
					},
				},
				Hip = {
					{
						Model = "Hip_L",
						Bone = "LowerTorso",
					},
					{
						Model = "Hip_R",
						Bone = "LowerTorso",
					},
				},
				-- One swap unit (MAX / ARI): Thigh + Knee + Shin + Boot, left and right together.
				Legs = {
					{
						Model = "Thigh_L",
						Bone = "LeftUpperLeg",
					},
					{
						Model = "Thigh_R",
						Bone = "RightUpperLeg",
					},
					{
						Model = "Knee_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Knee_R",
						Bone = "RightLowerLeg",
					},
					{
						Model = "Shin_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Shin_R",
						Bone = "RightLowerLeg",
					},
					{
						Model = "Boot_L",
						Bone = "LeftFoot",
					},
					{
						Model = "Boot_R",
						Bone = "RightFoot",
					},
				},
				-- Two-part shoulder: the sleeve rides the upper arm, the cap follows (see top).
				Shoulders = {
					{
						Model = "Shoulder_L",
						Bone = "LeftUpperArm",
					},
					{
						Model = "Shoulder_R",
						Bone = "RightUpperArm",
					},
					{
						Model = "ShoulderCap_L",
						Bone = "UpperTorso",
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
					},
					{
						Model = "Forearm_R",
						Bone = "RightLowerArm",
					},
				},
			},
			Equip = { "Chest", "Back", "Hip", "Legs", "Shoulders", "Forearms" },
			RigOrigin = CFrame.identity, -- the TankRig RootPart at the import origin (hips)
		},
		-- Warrior "Stormguard" (ARI 2.12, art/char/warrior/armor_stormguard, REV D3 format; generated from
		-- assets/char/warrior/armor_stormguard/Set_Stormguard_mounts.json). Worn whole (T3: every item):
		-- the armour tiers (armor-tiers-mapping.md) are not wired yet, so every Warrior wears all of it.
		Stormguard = {
			Items = {
				Belt = {
					{
						Model = "Belt",
						Bone = "LowerTorso",
					},
				},
				Boots = {
					{
						Model = "Boot_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Boot_R",
						Bone = "RightLowerLeg",
					},
				},
				Bracers = {
					{
						Model = "Bracer_L",
						Bone = "LeftLowerArm",
					},
					{
						Model = "Bracer_R",
						Bone = "RightLowerArm",
					},
				},
				Cape = {
					{
						Model = "Cape",
						Bone = "UpperTorso",
					},
				},
				Chest = {
					{
						Model = "Chest",
						Bone = "UpperTorso",
					},
				},
				Glow = {
					{
						Model = "BracerGlow_L",
						Bone = "LeftLowerArm",
					},
					{
						Model = "BracerGlow_R",
						Bone = "RightLowerArm",
					},
					{
						Model = "ChestGlow",
						Bone = "UpperTorso",
					},
				},
				Greaves = {
					{
						Model = "Greave_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Greave_R",
						Bone = "RightLowerLeg",
					},
				},
				Pauldrons = {
					{
						Model = "Pauldron_L",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "LeftUpperArm",
							Scale = CAP_SCALE,
							CapPivot = Vector3.new(-0.7143, 1.5400, 0.0000),
						},
					},
					{
						Model = "Pauldron_R",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "RightUpperArm",
							Scale = CAP_SCALE,
							CapPivot = Vector3.new(0.7143, 1.5400, 0.0000),
						},
					},
				},
				Sleeves = {
					{
						Model = "Sleeve_L",
						Bone = "LeftUpperArm",
					},
					{
						Model = "Sleeve_R",
						Bone = "RightUpperArm",
					},
				},
				Tassets = {
					{
						Model = "Tasset_L",
						Bone = "LeftUpperLeg",
					},
					{
						Model = "Tasset_R",
						Bone = "RightUpperLeg",
					},
				},
			},
			Equip = {
				"Belt",
				"Boots",
				"Bracers",
				"Cape",
				"Chest",
				"Glow",
				"Greaves",
				"Pauldrons",
				"Sleeves",
				"Tassets",
			},
			RigOrigin = CFrame.identity, -- the warrior rig at rest, hips at the origin (mounts json "frame")
		},
		-- Warrior "StormguardV2" (Benchmark A, ARI 12-05, art/benchmark-a-warrior @ e98b48a; generated from
		-- assets/char/warrior/armor_stormguard_v2/Set_StormguardV2_mounts.json, REV D3 format): 11 parts,
		-- 2,988 tris, black shells, cyan seams, red accent. Worn only while workspace "BenchmarkLook" is on
		-- (BenchmarkWorn below). Built at runtime from Build (no template file): AssetService
		-- CreateMeshPartAsync per piece from its MeshId. Pieces: the mesh ids inside the uploaded models,
		-- read by the PC operator with LoadAsset (12-05), Size and rig-space centre Position (hips at the
		-- origin, wearer's left = -X). Pauldrons symmetric, cape trimmed (ARI a422f8f, re-uploaded).
		-- Benchmark body for reference: WarriorBody mesh 125015290963585, size (3.2256, 5.5, 1.3701).
		-- Uploaded item models (LegendsOn, for reference): Belt 111066434570579, Boots 126315567478475,
		-- Bracers 126260731722998, Cape 124451701792819, Chest 75360645007082, Greaves 103132184399152,
		-- Pauldrons 86831201707595.
		StormguardV2 = {
			Items = {
				Belt = {
					{
						Model = "Belt",
						Bone = "LowerTorso",
					},
				},
				Boots = {
					{
						Model = "Boot_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Boot_R",
						Bone = "RightLowerLeg",
					},
				},
				Bracers = {
					{
						Model = "Bracer_L",
						Bone = "LeftLowerArm",
					},
					{
						Model = "Bracer_R",
						Bone = "RightLowerArm",
					},
				},
				Cape = {
					{
						Model = "Cape",
						Bone = "UpperTorso",
					},
				},
				Chest = {
					{
						Model = "Chest",
						Bone = "UpperTorso",
					},
				},
				Greaves = {
					{
						Model = "Greave_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Greave_R",
						Bone = "RightLowerLeg",
					},
				},
				Pauldrons = { -- (no CapPivot: the joint is the live arm Bone's head, so it scales with the rig)
					{
						Model = "Pauldron_L",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "LeftUpperArm",
							Scale = CAP_SCALE,
						},
					},
					{
						Model = "Pauldron_R",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "RightUpperArm",
							Scale = CAP_SCALE,
						},
					},
				},
			},
			Equip = { "Belt", "Boots", "Bracers", "Cape", "Chest", "Greaves", "Pauldrons" },
			RigOrigin = CFrame.identity, -- the warrior rig at rest, hips at the origin (mounts json "frame")
			Build = {
				ColorMap = "105357154172100", -- Set_StormguardV2_palette.png (shared palette)
				EmissiveMask = "113180262057439", -- Set_StormguardV2_emissive_mask.png (the cyan seams)
				EmissiveStrength = 3, -- 2-4 (README); tint white
				EmissiveTint = Color3.new(1, 1, 1),
				SurfaceTemplate = "StormguardV2",
				FallbackColor = Color3.fromRGB(20, 20, 24),
				BoneHeads = { -- Set_StormguardV2_mounts.json rig_bone_heads_roblox
					LowerTorso = Vector3.new(0, 0, 0),
					UpperTorso = Vector3.new(0, 0.66, 0),
					Head = Vector3.new(0, 1.815, 0),
					LeftUpperArm = Vector3.new(-0.7143, 1.54, 0),
					RightUpperArm = Vector3.new(0.7143, 1.54, 0),
					LeftLowerArm = Vector3.new(-1.1786, 0.66, 0.0357),
					RightLowerArm = Vector3.new(1.1786, 0.66, 0.0357),
					LeftLowerLeg = Vector3.new(-0.5357, -1.32, -0.0357),
					RightLowerLeg = Vector3.new(0.5357, -1.32, -0.0357),
					LeftFoot = Vector3.new(-0.5714, -2.53, 0.0357),
					RightFoot = Vector3.new(0.5714, -2.53, 0.0357),
				},
				ScaleTune = 1,
				Pieces = {
					Belt = {
						MeshId = "112488096502234",
						Size = Vector3.new(0.8725, 0.1833, 1.0872),
						Position = Vector3.new(-0.0004, 0.3299, -0.1255),
					},
					Boot_L = {
						MeshId = "101994767431207",
						Size = Vector3.new(1.0620, 0.8138, 1.3235),
						Position = Vector3.new(-0.8323, -2.4667, 0.0199),
						Scale = Vector3.new(0.85, 1, 0.75), -- DANA round 4: narrower, shorter toe, same height (soles stay)
					},
					Boot_R = {
						MeshId = "93274945861022",
						Size = Vector3.new(1.0620, 0.8138, 1.3235),
						Position = Vector3.new(0.8323, -2.4667, 0.0199),
						Scale = Vector3.new(0.85, 1, 0.75), -- DANA round 4: narrower, shorter toe, same height (soles stay)
					},
					Bracer_L = {
						MeshId = "111627318785786",
						Size = Vector3.new(0.7966, 0.6769, 0.9405),
						Position = Vector3.new(-1.2658, 0.1604, -0.0846),
					},
					Bracer_R = {
						MeshId = "91880686649272",
						Size = Vector3.new(0.8021, 0.6899, 0.9548),
						Position = Vector3.new(1.2631, 0.1669, -0.0774),
					},
					Cape = {
						MeshId = "73070843471958",
						Size = Vector3.new(1.1400, 2.5900, 0.2516),
						Position = Vector3.new(0, 0.2547, 0.9982),
					},
					Chest = {
						MeshId = "114341906016920",
						Size = Vector3.new(1.1003, 0.9353, 1.3880),
						Position = Vector3.new(0.0023, 1.1505, 0.0690),
					},
					Greave_L = {
						MeshId = "99956885989752",
						Size = Vector3.new(0.7077, 0.6465, 0.2655),
						Position = Vector3.new(-0.6436, -1.7606, -0.1956),
					},
					Greave_R = {
						MeshId = "96556425616722",
						Size = Vector3.new(0.7077, 0.6465, 0.2655),
						Position = Vector3.new(0.6436, -1.7606, -0.1956),
					},
					Pauldron_L = {
						MeshId = "73511104118648",
						Size = Vector3.new(0.9172, 1.0548, 1.5720),
						Position = Vector3.new(-1.2112, 1.4529, 0.1507),
						Scale = 0.9, -- DANA A5: -10%
					},
					Pauldron_R = {
						MeshId = "109390370439659",
						Size = Vector3.new(0.9172, 1.0550, 1.5720),
						Position = Vector3.new(1.2112, 1.4530, 0.1507),
						Scale = 1.15, -- DANA A5: +15%, the silhouette anchor
					},
				},
			},
		},
		-- Tank "ClaudeV2" (Benchmark A, ARI 12-05, art/tank-bench-a @ 90c7258; generated from
		-- assets/char/tank/armor_claude_v2/Set_ClaudeV2_mounts.json): 20 pieces + 16 gold trims (Legendary
		-- only, their own ClaudeV2_Full surface), void purple / cyan, graded by ArmorGradeConfig (look B).
		-- Positions: rig space, wearer's left = -X, front = -Z. Forearms re-uploaded (runes outside). Worn
		-- only while BenchmarkLook is on for the Tank (BenchmarkLookConfig.Classes.Tank). Body: TankBody
		-- mesh 82592758485936, size (3.9721, 5.75, 1.7441).
		ClaudeV2 = {
			Items = {
				Bracers = {
					{
						Model = "Forearm_L",
						Bone = "LeftLowerArm",
					},
					{
						Model = "Forearm_L_Gold",
						Bone = "LeftLowerArm",
					},
					{
						Model = "Forearm_R",
						Bone = "RightLowerArm",
					},
					{
						Model = "Forearm_R_Gold",
						Bone = "RightLowerArm",
					},
				},
				Boots = {
					{
						Model = "Boot_L",
						Bone = "LeftFoot",
					},
					{
						Model = "Boot_L_Gold",
						Bone = "LeftFoot",
					},
					{
						Model = "Boot_R",
						Bone = "RightFoot",
					},
					{
						Model = "Boot_R_Gold",
						Bone = "RightFoot",
					},
				},
				Chest = {
					{
						Model = "Chest",
						Bone = "UpperTorso",
					},
					{
						Model = "Chest_Gold",
						Bone = "UpperTorso",
					},
				},
				Knees = {
					{
						Model = "Knee_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Knee_L_Gold",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Knee_R",
						Bone = "RightLowerLeg",
					},
					{
						Model = "Knee_R_Gold",
						Bone = "RightLowerLeg",
					},
				},
				Shins = {
					{
						Model = "Shin_L",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Shin_L_Gold",
						Bone = "LeftLowerLeg",
					},
					{
						Model = "Shin_R",
						Bone = "RightLowerLeg",
					},
					{
						Model = "Shin_R_Gold",
						Bone = "RightLowerLeg",
					},
				},
				Thighs = {
					{
						Model = "Thigh_L",
						Bone = "LeftUpperLeg",
					},
					{
						Model = "Thigh_R",
						Bone = "RightUpperLeg",
					},
				},
				Hips = {
					{
						Model = "Hip_L",
						Bone = "LowerTorso",
					},
					{
						Model = "Hip_L_Gold",
						Bone = "LowerTorso",
					},
					{
						Model = "Hip_R",
						Bone = "LowerTorso",
					},
					{
						Model = "Hip_R_Gold",
						Bone = "LowerTorso",
					},
				},
				Pauldrons = {
					{
						Model = "Shoulder_L",
						Bone = "LeftUpperArm",
					},
					{
						Model = "Shoulder_L_Gold",
						Bone = "LeftUpperArm",
					},
					{
						Model = "Shoulder_R",
						Bone = "RightUpperArm",
					},
					{
						Model = "Shoulder_R_Gold",
						Bone = "RightUpperArm",
					},
				},
				ShoulderCaps = {
					{
						Model = "ShoulderCap_L",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "LeftUpperArm",
							Scale = CAP_SCALE,
						},
					},
					{
						Model = "ShoulderCap_L_Gold",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "LeftUpperArm",
							Scale = CAP_SCALE,
						},
					},
					{
						Model = "ShoulderCap_R",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "RightUpperArm",
							Scale = CAP_SCALE,
						},
					},
					{
						Model = "ShoulderCap_R_Gold",
						Bone = "UpperTorso",
						Follow = {
							Torso = "UpperTorso",
							Arm = "RightUpperArm",
							Scale = CAP_SCALE,
						},
					},
				},
				Back = {
					{
						Model = "Back",
						Bone = "UpperTorso",
					},
					{
						Model = "Back_Gold",
						Bone = "UpperTorso",
					},
				},
				Helmet = {
					{
						Model = "Helmet",
						Bone = "Head",
					},
				},
				Cloak = {
					{
						Model = "Cloak",
						Bone = "UpperTorso",
					},
				},
			},
			Equip = {
				"Bracers",
				"Boots",
				"Chest",
				"Knees",
				"Shins",
				"Thighs",
				"Hips",
				"Pauldrons",
				"ShoulderCaps",
				"Back",
				"Helmet",
				"Cloak",
			},
			RigOrigin = CFrame.identity, -- the tank benchA rig at rest, hips at the origin (mounts json "frame")
			-- look B groups (DANA grades-visual-ladder 7; ArmorGradeConfig): a piece in no group = Epic
			Grades = {
				Uncommon = { "Forearm_L", "Forearm_R", "Boot_L", "Boot_R" },
				Rare = { "Chest", "Knee_L", "Knee_R", "Shin_L", "Shin_R" },
				Epic = {
					"Shoulder_L",
					"Shoulder_R",
					"ShoulderCap_L",
					"ShoulderCap_R",
					"Thigh_L",
					"Thigh_R",
					"Hip_L",
					"Hip_R",
					"Back",
				},
				Legendary = {
					"Helmet",
					"Cloak", -- + the gold trims (solid, over their piece)
					"Back_Gold",
					"Boot_L_Gold",
					"Boot_R_Gold",
					"Chest_Gold",
					"Forearm_L_Gold",
					"Forearm_R_Gold",
					"Hip_L_Gold",
					"Hip_R_Gold",
					"Knee_L_Gold",
					"Knee_R_Gold",
					"Shin_L_Gold",
					"Shin_R_Gold",
					"Shoulder_L_Gold",
					"Shoulder_R_Gold",
					"ShoulderCap_L_Gold",
					"ShoulderCap_R_Gold",
				},
			},
			Build = {
				ColorMap = "110747252430101", -- Set_ClaudeV2_palette.png
				EmissiveMask = "95341626802385", -- Set_ClaudeV2_emissive_mask.png
				EmissiveStrength = 3, -- the ClaudeV2 Surfaces template; grades scale it (0 / 0.5 / 1)
				EmissiveTint = Color3.new(1, 1, 1),
				SurfaceTemplate = "ClaudeV2",
				FallbackColor = Color3.fromRGB(20, 18, 28),
				BoneHeads = { -- Set_ClaudeV2_mounts.json BoneHeads
					LowerTorso = Vector3.new(0.0000, 0.0000, 0.0000),
					UpperTorso = Vector3.new(0.0000, 0.9200, 0.0000),
					Head = Vector3.new(0.0000, 2.1275, 0.0000),
					LeftUpperArm = Vector3.new(-1.0357, 1.8400, 0.0000),
					LeftLowerArm = Vector3.new(-1.6071, 0.7475, 0.0357),
					LeftHand = Vector3.new(-1.7500, -0.1150, 0.0000),
					RightUpperArm = Vector3.new(1.0357, 1.8400, 0.0000),
					RightLowerArm = Vector3.new(1.6071, 0.7475, 0.0357),
					RightHand = Vector3.new(1.7500, -0.1150, 0.0000),
					LeftUpperLeg = Vector3.new(-0.6071, 0.0000, 0.0000),
					LeftLowerLeg = Vector3.new(-0.8571, -1.1500, -0.0357),
					LeftFoot = Vector3.new(-0.9286, -2.3288, 0.0357),
					RightUpperLeg = Vector3.new(0.6071, 0.0000, 0.0000),
					RightLowerLeg = Vector3.new(0.8571, -1.1500, -0.0357),
					RightFoot = Vector3.new(0.9286, -2.3288, 0.0357),
				},
				ScaleTune = 1,
				Pieces = {
					Forearm_L = {
						MeshId = "116383086588344",
						Size = Vector3.new(1.3187, 0.9251, 1.3778),
						Position = Vector3.new(-1.6924, 0.3588, 0.1226),
					},
					Forearm_L_Gold = {
						MeshId = "91269873300108",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.3374, 0.9380, 1.3987),
						Position = Vector3.new(-1.6925, 0.3598, 0.1217),
					},
					Forearm_R = {
						MeshId = "97280591006023",
						Size = Vector3.new(1.3682, 0.9257, 1.3661),
						Position = Vector3.new(1.6791, 0.3566, 0.1274),
					},
					Forearm_R_Gold = {
						MeshId = "139634968603357",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.3887, 0.9286, 1.3877),
						Position = Vector3.new(1.6777, 0.3649, 0.1265),
					},
					Boot_L = {
						MeshId = "111426635197835",
						Size = Vector3.new(1.0213, 0.4026, 2.3174),
						Position = Vector3.new(-1.0381, -2.4387, 0.0229),
					},
					Boot_L_Gold = {
						MeshId = "71419442203271",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.0410, 0.3918, 2.3359),
						Position = Vector3.new(-1.0381, -2.4506, 0.0236),
					},
					Boot_R = {
						MeshId = "126077140305571",
						Size = Vector3.new(1.0213, 0.4026, 2.3174),
						Position = Vector3.new(1.0381, -2.4387, 0.0229),
					},
					Boot_R_Gold = {
						MeshId = "103843454199401",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.0410, 0.3918, 2.3359),
						Position = Vector3.new(1.0381, -2.4506, 0.0236),
					},
					Chest = {
						MeshId = "78243906522199",
						Size = Vector3.new(2.2756, 1.7619, 1.7525),
						Position = Vector3.new(-0.0046, 1.1720, -0.0761),
					},
					Chest_Gold = {
						MeshId = "136613718764793",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(2.2740, 1.7818, 1.6731),
						Position = Vector3.new(0.0009, 1.1723, -0.0245),
					},
					Knee_L = {
						MeshId = "78650443053844",
						Size = Vector3.new(1.1553, 0.5658, 0.6563),
						Position = Vector3.new(-1.0043, -1.0337, -0.1966),
					},
					Knee_L_Gold = {
						MeshId = "92270410613905",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.1775, 0.5841, 0.6299),
						Position = Vector3.new(-1.0049, -1.0331, -0.1824),
					},
					Knee_R = {
						MeshId = "96934348380463",
						Size = Vector3.new(1.1559, 0.5658, 0.6563),
						Position = Vector3.new(1.0040, -1.0337, -0.1966),
					},
					Knee_R_Gold = {
						MeshId = "128367653207868",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.1754, 0.5842, 0.6299),
						Position = Vector3.new(1.0060, -1.0330, -0.1823),
					},
					Shin_L = {
						MeshId = "129933356622693",
						Size = Vector3.new(1.0406, 0.7996, 1.1177),
						Position = Vector3.new(-0.8970, -2.0160, 0.1675),
					},
					Shin_L_Gold = {
						MeshId = "97644129441457",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.0321, 0.7044, 1.1134),
						Position = Vector3.new(-0.8819, -1.9600, 0.1809),
					},
					Shin_R = {
						MeshId = "85592641367268",
						Size = Vector3.new(1.0320, 0.8049, 1.1096),
						Position = Vector3.new(0.9043, -2.0167, 0.1635),
					},
					Shin_R_Gold = {
						MeshId = "122569316119031",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.0321, 0.6921, 1.1052),
						Position = Vector3.new(0.8936, -1.9488, 0.1767),
					},
					Thigh_L = {
						MeshId = "124320336176857",
						Size = Vector3.new(0.9711, 0.9126, 1.1036),
						Position = Vector3.new(-0.8708, -0.4250, -0.1489),
					},
					Thigh_R = {
						MeshId = "83235249194539",
						Size = Vector3.new(0.9897, 0.8939, 1.1051),
						Position = Vector3.new(0.8543, -0.4103, -0.1497),
					},
					Hip_L = {
						MeshId = "72060937753089",
						Size = Vector3.new(0.9259, 0.5963, 0.9559),
						Position = Vector3.new(-0.5855, 0.2255, -0.2662),
					},
					Hip_L_Gold = {
						MeshId = "125618287879228",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(0.9358, 0.6158, 0.9688),
						Position = Vector3.new(-0.5919, 0.2244, -0.2708),
					},
					Hip_R = {
						MeshId = "133479217347665",
						Size = Vector3.new(0.9209, 0.5963, 0.9613),
						Position = Vector3.new(0.5835, 0.2255, -0.2687),
					},
					Hip_R_Gold = {
						MeshId = "129630032397016",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(0.9291, 0.6153, 0.9657),
						Position = Vector3.new(0.5908, 0.2248, -0.2693),
					},
					Shoulder_L = {
						MeshId = "94500059894023",
						Size = Vector3.new(1.4684, 1.8567, 1.8098),
						Position = Vector3.new(-1.2605, 1.4555, 0.1819),
					},
					Shoulder_L_Gold = {
						MeshId = "84056700418919",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(0.9210, 0.5256, 1.0128),
						Position = Vector3.new(-1.5128, 0.8761, 0.3015),
					},
					Shoulder_R = {
						MeshId = "93741165442947",
						Size = Vector3.new(1.4452, 1.8503, 1.7421),
						Position = Vector3.new(1.2665, 1.4533, 0.1732),
					},
					Shoulder_R_Gold = {
						MeshId = "84070064138194",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(0.8968, 0.5369, 0.9581),
						Position = Vector3.new(1.5229, 0.8647, 0.3120),
					},
					ShoulderCap_L = {
						MeshId = "134904403559908",
						Size = Vector3.new(1.2571, 0.7851, 1.7816),
						Position = Vector3.new(-1.1610, 2.0288, 0.1760),
					},
					ShoulderCap_L_Gold = {
						MeshId = "135694200656710",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.2756, 0.8027, 1.8051),
						Position = Vector3.new(-1.1631, 2.0316, 0.1760),
					},
					ShoulderCap_R = {
						MeshId = "78186163291081",
						Size = Vector3.new(1.2249, 0.7658, 1.7228),
						Position = Vector3.new(1.1616, 2.0293, 0.1763),
					},
					ShoulderCap_R_Gold = {
						MeshId = "116583224947176",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.2434, 0.7834, 1.7464),
						Position = Vector3.new(1.1638, 2.0321, 0.1763),
					},
					Back = {
						MeshId = "112627604998729",
						Size = Vector3.new(2.0692, 1.3641, 0.8658),
						Position = Vector3.new(-0.0012, 1.2736, 0.8329),
					},
					Back_Gold = {
						MeshId = "71753481518015",
						Surface = "ClaudeV2_Full", -- gold trims: always the gold palette
						Size = Vector3.new(1.5548, 0.8113, 0.4313),
						Position = Vector3.new(-0.0009, 1.4718, 1.0411),
					},
					Helmet = {
						MeshId = "112430592255961",
						Size = Vector3.new(0.8515, 0.7346, 0.9150),
						Position = Vector3.new(0.0000, 2.6939, 0.0037),
					},
					Cloak = {
						MeshId = "89463488917545",
						Size = Vector3.new(1.8684, 2.4806, 0.4057),
						Position = Vector3.new(0.0000, 0.6653, 1.2092),
					},
				},
			},
		},
	} :: { [string]: ArmorSet },
}

return ArmorSetConfig

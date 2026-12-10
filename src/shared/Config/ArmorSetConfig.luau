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
	-- Place pieces from the Bones' bind pose (pose-proof; the hands and helm need it). Default off.
	BindRelative: boolean?,
	-- Scale: an extra size multiplier on that piece only, about its centre: a number (all axes) or a
	-- Vector3 (per axis). Default 1 (DANA A5 silhouette anchor; round 3: narrower boots).
	-- Surface: this piece's own SurfaceAppearance template (overrides SurfaceTemplate; atlas sets).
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
}

local CAP_SCALE = Vector3.new(0.30, 0.40, 0.85)

local ArmorSetConfig = {
	-- Per kit: the set worn, or nil (off).
	Worn = {
		-- Tank overhaul (Orel 12-09): the new Voidwarden set; "Claude" (Orel 18.11) stays in Sets, unused.
		Tank = "Voidwarden" :: string?,
		-- ON (Orel 12-04: "why isn't the Warrior wearing his set?"); missing templates = no armour, one note
		Warrior = "Stormguard" :: string?,
	} :: { [string]: string? },
	-- While workspace "BenchmarkLook" is on (BenchmarkLookConfig, live A/B): these replace Worn.
	BenchmarkWorn = {
		-- Warrior AAA overhaul (12-10): the Stormforged set; correction pass v4 = "Stormforged4"
		-- (rollback = "Stormforged", then "StormguardV2")
		Warrior = "Stormforged6", -- V6 master production (12-10); rollback "Stormforged5", then "Stormforged4"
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
		-- Warrior "Stormforged" (Warrior AAA overhaul, Phase 1, 12-10; blender-3d-modeler build, art/warrior-aaa;
		-- generated from assets/char/warrior/armor_stormforged/WAR_Stormforged_mounts.json). 14 rigid pieces,
		-- 17,286 tris, three baked atlases (A torso + pauldrons, B limbs, C the Greatsword) as per-piece
		-- SurfaceAppearance templates StormforgedA/B. Worn under the benchmark look (BenchmarkWorn) on the
		-- trimmed body SwordFighterRigStormforged (ModelSwapConfig.BenchmarkRigs). Rollback: BenchmarkWorn.Warrior
		-- back to "StormguardV2" and the BenchmarkRigs entry back to SwordFighterRigBenchA.
		Stormforged = {
			Items = {
				Torso = {
					{
						Model = "UpperTorso",
						Bone = "UpperTorso",
					},
					{
						Model = "LowerTorso",
						Bone = "LowerTorso",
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
				Rerebraces = {
					{
						Model = "Rerebrace_L",
						Bone = "LeftUpperArm",
					},
					{
						Model = "Rerebrace_R",
						Bone = "RightUpperArm",
					},
				},
				Vambraces = {
					{
						Model = "Vambrace_L",
						Bone = "LeftLowerArm",
					},
					{
						Model = "Vambrace_R",
						Bone = "RightLowerArm",
					},
				},
				Cuisses = {
					{
						Model = "Cuisse_L",
						Bone = "LeftUpperLeg",
					},
					{
						Model = "Cuisse_R",
						Bone = "RightUpperLeg",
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
				Sabatons = {
					{
						Model = "Sabaton_L",
						Bone = "LeftFoot",
					},
					{
						Model = "Sabaton_R",
						Bone = "RightFoot",
					},
				},
			},
			Equip = { "Torso", "Pauldrons", "Rerebraces", "Vambraces", "Cuisses", "Greaves", "Sabatons" },
			RigOrigin = CFrame.identity, -- hips at the origin (mounts json "frame")
			Build = {
				ColorMap = "", -- per-piece Surface templates below
				EmissiveMask = "",
				EmissiveStrength = 3,
				EmissiveTint = Color3.new(1, 1, 1),
				SurfaceTemplate = "StormforgedB",
				FallbackColor = Color3.fromRGB(40, 44, 52),
				BoneHeads = { -- mounts json rig_bone_heads_roblox
					LowerTorso = Vector3.new(0.0000, 0.0000, 0.0000),
					UpperTorso = Vector3.new(0.0000, 0.6600, 0.0000),
					Head = Vector3.new(0.0000, 1.8150, 0.0000),
					LeftUpperArm = Vector3.new(-0.7143, 1.5400, 0.0000),
					LeftLowerArm = Vector3.new(-1.1786, 0.6600, 0.0357),
					LeftHand = Vector3.new(-1.3929, -0.1100, 0.0000),
					RightUpperArm = Vector3.new(0.7143, 1.5400, 0.0000),
					RightLowerArm = Vector3.new(1.1786, 0.6600, 0.0357),
					RightHand = Vector3.new(1.3929, -0.1100, 0.0000),
					LeftUpperLeg = Vector3.new(-0.3571, 0.0000, 0.0000),
					LeftLowerLeg = Vector3.new(-0.5357, -1.3200, -0.0357),
					LeftFoot = Vector3.new(-0.5714, -2.5300, 0.0357),
					RightUpperLeg = Vector3.new(0.3571, 0.0000, 0.0000),
					RightLowerLeg = Vector3.new(0.5357, -1.3200, -0.0357),
					RightFoot = Vector3.new(0.5714, -2.5300, 0.0357),
				},
				ScaleTune = 1,
				Pieces = {
					Cuisse_L = {
						MeshId = "110397087702123",
						Size = Vector3.new(0.9387, 0.7564, 0.9199),
						Position = Vector3.new(-0.5026, -0.7851, -0.0792),
						Surface = "StormforgedB",
					},
					Cuisse_R = {
						MeshId = "87362147231426",
						Size = Vector3.new(0.9387, 0.7564, 0.9199),
						Position = Vector3.new(0.5026, -0.7851, -0.0792),
						Surface = "StormforgedB",
					},
					Greave_L = {
						MeshId = "127721818480324",
						Size = Vector3.new(0.8803, 1.3245, 0.9358),
						Position = Vector3.new(-0.6545, -1.7822, 0.0156),
						Surface = "StormforgedB",
					},
					Greave_R = {
						MeshId = "133267040332487",
						Size = Vector3.new(0.8803, 1.3245, 0.9358),
						Position = Vector3.new(0.6545, -1.7822, 0.0156),
						Surface = "StormforgedB",
					},
					LowerTorso = {
						MeshId = "104811571281455",
						Size = Vector3.new(1.7769, 1.6742, 1.2206),
						Position = Vector3.new(0.0000, -0.3407, -0.0538),
						Surface = "StormforgedA",
					},
					Pauldron_L = {
						MeshId = "99339976688549",
						Size = Vector3.new(0.8272, 1.2126, 0.9542),
						Position = Vector3.new(-0.8377, 1.7143, 0.1255),
						Surface = "StormforgedA",
					},
					Pauldron_R = {
						MeshId = "102193111424168",
						Size = Vector3.new(0.9470, 1.5494, 1.1987),
						Position = Vector3.new(0.9150, 1.7639, 0.1618),
						Surface = "StormforgedA",
					},
					Rerebrace_L = {
						MeshId = "98858271851650",
						Size = Vector3.new(0.8502, 0.4933, 0.7452),
						Position = Vector3.new(-0.9514, 1.0001, 0.0760),
						Surface = "StormforgedB",
					},
					Rerebrace_R = {
						MeshId = "90458567052942",
						Size = Vector3.new(0.8697, 0.4759, 0.7789),
						Position = Vector3.new(0.9612, 0.9919, 0.0928),
						Surface = "StormforgedB",
					},
					Sabaton_L = {
						MeshId = "129033027517430",
						Size = Vector3.new(0.8293, 0.5017, 1.2037),
						Position = Vector3.new(-0.8209, -2.6092, -0.0235),
						Surface = "StormforgedB",
					},
					Sabaton_R = {
						MeshId = "112476793860981",
						Size = Vector3.new(0.8293, 0.5017, 1.2037),
						Position = Vector3.new(0.8209, -2.6092, -0.0235),
						Surface = "StormforgedB",
					},
					UpperTorso = {
						MeshId = "91462492184466",
						Size = Vector3.new(1.9762, 3.5848, 1.5288),
						Position = Vector3.new(0.0295, 0.3341, 0.0478),
						Surface = "StormforgedA",
					},
					Vambrace_L = {
						MeshId = "111691976705320",
						Size = Vector3.new(0.7809, 1.0148, 0.8134),
						Position = Vector3.new(-1.2497, 0.3992, -0.0787),
						Surface = "StormforgedB",
					},
					Vambrace_R = {
						MeshId = "129917069119286",
						Size = Vector3.new(0.7809, 1.0148, 0.8134),
						Position = Vector3.new(1.2497, 0.3992, -0.0787),
						Surface = "StormforgedB",
					},
				},
			},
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
		-- Tank "Voidwarden" (Tank overhaul, Orel 12-09): a full new set to the StormguardV2 standard, built on
		-- the Tank's own rig (assets/char/tank/char_tank_rig.fbx) by art/char/tank/armor_voidwarden/
		-- build_armor_tank_v3.py: closed conformed shells (0% poke at rest), bevelled worn edges, PBR palette
		-- (black lacquer shell, gunmetal, bright rims, a void crystal core, thin purple glow seams on the
		-- emissive mask), violet metal bands. 20 parts, 6,490 tris (v2 12-09: rounder pauldrons, thigh cuisses). Replaces the "Claude" set (Plastic, one colour map).
		-- Rig space = TankRig's bones in Studio, 1:1 with Blender (measured 12-09: UpperTorso 0.92, the
		-- arms at +-1.0357, 1.84). Mesh ids / sizes / positions read with LoadAsset from the uploaded item
		-- models (LegendsOn, v2): Back 138995213928813, Belt 133828037090366, Boots 130089419729537, Bracers
		-- 130113491990364, Chest 100681466059712, Cuisses 138503532994827, Faulds 74633746828598, Gorget
		-- 131258007027205, Greaves 111416230042195, Knees 84046054184083, Pauldrons 130319393314956, Tassets
		-- 128019600062566 (Roblox kept the mesh ids of unchanged pieces).
		Voidwarden = {
			Items = {
				Back = { { Model = "Back", Bone = "UpperTorso" } },
				Belt = { { Model = "Belt", Bone = "LowerTorso" } },
				Boots = {
					{ Model = "Boot_L", Bone = "LeftLowerLeg" },
					{ Model = "Boot_R", Bone = "RightLowerLeg" },
				},
				Bracers = {
					{ Model = "Bracer_L", Bone = "LeftLowerArm" },
					{ Model = "Bracer_R", Bone = "RightLowerArm" },
				},
				Chest = {
					{ Model = "Chest", Bone = "UpperTorso" },
					{ Model = "Core", Bone = "UpperTorso" },
				},
				Cuisses = {
					{ Model = "Cuisse_L", Bone = "LeftUpperLeg" },
					{ Model = "Cuisse_R", Bone = "RightUpperLeg" },
				},
				Faulds = { { Model = "Faulds", Bone = "LowerTorso" } },
				Gorget = { { Model = "Gorget", Bone = "UpperTorso" } },
				Greaves = {
					{ Model = "Greave_L", Bone = "LeftLowerLeg" },
					{ Model = "Greave_R", Bone = "RightLowerLeg" },
				},
				Knees = {
					{ Model = "Knee_L", Bone = "LeftLowerLeg" },
					{ Model = "Knee_R", Bone = "RightLowerLeg" },
				},
				Pauldrons = {
					{
						Model = "Pauldron_L",
						Bone = "UpperTorso",
						Follow = { Torso = "UpperTorso", Arm = "LeftUpperArm", Scale = CAP_SCALE },
					},
					{
						Model = "Pauldron_R",
						Bone = "UpperTorso",
						Follow = { Torso = "UpperTorso", Arm = "RightUpperArm", Scale = CAP_SCALE },
					},
				},
				Tassets = {
					{ Model = "Tasset_L", Bone = "LeftUpperLeg" },
					{ Model = "Tasset_R", Bone = "RightUpperLeg" },
				},
			},
			Equip = {
				"Back",
				"Belt",
				"Boots",
				"Bracers",
				"Chest",
				"Cuisses",
				"Faulds",
				"Gorget",
				"Greaves",
				"Knees",
				"Pauldrons",
				"Tassets",
			},
			RigOrigin = CFrame.identity, -- the tank rig at rest, hips at the origin
			Build = {
				ColorMap = "110282518257792", -- Set_Voidwarden_palette.png
				EmissiveMask = "103576668307646", -- Set_Voidwarden_emissive_mask.png (the purple seams)
				EmissiveStrength = 2,
				EmissiveTint = Color3.new(1, 1, 1),
				SurfaceTemplate = "Voidwarden", -- + metalness 93808272405184, roughness 90951465457365
				FallbackColor = Color3.fromRGB(16, 15, 20),
				BoneHeads = { -- TankRig in Studio (= Set_Voidwarden_mounts.json rig_bone_heads_roblox)
					LowerTorso = Vector3.new(0, 0, 0),
					UpperTorso = Vector3.new(0, 0.92, 0),
					LeftLowerArm = Vector3.new(-1.6071, 0.7475, 0.0357),
					RightLowerArm = Vector3.new(1.6071, 0.7475, 0.0357),
					LeftUpperLeg = Vector3.new(-0.6071, 0, 0),
					RightUpperLeg = Vector3.new(0.6071, 0, 0),
					LeftLowerLeg = Vector3.new(-0.8571, -1.15, -0.0357),
					RightLowerLeg = Vector3.new(0.8571, -1.15, -0.0357),
				},
				ScaleTune = 1,
				Pieces = {
					Back = {
						MeshId = "105964687719335",
						Size = Vector3.new(1.5504, 1.2505, 1.0506),
						Position = Vector3.new(0, 1.4392, 0.6001),
					},
					Belt = {
						MeshId = "91670504572390",
						Size = Vector3.new(1.5025, 0.3771, 1.5169),
						Position = Vector3.new(-0.002, 0.5798, -0.0976),
					},
					Boot_L = {
						MeshId = "128633075915120",
						Size = Vector3.new(1.0116, 0.51, 1.2892),
						Position = Vector3.new(-0.9421, -2.121, 0.1196),
					},
					Boot_R = {
						MeshId = "74853485691432",
						Size = Vector3.new(1.0116, 0.51, 1.2892),
						Position = Vector3.new(0.9421, -2.121, 0.1196),
					},
					Bracer_L = {
						MeshId = "111350784235512",
						Size = Vector3.new(0.9809, 0.6532, 1.002),
						Position = Vector3.new(-1.7069, 0.161, 0.2283),
					},
					Bracer_R = {
						MeshId = "92666737532464",
						Size = Vector3.new(0.9809, 0.6532, 1.002),
						Position = Vector3.new(1.7069, 0.161, 0.2283),
					},
					Chest = {
						MeshId = "96195242759343",
						Size = Vector3.new(1.6686, 1.32, 1.0026),
						Position = Vector3.new(0, 1.4376, -0.2878),
					},
					Core = {
						MeshId = "87018796191155",
						Size = Vector3.new(0.256, 0.432, 0.22),
						Position = Vector3.new(0, 1.4504, -0.8614),
					},
					Cuisse_L = {
						MeshId = "105036003001219",
						Size = Vector3.new(1.3857, 0.8772, 1.4319),
						Position = Vector3.new(-0.4694, -0.6816, -0.1238),
					},
					Cuisse_R = {
						MeshId = "81104218760840",
						Size = Vector3.new(1.1869, 0.8772, 1.3442),
						Position = Vector3.new(0.6121, -0.6815, -0.1216),
					},
					Faulds = {
						MeshId = "80808026335819",
						Size = Vector3.new(1.8469, 0.299, 0.5362),
						Position = Vector3.new(0, 0.2062, -0.6942),
					},
					Gorget = {
						MeshId = "101587935131860",
						Size = Vector3.new(1.2447, 0.1989, 1.5507),
						Position = Vector3.new(0.001, 2.1333, 0.1949),
					},
					Greave_L = {
						MeshId = "107279193960223",
						Size = Vector3.new(1.2171, 0.6189, 1.2368),
						Position = Vector3.new(-0.7601, -1.6466, 0.1634),
					},
					Greave_R = {
						MeshId = "127447745413767",
						Size = Vector3.new(1.2171, 0.6189, 1.2368),
						Position = Vector3.new(0.7601, -1.6466, 0.1634),
					},
					Knee_L = {
						MeshId = "73444458357267",
						Size = Vector3.new(1.0945, 0.3264, 0.4817),
						Position = Vector3.new(-0.718, -1.254, -0.4318),
					},
					Knee_R = {
						MeshId = "97199337970480",
						Size = Vector3.new(1.0945, 0.3264, 0.4817),
						Position = Vector3.new(0.718, -1.254, -0.4318),
					},
					Pauldron_L = {
						MeshId = "73472578317393",
						Size = Vector3.new(1.1123, 0.745, 1.9549),
						Position = Vector3.new(-1.605, 1.9655, 0.3985),
					},
					Pauldron_R = {
						MeshId = "109715739449858",
						Size = Vector3.new(1.1084, 0.7469, 1.9619),
						Position = Vector3.new(1.6031, 1.9685, 0.3957),
					},
					Tasset_L = {
						MeshId = "100520404052450",
						Size = Vector3.new(1.2122, 0.8017, 1.181),
						Position = Vector3.new(-0.5961, -0.3073, -0.3371),
					},
					Tasset_R = {
						MeshId = "74117871624941",
						Size = Vector3.new(1.0953, 0.7637, 1.1385),
						Position = Vector3.new(0.6545, -0.2883, -0.3159),
					},
				},
			},
		},
	} :: { [string]: ArmorSet },
}

-- Warrior AAA correction pass (v4, 12-10): "Stormforged4" = the Stormforged set rebuilt game-ready with the
-- blender-3d-modeler workflow: full bevels kept and weighted custom normals (smooth hard-surface plates instead of the
-- flat-shaded decimated v3 lows), new bakes with worn steel edges (atlases WAR4_A / WAR4_B, Surfaces Stormforged4A/B).
-- Same items, bones and mounts as Stormforged; only the pieces' MeshId / Size / Position / Surface change. Source:
-- creative-work/warrior-aaa/3d-v4/export/WAR4_Stormforged_mounts.json. Rollback: BenchmarkWorn.Warrior = "Stormforged".
local V4_PIECES = {
	Cuisse_L = {
		MeshId = "96268475158901",
		Size = Vector3.new(0.9387, 0.7564, 0.9199),
		Position = Vector3.new(-0.5026, -0.7851, -0.0792),
		Surface = "Stormforged4B",
	},
	Cuisse_R = {
		MeshId = "104794194899837",
		Size = Vector3.new(0.9387, 0.7564, 0.9199),
		Position = Vector3.new(0.5026, -0.7851, -0.0792),
		Surface = "Stormforged4B",
	},
	Greave_L = {
		MeshId = "73023142024272",
		Size = Vector3.new(0.8820, 1.3257, 0.9358),
		Position = Vector3.new(-0.6552, -1.7824, 0.0156),
		Surface = "Stormforged4B",
	},
	Greave_R = {
		MeshId = "84444822541538",
		Size = Vector3.new(0.8820, 1.3257, 0.9358),
		Position = Vector3.new(0.6552, -1.7824, 0.0156),
		Surface = "Stormforged4B",
	},
	LowerTorso = {
		MeshId = "76303890231550",
		Size = Vector3.new(1.7770, 1.6750, 1.2206),
		Position = Vector3.new(-0.0000, -0.3412, -0.0538),
		Surface = "Stormforged4A",
	},
	Pauldron_L = {
		MeshId = "107002053784064",
		Size = Vector3.new(0.8272, 1.2142, 0.9542),
		Position = Vector3.new(-0.8377, 1.7151, 0.1255),
		Surface = "Stormforged4A",
	},
	Pauldron_R = {
		MeshId = "87543799723497",
		Size = Vector3.new(0.9473, 1.5522, 1.1987),
		Position = Vector3.new(0.9151, 1.7641, 0.1618),
		Surface = "Stormforged4A",
	},
	Rerebrace_L = {
		MeshId = "134276277788101",
		Size = Vector3.new(0.8502, 0.4933, 0.7452),
		Position = Vector3.new(-0.9514, 1.0001, 0.0760),
		Surface = "Stormforged4B",
	},
	Rerebrace_R = {
		MeshId = "111180288554386",
		Size = Vector3.new(0.8697, 0.4759, 0.7789),
		Position = Vector3.new(0.9612, 0.9919, 0.0928),
		Surface = "Stormforged4B",
	},
	Sabaton_L = {
		MeshId = "102665941730167",
		Size = Vector3.new(0.8308, 0.5023, 1.2037),
		Position = Vector3.new(-0.8216, -2.6089, -0.0235),
		Surface = "Stormforged4B",
	},
	Sabaton_R = {
		MeshId = "133892805340949",
		Size = Vector3.new(0.8308, 0.5023, 1.2037),
		Position = Vector3.new(0.8216, -2.6089, -0.0235),
		Surface = "Stormforged4B",
	},
	UpperTorso = {
		MeshId = "139027912999791",
		Size = Vector3.new(1.9758, 3.5871, 1.5291),
		Position = Vector3.new(0.0297, 0.3337, 0.0479),
		Surface = "Stormforged4A",
	},
	Vambrace_L = {
		MeshId = "137829442133378",
		Size = Vector3.new(0.7809, 1.0148, 0.8134),
		Position = Vector3.new(-1.2498, 0.3992, -0.0787),
		Surface = "Stormforged4B",
	},
	Vambrace_R = {
		MeshId = "123842065004336",
		Size = Vector3.new(0.7809, 1.0148, 0.8134),
		Position = Vector3.new(1.2498, 0.3992, -0.0787),
		Surface = "Stormforged4B",
	}, -- v4 additions (12-10, blender-3d-modeler): a closed great-helm and two plated gauntlets (atlas WAR4_D)
	Helm = {
		MeshId = "119545808033264",
		Size = Vector3.new(0.9780, 0.9744, 1.1141),
		Position = Vector3.new(-0.0000, 2.3485, -0.0037),
		Surface = "Stormforged4D",
	},
	Gauntlet_L = {
		MeshId = "128135194086777",
		Size = Vector3.new(0.6782, 0.5390, 0.6782),
		Position = Vector3.new(-1.3839, -0.2991, -0.2605),
		Surface = "Stormforged4D",
	},
	Gauntlet_R = {
		MeshId = "88314241304057",
		Size = Vector3.new(0.6782, 0.5390, 0.6782),
		Position = Vector3.new(1.3839, -0.2991, -0.2605),
		Surface = "Stormforged4D",
	},
}
do
	local function deep(t: any): any
		if type(t) ~= "table" then
			return t
		end
		local c = {}
		for k, v in t do
			c[k] = deep(v)
		end
		return c
	end
	local base = ArmorSetConfig.Sets.Stormforged
	local set = deep(base)
	local build = set.Build :: any
	build.SurfaceTemplate = "Stormforged4B"
	build.BindRelative = true
	for name, piece in V4_PIECES do
		build.Pieces[name] = piece
	end
	set.Items.Helm = { { Model = "Helm", Bone = "Head" } }
	set.Items.Gauntlets = { { Model = "Gauntlet_L", Bone = "LeftHand" }, { Model = "Gauntlet_R", Bone = "RightHand" } }
	table.insert(set.Equip, "Helm")
	table.insert(set.Equip, "Gauntlets")
	ArmorSetConfig.Sets.Stormforged4 = set
end

-- Warrior v5 complete character redesign (12-10, Orel's concept board; blender-3d-modeler): helmet removed for a
-- visible mature hero head with dark hair ("Head", on the Head bone; the old body head is cut out by the
-- WarriorUndersuit5 alpha), a layered chevron cuirass with an indigo collar, bigger 3-lame pauldrons, belt + buckle +
-- indigo tabard, new limb plates with elbow and knee cops, and a short torn indigo battle cape ("Cape", rigid on
-- UpperTorso). Atlases WAR5_A..D (Surfaces Stormforged5A..D, with normal maps, emissive 1.2 instead of 3).
-- Source: assets/char/warrior/armor_stormforged5/WAR5_Stormforged5_mounts.json. Same bones and rig as v4; no
-- gameplay numbers. Rollback: BenchmarkWorn.Warrior = "Stormforged4" (and HeroSurfaceConfig Template "WarriorUndersuit").
local V5_PIECES = {
	Cape = {
		MeshId = "126717970773580", -- v2: shorter flared cape (rig-animator clip pass)
		Size = Vector3.new(1.4656, 2.6600, 0.9534),
		Position = Vector3.new(-0.0018, 0.7700, 0.9585),
		Surface = "Stormforged5A",
	},
	Cuisse_L = {
		MeshId = "116376827243880",
		Size = Vector3.new(0.9975, 1.0033, 1.2287),
		Position = Vector3.new(-0.5597, -0.6893, -0.0886),
		Surface = "Stormforged5B",
	},
	Cuisse_R = {
		MeshId = "79809033898729",
		Size = Vector3.new(0.9975, 1.0033, 1.2287),
		Position = Vector3.new(0.5597, -0.6893, -0.0886),
		Surface = "Stormforged5B",
	},
	Gauntlet_L = {
		MeshId = "130668591296907",
		Size = Vector3.new(0.7051, 0.5407, 0.6782),
		Position = Vector3.new(-1.3974, -0.2983, -0.2605),
		Surface = "Stormforged5B",
	},
	Gauntlet_R = {
		MeshId = "126915333775785",
		Size = Vector3.new(0.7051, 0.5407, 0.6782),
		Position = Vector3.new(1.3974, -0.2983, -0.2605),
		Surface = "Stormforged5B",
	},
	Greave_L = {
		MeshId = "75589430779881",
		Size = Vector3.new(0.9212, 1.5357, 1.1831),
		Position = Vector3.new(-0.6080, -1.7275, -0.0730),
		Surface = "Stormforged5B",
	},
	Greave_R = {
		MeshId = "130003622779868",
		Size = Vector3.new(0.9212, 1.5357, 1.1831),
		Position = Vector3.new(0.6080, -1.7275, -0.0730),
		Surface = "Stormforged5B",
	},
	Head = {
		MeshId = "130826145633397",
		Size = Vector3.new(0.8810, 1.1206, 1.0000),
		Position = Vector3.new(0.0068, 2.1893, 0.0387),
		Surface = "Stormforged5D",
	},
	LowerTorso = {
		MeshId = "102802390548550",
		Size = Vector3.new(1.7769, 1.2764, 1.3588),
		Position = Vector3.new(0.0000, -0.0832, -0.1229),
		Surface = "Stormforged5A",
	},
	Pauldron_L = {
		MeshId = "110118769458343", -- v2: inner edge out + down (rig-animator head clip pass)
		Size = Vector3.new(0.8463, 0.8218, 1.2759),
		Position = Vector3.new(-0.9856, 1.8135, 0.0301),
		Surface = "Stormforged5A",
	},
	Pauldron_R = {
		MeshId = "120720545010607", -- v2: inner edge out + down (rig-animator head clip pass)
		Size = Vector3.new(0.8463, 0.8218, 1.2759),
		Position = Vector3.new(0.9856, 1.8135, 0.0301),
		Surface = "Stormforged5A",
	},
	Rerebrace_L = {
		MeshId = "85481463701227",
		Size = Vector3.new(0.9114, 0.6931, 0.8423),
		Position = Vector3.new(-0.9539, 1.0238, 0.1177),
		Surface = "Stormforged5B",
	},
	Rerebrace_R = {
		MeshId = "102434844188394",
		Size = Vector3.new(0.9114, 0.6931, 0.8423),
		Position = Vector3.new(0.9539, 1.0238, 0.1177),
		Surface = "Stormforged5B",
	},
	Sabaton_L = {
		MeshId = "99896334389335",
		Size = Vector3.new(0.8440, 0.6872, 1.1478),
		Position = Vector3.new(-0.8503, -2.6490, -0.0723),
		Surface = "Stormforged5B",
	},
	Sabaton_R = {
		MeshId = "100787008345598",
		Size = Vector3.new(0.8440, 0.6872, 1.1478),
		Position = Vector3.new(0.8503, -2.6490, -0.0723),
		Surface = "Stormforged5B",
	},
	UpperTorso = {
		MeshId = "84603484773337",
		Size = Vector3.new(1.5558, 1.4780, 1.4379),
		Position = Vector3.new(-0.0580, 1.2810, -0.0318),
		Surface = "Stormforged5A",
	},
	Vambrace_L = {
		MeshId = "91128593977845",
		Size = Vector3.new(0.8998, 1.0679, 1.1608),
		Position = Vector3.new(-1.2801, 0.1995, 0.0320),
		Surface = "Stormforged5B",
	},
	Vambrace_R = {
		MeshId = "128416629283825",
		Size = Vector3.new(0.8998, 1.0679, 1.1608),
		Position = Vector3.new(1.2801, 0.1995, 0.0320),
		Surface = "Stormforged5B",
	},
}
do
	local function deep(t: any): any
		if type(t) ~= "table" then
			return t
		end
		local c = {}
		for k, v in t do
			c[k] = deep(v)
		end
		return c
	end
	local set = deep(ArmorSetConfig.Sets.Stormforged4)
	local build = set.Build :: any
	build.SurfaceTemplate = "Stormforged5B"
	build.Pieces.Helm = nil
	for name, piece in V5_PIECES do
		build.Pieces[name] = piece
	end
	set.Items.Helm = nil
	set.Items.Head = { { Model = "Head", Bone = "Head" } }
	set.Items.Cape = { { Model = "Cape", Bone = "UpperTorso" } }
	local equip = {}
	for _, item in set.Equip do
		if item ~= "Helm" then
			table.insert(equip, item)
		end
	end
	table.insert(equip, "Head")
	table.insert(equip, "Cape")
	set.Equip = equip
	ArmorSetConfig.Sets.Stormforged5 = set
end

-- Warrior V6 master production (12-10, Orel's V6 sheets; blender-3d-modeler): a full new modular set on the Tripo
-- body (SwordFighterRigV6: benchA body mirrored to one symmetric build, lower legs slimmed under the boots; same
-- bones and weights). No helmet (Orel 12-10). Pieces: chest + scarf, 3/2-lame pauldrons, long battle cape with
-- silver border and mantle (rigid on UpperTorso), belt + tassets + loincloth + side panels, vambraces, hand
-- plates, thigh plates, knee cop + greave, boots. Atlases WAR6_A (torso set) and WAR6_B (limbs), Surfaces
-- Stormforged6A/B. Source: assets/char/warrior/armor_stormforged6/WAR6_Stormforged6_mounts.json. No gameplay
-- numbers. Rollback: BenchmarkWorn.Warrior = "Stormforged5" (+ ModelSwapConfig / HeroSurfaceConfig rollbacks).
local V6_PIECES = {
	Boot_L = {
		MeshId = "86266965255345",
		Size = Vector3.new(0.7724, 0.8786, 1.2500),
		Position = Vector3.new(-0.7438, -2.4207, -0.0650),
		Surface = "Stormforged6B",
	},
	Boot_R = {
		MeshId = "77126218471619",
		Size = Vector3.new(0.7724, 0.8786, 1.2500),
		Position = Vector3.new(0.7438, -2.4207, -0.0650),
		Surface = "Stormforged6B",
	},
	Cape = {
		MeshId = "118649876914424",
		Size = Vector3.new(2.4606, 3.5657, 1.0790),
		Position = Vector3.new(0.0000, -0.0429, 0.1721),
		Surface = "Stormforged6A",
	},
	Chest = {
		MeshId = "96426204576747",
		Size = Vector3.new(1.3132, 2.1659, 1.2741),
		Position = Vector3.new(0.0000, 0.9570, -0.0254),
		Surface = "Stormforged6A",
	},
	Hand_L = {
		MeshId = "112117432196869",
		Size = Vector3.new(0.4725, 0.6411, 0.4450),
		Position = Vector3.new(-1.4203, -0.2906, -0.2825),
		Surface = "Stormforged6B",
	},
	Hand_R = {
		MeshId = "80002846141842",
		Size = Vector3.new(0.4725, 0.6411, 0.4450),
		Position = Vector3.new(1.4203, -0.2906, -0.2825),
		Surface = "Stormforged6B",
	},
	LowerTorso = {
		MeshId = "71296123088516",
		Size = Vector3.new(2.1953, 2.0700, 1.3008),
		Position = Vector3.new(-0.0000, -0.2650, -0.1083),
		Surface = "Stormforged6A",
	},
	Pauldron_L = {
		MeshId = "76191331078446",
		Size = Vector3.new(0.6222, 0.9395, 1.0625),
		Position = Vector3.new(-0.7883, 1.5034, 0.0600),
		Surface = "Stormforged6A",
	},
	Pauldron_R = {
		MeshId = "105063810783839",
		Size = Vector3.new(0.6076, 0.8959, 1.0625),
		Position = Vector3.new(0.7815, 1.4816, 0.0600),
		Surface = "Stormforged6A",
	},
	Shin_L = {
		MeshId = "90679698113466",
		Size = Vector3.new(0.7417, 1.3459, 0.9698),
		Position = Vector3.new(-0.6429, -1.4714, -0.1150),
		Surface = "Stormforged6B",
	},
	Shin_R = {
		MeshId = "76321545819845",
		Size = Vector3.new(0.7417, 1.3459, 0.9698),
		Position = Vector3.new(0.6429, -1.4714, -0.1150),
		Surface = "Stormforged6B",
	},
	Thigh_L = {
		MeshId = "74577966611692",
		Size = Vector3.new(0.3029, 0.5333, 0.8845),
		Position = Vector3.new(-0.9378, -0.7464, -0.0871),
		Surface = "Stormforged6B",
	},
	Thigh_R = {
		MeshId = "140002662488981",
		Size = Vector3.new(0.3029, 0.5333, 0.8845),
		Position = Vector3.new(0.9378, -0.7464, -0.0871),
		Surface = "Stormforged6B",
	},
	Vambrace_L = {
		MeshId = "113329407447925",
		Size = Vector3.new(0.8589, 0.9634, 0.7752),
		Position = Vector3.new(-1.2609, 0.3935, -0.0636),
		Surface = "Stormforged6B",
	},
	Vambrace_R = {
		MeshId = "73732111033971",
		Size = Vector3.new(0.8589, 0.9634, 0.7752),
		Position = Vector3.new(1.2609, 0.3935, -0.0636),
		Surface = "Stormforged6B",
	},
}
do
	local function deep(t: any): any
		if type(t) ~= "table" then
			return t
		end
		local c = {}
		for k, v in t do
			c[k] = deep(v)
		end
		return c
	end
	local set = deep(ArmorSetConfig.Sets.Stormforged4)
	local build = set.Build :: any
	build.SurfaceTemplate = "Stormforged6B"
	build.Pieces = V6_PIECES
	local function pair(a: string, boneA: string, b: string, boneB: string)
		return { { Model = a, Bone = boneA }, { Model = b, Bone = boneB } }
	end
	set.Items = {
		Torso = {
			{ Model = "Chest", Bone = "UpperTorso" },
			{ Model = "LowerTorso", Bone = "LowerTorso" },
		},
		Cape = { { Model = "Cape", Bone = "UpperTorso" } },
		Pauldrons = deep(ArmorSetConfig.Sets.Stormforged4.Items.Pauldrons) :: any,
		Vambraces = pair("Vambrace_L", "LeftLowerArm", "Vambrace_R", "RightLowerArm"),
		Gauntlets = pair("Hand_L", "LeftHand", "Hand_R", "RightHand"),
		Thighs = pair("Thigh_L", "LeftUpperLeg", "Thigh_R", "RightUpperLeg"),
		Greaves = pair("Shin_L", "LeftLowerLeg", "Shin_R", "RightLowerLeg"),
		Boots = pair("Boot_L", "LeftFoot", "Boot_R", "RightFoot"),
	}
	set.Equip = { "Torso", "Cape", "Pauldrons", "Vambraces", "Gauntlets", "Thighs", "Greaves", "Boots" }
	ArmorSetConfig.Sets.Stormforged6 = set
end

return ArmorSetConfig

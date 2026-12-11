--!strict
-- Real-model swap (MAX, 17.11): models are imported into the PLACE (ServerStorage, not Rojo), so the
-- code uses them when they exist and keeps the greybox / default avatar when they don't.
--   ServerStorage.Models.Creatures.<W1..W10, W5Half>  -> replaces a creature's placeholder box
--   ServerStorage.Models.Characters.<name>             -> replaces a player's avatar look (static, no skinning)
-- Models face -Z (front) like every Roblox model. Studio: "/dbg models on|off" compares both.
-- A character model with the attribute HasOwnWeapons = true keeps its own weapons: no placeholder weapons.

export type WeaponEntry = {
	Weapon: string,
	-- An authored model in ReplicatedStorage (path under it, e.g. { "Assets", "Archer", "Bow" }), used
	-- instead of ServerStorage.Models.Weapons.<Weapon> when it exists. Its pivot is moved to the
	-- TemplateGrip attachment (weapon along +Y there). Missing = the Weapons folder as before.
	TemplatePath: { string }?,
	TemplateGrip: string?,
	-- A turn at that grip (degrees, about the grip's own axes) for a mesh authored facing the other
	-- way. nil = none.
	TemplateGripRotationDegrees: Vector3?,
	-- hand weapons
	Hand: string?,
	Grip: string?,
	BodyOffset: Vector3?,
	BodyRotationDegrees: Vector3?,
	-- part-mounted weapons (the quiver)
	Attach: string?,
	Offset: Vector3?,
	RotationDegrees: Vector3?,
	-- on a RIGGED visual only (its body differs from the hidden R15 the Offset was tuned on): used
	-- instead of Offset / RotationDegrees when set; the static path never reads them.
	RiggedOffset: Vector3?,
	RiggedRotationDegrees: Vector3?,
	-- hand weapons on a RIGGED visual: an extra turn after GripCorrectionDegrees at the grip
	-- (rest = grip * correction * this). nil = none. The static path never reads it.
	RigGripRotationDegrees: Vector3?,
	-- hand weapons on a RIGGED visual: a shift of the weapon in its own gripped frame (studs, Y along
	-- the blade) so the hand sits mid-handle. nil = none.
	RigGripOffset: Vector3?,
	-- hand weapons on a RIGGED visual: a shift of the grip point itself in the grip attachment's frame,
	-- before any turn (rest = grip * this * turn * RigGripOffset), so the handle runs through the palm
	-- instead of the wrist. nil = none.
	RigGripPalmOffset: Vector3?,
	-- a RIGGED hero's carry hold between attacks (a swinging weapon only, client side): the turn used
	-- in place of RigGripRotationDegrees at rest, idle and running; the attack clips still swing it in
	-- RigGripRotationDegrees (they were authored for it), blended in and out. nil = one hold.
	RigCarryRotationDegrees: Vector3?,
	-- the carry hold while running (AnimationConfig.RigCarryRunSpeed and up); nil = RigCarryRotationDegrees
	RigCarryRunRotationDegrees: Vector3?,
	-- hand weapons on the PLAIN R15 hand (no swapped model, e.g. a Rojo-built test place): the turn at
	-- the hand's grip attachment instead of GripCorrectionDegrees. (90, 0, 0) = +Y straight up along the
	-- hanging arm (through the shoulder); 0 = straight ahead; 45 = ahead and up. nil = the correction.
	R15GripRotationDegrees: Vector3?,
	-- true: ONE Weld ("WeaponGrip") from the holder to the weapon's PrimaryPart (its parts must be
	-- welded to it already), so the client can swing the whole weapon (Stormrend).
	Swing: boolean?,
}

local ModelSwapConfig = {
	RootFolder = "Models", -- ServerStorage.<RootFolder>
	CreaturesFolder = "Creatures",
	CharactersFolder = "Characters",

	-- Kit name -> model name in Characters (the class names players see).
	CharacterModelNames = {
		Tank = "Tank",
		Warrior = "SwordFighter",
		Archer = "Archer",
		Mage = "Mage",
		Assassin = "Assassin",
	},

	-- Creature roles whose model is centred on the body (they hover) instead of standing on its bottom.
	CentredRoles = { "Flyer", "Buffer" },

	-- Kit weapons weld to this part of a character model if it has one, else to its PrimaryPart.
	CharacterAttachPartNames = { "UpperTorso", "Torso", "Chest" },
	CharacterHeight = 5.5, -- studs: character models are scaled to this height (feet on the ground)

	-- HERO BODIES ON NIR'S TEST PLACE (2.12): per class, wear Orel's hero model (true) or stay the
	-- plain R15 avatar (false). Plain R15 gets HeroPose's full-body swings, which passed QA on the
	-- phone; a rigged body only animates its attacks with UPLOADED clips (none yet live, and Archer,
	-- Mage and Assassin have no clips at all). Turn a class on only after its uploaded clips pass a
	-- phone-size check in the live place. false = no hero visual at all for that class.
	HeroVisuals = {
		-- Warrior on (Orel 3.12: the demo must show HIS approved Warrior, the Tripo body on
		-- SwordFighterRig; ARI: false here was why the demo showed the plain avatar). Branch only.
		Warrior = true,
		Tank = true, -- MAX 3.12: ARI's v2 clips with the approved rods in the hands
		Archer = true, -- 4.12: attack clips uploaded (AnimationConfig.AssetIds)
		Mage = true,
		Assassin = true,
	} :: { [string]: boolean },

	-- RIGGED visual-only models (docs/tech/rigged-visuals.md). Per kit; ALL ON (Orel 17.11, after
	-- QUINN's per-kit runs); off for a kit = its static model again. A rig (any Bone + a MeshPart)
	-- gets an AnimationController + Animator, ONE Weld from its root Part to the character's root,
	-- and every client mirrors the hidden avatar's stock R15 animations onto it (CharacterAnimator).
	-- Hit boxes stay the hidden R15 avatar.
	RiggedVisuals = {
		Warrior = true,
		Tank = true,
		Archer = true,
		Mage = true,
		Assassin = true,
	} :: { [string]: boolean },
	-- With a kit's flag on, its rig template is looked up under this name (static one = the fallback);
	-- not listed = the kit's usual CharacterModelNames entry.
	-- Under the benchmark look (workspace "BenchmarkLook", BenchmarkLookConfig) at SPAWN: the class's body
	-- comes from this rig template instead (ServerStorage.Models.Characters.<Name>); when the place does
	-- not have it, the server loads Asset (InsertService, group-owned places only) once and keeps it there.
	-- A body change needs a respawn (the visual is built at spawn); the maps, rim, set and VFX flip live.
	BenchmarkRigs = {
		-- Warrior AAA (12-10): the benchA body with the faces under the Stormforged armour removed
		-- (WAR_Body_rig.fbx). Rollback: { Name = "SwordFighterRigBenchA", Asset = 89193685781668 }
		-- Correction pass v4 (12-10): back on the FULL benchA body (no holes; the trimmed body showed floating
		-- shards between the plates), dressed by the WarriorUndersuit surface (HeroSurfaceConfig).
		-- Rollback: { Name = "SwordFighterRigStormforged", Asset = 104873130011074 }
		-- V6 (12-10): benchA body mirrored to one symmetric build, lower legs slimmed under the V6 boots; same
		-- bones, weights and UVs (WAR6_Body_rig_v2.fbx). Rollback: { Name = "SwordFighterRigBenchA", Asset = 89193685781668 }
		Warrior = { Name = "SwordFighterRigV6", Asset = 138662977755924 },
	} :: { [string]: { Name: string, Asset: number } },
	BenchmarkRigAttribute = "BenchmarkRig", -- on a visual built from a BenchmarkRigs template
	RiggedModelNames = { -- the static name + "Rig" (ARI's renders, MAX 17.11)
		Tank = "TankRig",
		Warrior = "SwordFighterRig",
		Archer = "ArcherRig",
		Mage = "MageRig",
		Assassin = "AssassinRig",
	} :: { [string]: string },
	-- A blob shadow under every hero body (client HeroShadow; phones draw no real shadows at low
	-- quality, so heroes looked like they floated: Nir 4.12). Discs in studs; transparency at the ground.
	HeroShadow = {
		Enabled = true,
		CoreDiameter = 2.4, -- the soft image is GroundShadowConfig.Soft.Scale times wider
		Strength = 1, -- 0..1 of GroundShadowConfig.Soft.Transparency (fades with height above RootHeight)
		RootHeight = 3, -- studs from the ground to the root standing (Asta 5.12: the blob faded ~26% at rest)
		MaxDrop = 12, -- studs below the root: fades out over this (a jump), none beyond
		MaxDistance = 150, -- studs from the camera
	},
	RiggedAnimateMaxDistance = 120, -- studs from the camera; farther rigged visuals stop animating
	-- false (MAX 17.11): a rigged template is NOT rescaled (ARI's studs export is already the right
	-- size); it is only turned and set on the avatar's feet. true = fit to CharacterHeight like statics.
	RiggedScaleToFit = false,
	RiggedAttribute = "RiggedVisual", -- set true on a hosted rigged visual (the client looks for it)
	-- Weapons on a RIGGED visual ride its BONES (docs/tech/rigged-visuals.md step c): hand weapons the
	-- hand Bone (the import's RightGrip / LeftGrip sit on the root and do not follow the animation),
	-- back items (Attach = "UpperTorso": quiver, the tank's maces) the UpperTorso Bone. It only acts on
	-- rigged visuals, so with every RiggedVisuals flag off nothing changes.
	--   "Off"        : as before (the grip attachment on the root / body offset)
	--   "Constraint" : Plan A, a RigidConstraint from a grip proxy part to the hand Bone (server)
	--   "Follow"     : Plan B, the proxy's weld re-posed to the Bone's animated pose every frame (client)
	-- Either way the weapon welds to the proxy, so its own swing weld (Stormrend) still works.
	RiggedGrip = "Constraint" :: "Off" | "Constraint" | "Follow", -- Plan A, verified (QUINN: owner + 2nd client)
	RiggedGripFollowTag = "RigGripFollow", -- CollectionService tag on the Follow welds (client)

	VisualName = "SwappedVisual", -- name of the clone inside a creature / character

	-- Projectiles: ServerStorage.Models.Projectiles.<name> (pointing along -Z = LookVector, pivot at its
	-- centre). The server copies the folder to ReplicatedStorage.<ReplicatedAssets> at start so clients
	-- can draw it (clients never see ServerStorage). Missing -> the neon placeholder.
	ProjectilesFolder = "Projectiles",
	ArrowModelName = "Arrow", -- the archer's arrows (not the net, not the mage's bolts)
	ReplicatedAssets = "ModelAssets",

	-- Weapons: ServerStorage.Models.Weapons.<Weapon> (pivot at the grip, the weapon along +Y).
	-- Attach = a part (or an Attachment inside one) on the character: the swapped model's part of
	-- that name if it has one, else the R15 part. RotationDegrees turns the weapon at the grip.
	-- If NONE of a kit's weapons exist, the placeholder weapons stay.
	WeaponsFolder = "Weapons",
	-- Hand weapons (Hand set): on the VISIBLE character model (MAX 17.11, option a; QUINN proof/33-34:
	-- on the hidden R15 hands they lay flat and floated). Per kit, BodyOffset is measured from the
	-- model's feet (its bounding-box bottom centre) in the character's facing frame: X right, Y up,
	-- Z BACK (forward = -Z), studs at the fitted height. BodyRotationDegrees turns the weapon at its
	-- grip; 0 = its +Y straight up. All BOB PLACEHOLDER: tune on the real models.
	-- A rigged model later: if the visible model has a real <Hand> part or a <Grip> / short grip
	-- attachment (e.g. "RightGrip"), the weapon goes there (GripCorrectionDegrees undoes the grip's turn).
	-- No swapped model: the R15 hand's grip, same correction.
	-- Other weapons (Attach set, e.g. the quiver): unchanged, on that part with Offset / RotationDegrees.
	GripCorrectionDegrees = Vector3.new(90, 0, 0), -- Roblox grips are turned -90 on X: +Y would point forward
	WeaponAttach = {
		Archer = {
			{
				Weapon = "Bow",
				-- ARI's Wyvern bow (assets/models/Archer/Bow.rbxmx), held at its Grip attachment.
				-- Not there = the Stormstring placeholder bow (ServerStorage.Models.Weapons.Bow).
				TemplatePath = { "Assets", "Archer", "Bow" },
				TemplateGrip = "Grip",
				-- QUINN 12-04 (qa/solo-runs 5ebb085): the Wyvern's +Z pointed at the archer (string in front
				-- of the grip, curve facing him): half a turn about the bow's own axis.
				TemplateGripRotationDegrees = Vector3.new(0, 180, 0),
				Hand = "LeftHand",
				Grip = "LeftGripAttachment",
				BodyOffset = Vector3.new(-1.2, 2.2, 0), -- QUINN (left hand = -X); 2.2 for the Stormstring bow at 0.8
				BodyRotationDegrees = Vector3.zero,
				R15GripRotationDegrees = Vector3.zero, -- plain R15: along the thumb (HeroPoseConfig holds it upright)
			},
			{
				Weapon = "Quiver",
				Attach = "UpperTorso",
				Grip = "",
				Offset = Vector3.new(0.4, 0.2, 0.65),
				RotationDegrees = Vector3.new(0, 0, -20),
			},
		},
		Warrior = {
			{
				Weapon = "Stormrend", -- built at server start (StormrendBuilder) unless one is imported
				Hand = "RightHand",
				Grip = "RightGripAttachment",
				BodyOffset = Vector3.new(1.5, 2.6, 0), -- right hand, like the mage's staff
				BodyRotationDegrees = Vector3.zero, -- blade up; tune on the model
				-- Rigged rest grip (Orel yes 19.11, ARI measured in Studio on SwordFighterRig): blade forward
				-- and 45 deg down, edges front / back; the attack clips are authored for it.
				RigGripRotationDegrees = Vector3.new(44.59, -90, 0),
				-- Nir 4.12 ("he holds the sword really weird"): at rest that grip laid the handle along the
				-- outside of the forearm, blade 44 deg DOWN. Asta 3's study (sword-grip-compare.jpg, option 3):
				-- a "ready" carry hold at rest and running (blade forward, ~35 deg up at idle), the attack grip
				-- above only while a clip swings, 0.1 s blends; the hand moved off the guard to mid-handle.
				-- Asta 3 (cb29011, measured on the hand mesh): the palm 0.35 forward of the wrist grip; the
				-- hand centre then sits 0.06 off the handle axis at idle, 0.01 running (was 0.56).
				RigGripPalmOffset = Vector3.new(0.048, -0.35, 0.07), -- (in the grip attachment frame)
				RigGripOffset = Vector3.new(0, 0.25, 0),
				RigCarryRotationDegrees = Vector3.new(41.6, 17.9, -77.9),
				RigCarryRunRotationDegrees = Vector3.new(44.6, 55.7, -70.5), -- Asta 3: 25 deg up, straight ahead
				R15GripRotationDegrees = Vector3.zero, -- plain R15: blade out of the fist along the thumb (HeroPoseConfig)
				Swing = true,
			},
		},
		Mage = {
			{
				Weapon = "Staff", -- the Crystal Staff, built at server start (CrystalStaffBuilder)
				Hand = "RightHand",
				Grip = "RightGripAttachment",
				-- Right hand = +X. Y 2.2 = the hand height QUINN measured for the Stormstring grip (the
				-- Crystal Staff's pivot is its grip centre too); was 2.6 for ARI's staff.
				BodyOffset = Vector3.new(1.5, 2.2, 0),
				BodyRotationDegrees = Vector3.zero,
				-- Rigged rest grip (MAX 2.12: the staff lay along the forearm with the crystal toward
				-- the ELBOW, because this entry had no rigged turn at all and fell back to the bare
				-- grip correction). The -90 on Y is the half ARI measured in Studio for Stormrend on
				-- this rig: it turns the weapon's long axis out of the hand.
				-- The X is the pitch, and my first try had it the wrong way round. I mirrored
				-- Stormrend's +44.59 to -44.59 reasoning that "down" became "up"; QUINN measured the
				-- result and the crystal pointed DOWN AND BACK instead - handle to crystal in body
				-- space (0.03, -0.76, 0.64), the crystal 1.74 studs BELOW the hand. Flipping that
				-- measured direction's Y and Z is a half turn about X, so +180: -44.59 -> 135.41.
				-- STILL DERIVED, from her measurement rather than from Stormrend: the flip is exact
				-- only where the grip's own X axis is body-aligned, so if the crystal now sits up and
				-- out but a little off, the residual is that tilt and X is the one knob.
				-- V2 (12-11, rig-animator staff grip): 135.41 / -90 / 0 left the staff leaning ~56 deg in across her
				-- body in every pose. Measured live in Studio Play on the MageRig: the turn that stands the staff's
				-- long axis upright beside her in the FM idle (root space (0.12, 0.985, -0.12)) is old * R, i.e. this
				-- value. The FM2_* clips are authored around exactly this hand-to-staff transform (creative-work/
				-- fire-mage/anim/v2/staff.py: staff axis and grip in the RightHand bone's frame).
				RigGripRotationDegrees = Vector3.new(45.88, -34.11, -90.47),
				-- The plain-R15 line is NIR's (PR #131), not the 70 this branch carried: his change makes
				-- every class the plain R15 hero until its clips pass a phone check, so this is the
				-- line players see, and zero is what the sword entry above uses for the same hold.
				-- Mine was never measured - if the staff reads wrong on the R15 hero, 70 on X is the
				-- value to come back to.
				R15GripRotationDegrees = Vector3.zero, -- plain R15: along the thumb, upright in the HeroPoseConfig hold
				-- One grip weld only, so the staff's own crystal / shard welds stay free for the client
				-- spin (CrystalStaffSpin). Nothing swings it (StormrendFX only drives Stormrend).
				Swing = true,
			},
		},
		Assassin = {
			{
				-- Hooks curve OUTWARD (MAX): the BladeL MODEL goes in the right hand and BladeR in the
				-- left (QUINN measured them curving inward the other way round on c9186d8).
				-- Twin Hooked Blades (TwinHooksBuilder): BladeL = the design's mirrored blade, hook toward
				-- +X, so in the right hand (turned 180 on X) it still curves outward; BladeR the reverse.
				Weapon = "BladeL",
				Hand = "RightHand",
				Grip = "RightGripAttachment",
				BodyOffset = Vector3.new(1.3, 1.8, 0), -- QUINN (right hand = +X): the Twin Hooks grip at the hand
				BodyRotationDegrees = Vector3.new(180, 0, 0), -- blade down (if it reads badly: -90 = forward)
				R15GripRotationDegrees = Vector3.new(200, 0, 0), -- plain R15: reverse grip, blade down past the little finger
			},
			{
				Weapon = "BladeR",
				Hand = "LeftHand",
				Grip = "LeftGripAttachment",
				BodyOffset = Vector3.new(-1.3, 1.8, 0), -- QUINN (left hand = -X): the Twin Hooks grip at the hand
				BodyRotationDegrees = Vector3.new(180, 0, 0), -- blade down (if it reads badly: -90 = forward)
				R15GripRotationDegrees = Vector3.new(200, 0, 0), -- plain R15: reverse grip, blade down past the little finger
			},
		},
	} :: { [string]: { WeaponEntry } },

	-- The Storm Maces on the tank's back, as they were until 3.12 (kept, not used): the approved rods
	-- (TankKitConfig.Visuals) replace them (MAX 3.12, ARI's attach spec: "NOT the Storm Maces").
	WeaponAttach_legacy = {
		-- Storm Maces (StormMacesBuilder) CROSSED ON THE BACK (Orel's standing order for the tank).
		-- Offsets from the UpperTorso: X right, Y up, +Z = the back. Each mace leans 45 deg off
		-- vertical (QUINN: 45, was 35) (MaceR's head over the right shoulder, MaceL's over the left), crossing at the
		-- hafts; MaceL a little further back so they do not clip. BOB PLACEHOLDER: tune on the model.
		Tank = {
			{
				Weapon = "MaceR",
				Attach = "UpperTorso",
				Grip = "",
				Offset = Vector3.new(-0.63, -0.6, 0.9),
				RotationDegrees = Vector3.new(0, 0, -45), -- QUINN: was -35 (the X read as one blob)
				-- Rigged tank (MAX 17.11; QUINN: sank 0.68 idle / 0.85 running into the broader rig body,
				-- heads at shoulder-blade height, arms through them). QUINN-tuned in Play: Y 0.5 puts the heads
				-- 0.40 over the shoulder bones; X 20 tilts the haft ends in toward the waist. Clearance
				-- idle +0.32 / running +0.15, arm bones 0.59 from the head (worst of 3 runs).
				RiggedOffset = Vector3.new(-0.63, 0.5, 1.4),
				RiggedRotationDegrees = Vector3.new(20, 0, -45),
			},
			{
				Weapon = "MaceL",
				Attach = "UpperTorso",
				Grip = "",
				Offset = Vector3.new(0.63, -0.6, 1.3), -- QUINN: Z was 1.05
				RotationDegrees = Vector3.new(0, 0, 45), -- QUINN: was 35
				-- Rigged (QUINN-tuned): MaceR's mirror, 0.3 deeper because at equal Z the crossed hafts
				-- intersect (>= 0.25 needed); MaceR is the tight side. Clearance +0.66 / +0.48, arms 0.90.
				RiggedOffset = Vector3.new(0.63, 0.5, 1.7),
				RiggedRotationDegrees = Vector3.new(20, 0, 45),
			},
		},
	} :: { [string]: { WeaponEntry } },

	-- Kits whose weapons KitVisuals always builds itself, even on a model that carries its own
	-- (HasOwnWeapons): the baked ones are hidden (BakedWeaponParts). Tank: the approved rods, which
	-- move between the back and the hands.
	BuildKitWeapons = { Tank = true } :: { [string]: boolean },

	-- Weapon parts BAKED into a character model (the interim tank weapons): hidden at runtime
	-- (Transparency 1, on the swapped visual only, never deleted) when that kit's real weapon models
	-- attach. HideBakedWeapons = false shows them again.
	HideBakedWeapons = true,
	BakedWeaponParts = {
		Tank = { "TankWeaponL", "TankWeaponR", "TankChain" },
	} :: { [string]: { string } },

	-- Optional per slot (DANA's rule 1, numbers in creature-notes): the box a creature's MODEL fits in,
	-- so wings / arms can overhang the hit box. Not set = the creature's BodySize (Flyers: its X/Z).
	-- Feet stay on the bottom of the hit box (Flyer / Buffer: centred on it). Example:
	--   W4 = Vector3.new(6, 3, 4),
	CreatureVisualSize = { -- creature-notes-v1 (measured silhouettes); W1, W3, W8 use their BodySize
		W2 = Vector3.new(1.22, 1.52, 2.0),
		W4 = Vector3.new(2.6, 2.6, 1.08), -- the width is wingspan
		W5 = Vector3.new(1.18, 1.46, 2.6),
		W6 = Vector3.new(1.83, 1.97, 3.4),
		W7 = Vector3.new(2.4, 2.75, 1.52),
		W9 = Vector3.new(3.4, 1.4, 3.4),
		W10 = Vector3.new(6, 5.5, 4.5),
		-- Stage 2-3 own models (8.12, art/creatures/stage23): the body keeps its cousin's scale and the new pieces
		-- (shields, horns, halos, barrels) overhang the hit box instead of shrinking the body.
		W11 = Vector3.new(2.0, 2.18, 3.0),
		W12 = Vector3.new(1.99, 2.2, 3.69),
		W13 = Vector3.new(2.8, 3.67, 4.41),
		W14 = Vector3.new(1.61, 3.0, 1.3),
		W16 = Vector3.new(2.8, 4.07, 2.8),
		W17 = Vector3.new(3.77, 3.4, 2.01),
		W18 = Vector3.new(4.0, 2.32, 4.0),
		W19 = Vector3.new(7.21, 7.85, 5.4),
		W21 = Vector3.new(1.9, 2.4, 2.4),
		W22 = Vector3.new(1.81, 2.33, 3.08),
		W23 = Vector3.new(2.6, 2.75, 2.6),
		W24 = Vector3.new(2.67, 2.6, 5.24),
		W25 = Vector3.new(4.4, 3.1, 4.4),
	} :: { [string]: Vector3 },

	-- Stage 2 (Nir 24.11): a slot with no model of its own wears its stage 1 cousin's model, fitted to its
	-- own (bigger) BodySize. A model named after the slot itself (e.g. Creatures.W11) always wins.
	CreatureVisualOf = {
		-- Stage 1: the splitter's halves wear the splitter's own model, fitted to their smaller
		-- BodySize (ARI progression-art-gap: W5Half was the only [Models] MISSING line left).
		W5Half = "W5",
		W11 = "W1",
		W12 = "W2",
		W13 = "W3",
		W14 = "W4",
		W15 = "W6",
		W16 = "W8",
		W17 = "W7",
		W18 = "W9",
		W19 = "W10",
		W20 = "W1", -- stage 3
		W21 = "W2",
		W22 = "W5",
		W23 = "W8",
		W24 = "W6",
		W25 = "W9",
		W26 = "W1",
		W27 = "W10",
		W28 = "W7",
	} :: { [string]: string },

	-- Optional per kit: a character model's height (studs). Not set = CharacterHeight.
	--   Tank = 6,
	CharacterVisualHeight = {} :: { [string]: number },
	-- RIGGED visuals only: an extra visual scale on the hosted rig (the hit box stays the R15 avatar).
	-- Orel 3.12: the Warrior larger and readable on a phone.
	RiggedVisualScale = { Warrior = 1.25 } :: { [string]: number },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(ModelSwapConfig)

return ModelSwapConfig

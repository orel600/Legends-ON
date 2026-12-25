--!strict
-- Stormrend, the warrior's sword (Orel 17.11; adapted from an untrusted generated installer: only its
-- part geometry, colours and VFX ideas were ported, never its scripts, remote, damage or Lighting).
-- The SERVER builds it into ServerStorage.Models.Weapons.Stormrend at start (pivot at the grip, +Y along
-- the blade); ModelSwapConfig.WeaponAttach.Warrior puts it in the visible right hand. Everything below
-- the model is CLIENT VFX driven by the server's AttackStarted events: no damage, no new remotes.
-- All numbers BOB PLACEHOLDER / tunable.

local StormrendConfig = {
	ModelName = "Stormrend",
	Scale = 0.8, -- 1.0 = design size 5.7 studs; 0.8 -> 4.56-stud sword, 0.93-stud grip
	-- Warrior AAA overhaul (12-10, blender-3d-modeler, WAR_Sword.fbx): the real Greatsword mesh replaces the
	-- part-built look. The built parts stay (hidden) as the hosts of the lights, emitters, attachments and
	-- trail the VFX use; Enabled = false is the rollback to the old look. Same 4.56-stud length.
	Forged = {
		Enabled = true,
		-- Correction pass v4 (12-10, blender-3d-modeler, WAR4_Sword.fbx in model 119147415313517): pick C's stepped
		-- zig-zag outline kept 1:1, now a 0.14-thick diamond section with SteelEdge bevels, two bold cyan strips
		-- per flat and a spine line so it reads edge-on, a heavier 0.24 guard, banded grip and shard pommel.
		-- Same length, grip and pivot. Rollback: MeshId 131843244463769, Size (0.9486, 4.56, 0.116),
		-- CentreAboveGrip 1.595, Surface "StormforgedC".
		-- v5 redesign (12-10, blender-3d-modeler, WAR5_Sword.fbx in model 116324887874763): a wider heavy greatsword
		-- (1.26 across the spiked guard), stepped angular tip, guard teeth, dark fuller with 5 cyan diamond runes per
		-- face, wrapped grip with 3 collars, spiked pommel. Same grip pivot and length. Rollback: MeshId
		-- 85784018395933, Size (1.0471, 4.5591, 0.24), CentreAboveGrip 1.5947, Surface "Stormforged4C".
		-- V6 (12-10, blender-3d-modeler, WAR6_Sword_v2.fbx in model 72144812091520): Orel's V6 sheet-16 greatsword:
		-- shoulder flare, silver edge bands, dark fuller with a short cyan flame rune, broad crescent quillons around a
		-- cyan guard crystal, wrapped grip with a crystal mount, pommel crystal. Same length (4.54). Rollback: MeshId
		-- 106150675177723, Size (1.26, 4.5425, 0.28), CentreAboveGrip 1.5862, Surface "Stormforged5C", v5 Hooks.
		MeshId = "80502090126176",
		Size = Vector3.new(1.0976, 4.5402, 0.215), -- blade along +Y, edges along X
		CentreAboveGrip = 1.2801, -- the mesh's bbox centre, studs up the blade from the grip centre (pivot)
		Surface = "Stormforged6C", -- ServerStorage.Models.Surfaces (atlas WAR6_C)
		-- Hook attachments in BLADE-local studs (+Y to the tip, 0 = the mesh centre; V6: guard -0.92, tip +2.27,
		-- pommel -2.27). nil = keep the built positions.
		Hooks = {
			TrailBase = Vector3.new(0, 0.6, 0),
			TrailTip = Vector3.new(0, 2.15, 0),
			BladeLight = Vector3.new(0, 0.75, 0), -- mid blade, over the flame rune
			VFX_Blade = Vector3.new(0, 0.75, 0),
			VFX_Tip = Vector3.new(0, 2.15, 0),
			CoreAttachment = Vector3.new(0, -0.92, 0), -- the guard crystal
			VFX_Core = Vector3.new(0, -0.92, 0),
			VFX_Pommel = Vector3.new(0, -2.25, 0),
		} :: { [string]: Vector3 }?,
		-- The arc path the client's edge lightning crawls: up the right edge, over the tip, down the left
		-- (blade-local x, y; half-width tapers 0.40 -> 0.30, a small zig-zag either side of each edge).
		ArcPath = {
			{ 0.368, -0.35 },
			{ 0.407, 0.05 },
			{ 0.326, 0.45 },
			{ 0.366, 0.85 },
			{ 0.285, 1.25 },
			{ 0.324, 1.65 },
			{ 0.247, 1.98 },
			{ 0, 2.22 },
			{ -0.247, 1.98 },
			{ -0.324, 1.65 },
			{ -0.285, 1.25 },
			{ -0.366, 0.85 },
			{ -0.326, 0.45 },
			{ -0.407, 0.05 },
			{ -0.368, -0.35 },
		} :: { { number } }?,
		-- The blade crackle (WarriorStorm, pick 3A) on the steel only: blade-local studs from just above the
		-- guard to just short of the tip (it covered the grip and the hand before). nil = the whole mesh.
		CrackleSpan = { -0.85, 2.05 } :: { number }?,
		CrackleIdle = 0.15, -- resting level (was 0.25): the sword reads as steel first; strikes unchanged
	},

	Colors = {
		Steel = Color3.fromRGB(107, 122, 146),
		Hilt = Color3.fromRGB(43, 39, 54),
		Leather = Color3.fromRGB(29, 22, 31), -- GLB
		Bolt = Color3.fromRGB(63, 196, 255),
		Plasma = Color3.fromRGB(210, 246, 255), -- GLB
		Core = Color3.fromRGB(154, 61, 255), -- GLB
		White = Color3.fromRGB(225, 248, 255),
	},

	-- Lights on the sword (no Lighting / Bloom changes anywhere).
	BladeLight = { Range = 10, Brightness = 2.2 },
	CoreLight = { Range = 6, Brightness = 1.6 },
	PommelLight = { Range = 4, Brightness = 1 },
	ParticleRateScale = 0.6, -- x the design's emitter rates (built-in rbxasset textures only)

	-- Live arcs crawling over the blade (client, per visible sword).
	Arcs = {
		Count = 4, -- at rest
		SurgeCount = 7, -- during an attack
		Segments = 5,
		UpdateHz = 20, -- arcs are re-laid this often, not every frame
		MaxDistance = 70, -- studs from the camera; farther swords show no arcs
	},

	SurgeLightMultiplier = 2.5, -- blade light during an attack

	-- Swing of the SWORD itself (its grip weld), in the sword's frame (X right, Y up the blade, -Z
	-- forward). Rotation (degrees) is AROUND THE GRIP, which stays in the hand: Offsets stay tiny
	-- (<= 0.1 stud) because the arm does not move (QUINN: bigger offsets pulled the sword off the hand).
	-- Windup frames play over the action's windup, Strike frames over its active time (at least
	-- StrikeMinSeconds, linear so the blade visibly passes through every frame), then back to rest.
	StrikeMinSeconds = 0.16,
	ReturnSeconds = 0.2,
	Swings = {
		StormSlash = { -- QUINN: was ~56 deg; now ~145 deg across the front: up-right -> forward -> down-left
			Windup = { { Rotation = Vector3.new(25, 0, -60), Offset = Vector3.new(0, 0.05, 0) } },
			Strike = {
				{ Rotation = Vector3.new(-55, 0, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-75, 0, 60), Offset = Vector3.new(0, 0, -0.1) },
			},
			MirrorEveryOther = true, -- alternate combo steps swing the other way
		},
		ThunderLunge = {
			Windup = { { Rotation = Vector3.new(-90, 0, 0), Offset = Vector3.new(0, 0, 0.1) } },
			Strike = { { Rotation = Vector3.new(-95, 0, 0), Offset = Vector3.new(0, 0, -0.1) } },
		},
		ArcCyclone = {
			Windup = { { Rotation = Vector3.new(-90, 0, 0), Offset = Vector3.zero } },
			Strike = { -- a full turn of the blade, flat, around the grip
				{ Rotation = Vector3.new(-90, 90, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 180, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 270, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-90, 360, 0), Offset = Vector3.zero },
			},
		},
		Skybreaker = {
			Windup = { { Rotation = Vector3.new(35, 0, 0), Offset = Vector3.new(0, 0.1, 0) } },
			Strike = {
				{ Rotation = Vector3.new(-40, 0, 0), Offset = Vector3.zero },
				{ Rotation = Vector3.new(-115, 0, 0), Offset = Vector3.new(0, 0, -0.1) },
			},
		},
	},
	-- While a warrior HOLDS the charge (ActionState "Charging"): the blade wound back over the shoulder
	-- and the arcs surge, so the charge reads; released, Arc Cyclone plays as usual.
	ChargeHold = { Rotation = Vector3.new(45, 0, -30), Offset = Vector3.new(0, 0.05, 0.05), Seconds = 0.15 },

	-- Bursts at the moment the hit lands (windup end). Sizes in studs, life in seconds.
	Bursts = {
		StormSlash = { BoltReach = 5, BoltWidth = 0.15, Life = 0.15 },
		ThunderLunge = { BoltWidth = 0.4, Life = 0.35, RingDiameter = 9 },
		ArcCyclone = { Bolts = 8, BoltReach = 5, RingDiameter = 16 }, -- RingDiameter: about the spin
		Skybreaker = { SkyHeight = 40, RingDiameter = 16, RainBolts = 3, RainRadius = 7 }, -- a combo finisher
	},
	MaxFxParts = 160, -- client cap on live burst parts (cheap under spam)

	-- Open world (outside Orel's arena): a smooth crescent follows the blade tip on every strike
	-- (client SlashArc) instead of the angular Trail and the VFXSlash sprite that hung on the hero's
	-- body (Asta 2.12). The arena keeps its VFX Studio slash + trail.
	Crescent = {
		Color = Color3.fromRGB(63, 196, 255), -- storm blue glow
		CoreColor = Color3.fromRGB(235, 250, 255), -- white-hot edge
		Width = 1.3, -- studs at the blade
		CoreWidth = 0.32,
		Life = 0.17, -- each point fades this long after the blade passed
		HeadRadius = 3.0, -- studs from the head: off the face (Asta 2.12: hit 2 crossed the chin seen from the front)
		MinRadius = 3.5, -- studs from the chest: the arc stays this far out (Asta 2.12: it crossed the chest / face)
		Segments = 10, -- per gap: each frame gap is one curved beam (a true circle arc round the chest)
		MaxGaps = 40,
		MaxDistance = 90, -- studs from the camera; farther warriors get no crescent (phone budget)
		TipInset = 0.4, -- studs in from the tip: the crescent covers the outer blade
		ExtraSeconds = 0.07, -- keep following this long into the follow-through
		-- An attack CLIP (Orel's): start this share of the windup early and follow this long into the
		-- recovery, so the crescent covers the whole cut the clip draws.
		ClipLeadShare = 0.5,
		ClipTailSeconds = 0.1,
	},

	-- VFX Studio effects (Orel: "VFX Studio ONLY for effects"; MAX 17.11). The emitters live,
	-- unchanged from Studio, in ReplicatedStorage.Shared.VFX.CombatKit (src/shared/VFX/
	-- CombatKit.model.json, shared by every weapon); the client clones one onto the sword's VFX_* hook
	-- and :Emit()s it. The hit impact (VFXImpact, every kit) is CombatVFXConfig's.
	VFX = {
		Kit = "CombatKit",
		Slash = { Emitter = "VFXSlash", Hook = "VFX_Blade", Count = 1 }, -- Storm Slash
		Bolt = { Emitter = "VFXBolt", Hook = "VFX_Tip", Count = 1 }, -- Thunder Lunge, Skybreaker
		-- At rest on the blade, running (Enabled, its authored Rate), plus a burst on each strike
		-- (MAX 17.11). Replaces the code-built "Sparks" emitter.
		Sparks = {
			Emitter = "VFXSparks",
			Hook = "VFX_Blade" :: string?,
			Count = 4,
			-- v5 (vfx-designer re-fit): the rest clone at 0.5 size, 40 % fainter, so the blade reads as steel
			-- first (the 1-stud sprites made a glowing ball over the new fuller). Strike bursts reuse this clone.
			Tune = { Size = 0.5, Fade = 0.4 },
		},
		-- At rest on the blade, running at its authored rate (MAX 17.11). Replaces the code StormHaze.
		-- Orel: "always faint, strong burst on hit" -> Count = the strike's burst (:Emit) on top of
		-- the faint authored rest rate.
		Haze = {
			Emitter = "VFXHaze",
			Hook = "VFX_Blade" :: string?,
			Count = 4,
			Tune = { Size = 0.45, Fade = 0.55 }, -- v5: a faint breath on the runes, not a ball
		},
		-- At rest on the core and on the pommel, at the authored rate (MAX 17.11). Replace the code
		-- VoidEmbers / PommelEmbers.
		CoreEmbers = { Emitter = "VFXEmbers", Hook = "VFX_Core" :: string?, Count = 10 }, -- strike burst
		PommelEmbers = { Emitter = "VFXEmbers", Hook = "VFX_Pommel" :: string?, Count = 5 }, -- strike burst
		-- The old code-made bursts / rings / bolts (Bursts above). Off: VFX Studio replaces them.
		CodeBursts = false,
		-- The old code-built "Sparks" emitter on the sword (StormrendBuilder). Off: VFXSparks replaces it.
		CodeSparks = false,
		-- The old code-built "StormHaze" emitter on the sword. Off: VFXHaze replaces it.
		CodeHaze = false,
		-- The old code-built "VoidEmbers" and "PommelEmbers" emitters. Off: VFXEmbers replaces both.
		CodeEmbers = false,
	},
}

return StormrendConfig

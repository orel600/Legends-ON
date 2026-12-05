--!strict
-- Blob shadows under everything that moves or stands on the ground, except heroes (Nir 4.12: "go over
-- the game and see where shadows are missing"). Phones at low graphics quality draw no real shadows,
-- so monsters, bosses, NPCs, pets and loot looked like they floated. Client GroundShadows lays a soft
-- dark disc (a darker core inside a fainter rim, the same look as the hero blob) under each one.
-- Heroes have their own blob (ModelSwapConfig.HeroShadow), so player characters are skipped here.
-- Client only, local parts, pooled; only the nearest few near the camera get one.

export type Kind = {
	-- disc diameter = the model's footprint (larger of its X / Z size) * Scale, clamped to Min..Max
	Scale: number,
	Min: number,
	Max: number,
	-- studs above the ground where the blob is gone (it fades and shrinks on the way up): a jump, a
	-- flyer high in the air
	MaxDrop: number,
	-- 0..1: 1 = the full Soft.Transparency darkness, less = lighter
	Strength: number,
}

local GroundShadowConfig = {
	Enabled = true,

	-- The look (client SoftShadow, Nir 5.12: one soft shadow instead of two hard discs). Also used by
	-- HeroShadow.
	Soft = {
		-- T_Glow (assets/vfx/warrior/textures/T_Glow.png, already in the game): a white circle whose
		-- alpha fades from the centre to nothing at the edge; tinted black it is a soft shadow.
		Texture = "rbxassetid://92499677428140",
		-- decal transparency at full strength (the centre is the darkest point, the edge fades out)
		Transparency = 0.1, -- Asta 5.12: 0.35 nearly vanished on grass and lava from the phone camera
		-- image diameter / the old hard core's diameter (Kinds sizes): the faded edge needs room
		Scale = 1.6,
		-- studs above the hit point: keeps the shadow above flat ground decor (grass patches ~0.1 up)
		Lift = 0.12,
	},
	-- the blob also shrinks as it fades with height, down to this share of its size
	HighShrink = 0.6,

	-- How many blobs at once and how far from the camera. Far ones fade out over the last FadeStuds.
	Pc = { MaxCount = 30, Range = 160 },
	Phone = { MaxCount = 16, Range = 110 },
	FadeStuds = 20,
	-- seconds between picking the nearest models (positions still follow every frame)
	PickSeconds = 0.25,
	-- an anchor that moved less than this (studs) since its last ground ray keeps the old hit: static
	-- NPCs and loot cost no ray at all
	RecastStuds = 0.05,
	-- a model is measured on arrival and once more after this (its rigged look is swapped in late)
	RemeasureSeconds = 2,

	-- What gets a blob. Tags: CollectionService tags (servers and clients add them). Folders:
	-- workspace folders whose child models each get one.
	Sources = {
		Tags = {
			Combatant = "Creature", -- CombatConfig.Tag: every monster, boss and dummy with health
			TownTalker = "Npc",
			StoryNpc = "Npc",
			ErrandGiver = "Npc",
			KeeperLook = "Npc",
			WildLoot = "Loot",
			Critter = "Critter", -- town chickens (client TownLife)
		} :: { [string]: string },
		Folders = {
			Pets = "Pet", -- PetService (pets cast no real shadow at all)
			Townsfolk = "Npc", -- TownsfolkConfig.FolderName (client walkers)
		} :: { [string]: string },
	},

	-- Server TownProps.tree (town forest inside and past the moat, meadow groves): how many of a tree's
	-- three crowns, lowest first, cast a real shadow (PC and phones on high graphics). 0 = trunk only
	-- (the old look). TownDressing's forest-past-the-moat shadow cut leaves these crowns alone.
	TreeCrownShadows = 1,

	Kinds = {
		-- the Swooper flies: a high MaxDrop keeps its shadow on the ground under it (a height cue)
		Creature = { Scale = 0.85, Min = 2.2, Max = 18, MaxDrop = 30, Strength = 1 },
		Npc = { Scale = 0.9, Min = 2.2, Max = 4, MaxDrop = 12, Strength = 0.9 },
		Pet = { Scale = 0.9, Min = 1.2, Max = 4, MaxDrop = 12, Strength = 0.9 },
		Critter = { Scale = 0.9, Min = 0.8, Max = 1.6, MaxDrop = 6, Strength = 0.8 },
		-- loot hovers and bobs: a long MaxDrop keeps that from fading it (Asta 5.12: 1.4 studs at 0.56 = barely seen)
		Loot = { Scale = 1.2, Min = 2, Max = 3.5, MaxDrop = 40, Strength = 1 },
	} :: { [string]: Kind },
}

return GroundShadowConfig

--!strict
-- Real-model swap (MAX, 17.11): models are imported into the PLACE (ServerStorage, not Rojo), so the
-- code uses them when they exist and keeps the greybox / default avatar when they don't.
--   ServerStorage.Models.Creatures.<W1..W10, W5Half>  -> replaces a creature's placeholder box
--   ServerStorage.Models.Characters.<name>             -> replaces a player's avatar look (static, no skinning)
-- Models face -Z (front) like every Roblox model. Studio: "/dbg models on|off" compares both.
-- A character model with the attribute HasOwnWeapons = true keeps its own weapons: no placeholder weapons.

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

	VisualName = "SwappedVisual", -- name of the clone inside a creature / character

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
	} :: { [string]: Vector3 },

	-- Optional per kit: a character model's height (studs). Not set = CharacterHeight.
	--   Tank = 6,
	CharacterVisualHeight = {} :: { [string]: number },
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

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

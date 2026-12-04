--!strict
-- Painted combat and skill icons (thread "Make the game's icons look great", Nir 4.12: style B,
-- gold medallion). All 27 icons sit on ONE uploaded 1024 px sheet (6 per row, 170 px cells), cut
-- with ImageRectOffset like UiConfig.MenuSheet. Sources: assets/ui/icons/combat/*.png and
-- assets/ui/icons/combat_sheet.png.
--
-- Keyed by the emoji the configs already use (ControlsConfig labels, ClassSkillConfig and
-- WeaponSkillConfig Icon), so nothing else changes: a key with no cell, or an empty Image,
-- keeps the old emoji text.

local IconConfig = {
	-- The IMAGE id behind the uploaded sheet (a Decal id renders blank in ImageLabel.Image).
	-- "" = not uploaded yet: every button keeps its emoji.
	Image = "rbxassetid://89698054184530", -- combat_sheet.png @d5ba76d, group LegendsOn, uploaded 4.12 (Asta 3)
	Cell = 170, -- px per cell on the 1024 sheet
	Inset = 3, -- px of transparent edge inside each cell
	Columns = 6,
	-- Touch buttons: how much darker the medallion gets while pressed.
	PressedTint = Color3.fromRGB(190, 170, 130),
	-- Seconds a touch button waits for the sheet; still not loaded = refused, back to emoji.
	LoadTimeout = 8,
	-- Runtime (client): nil = unknown, true = the sheet loaded, false = it never did.
	sheetOk = nil :: boolean?,
}

-- emoji -> cell index on the sheet (0-based, row by row). Same order as combat_sheet.png.
IconConfig.Cells = {
	["⚔️"] = 0, -- Basic attack
	["💥"] = 1, -- Charge (heavy hit)
	["✨"] = 2, -- Special
	["🛡️"] = 3, -- Guard
	["💨"] = 4, -- Escape (dodge)
	["❤️"] = 5, -- Revive
	["🌋"] = 6, -- Tank Quake
	["🏰"] = 7, -- Tank Bulwark
	["🔨"] = 8, -- Tank Titan
	["🌀"] = 9, -- Warrior Whirl
	["📯"] = 10, -- Warrior Cry
	["🗡️"] = 11, -- Warrior Skyfall
	["🏹"] = 12, -- Archer Fan
	["🎯"] = 13, -- Archer Mark
	["🌧️"] = 14, -- Archer Storm
	["🔮"] = 15, -- Mage Missiles
	["🌌"] = 16, -- Mage Well
	["☄️"] = 17, -- Mage Meteor
	["🌑"] = 18, -- Assassin Step
	["🧪"] = 19, -- Assassin Venom
	["💀"] = 20, -- Assassin Reaper
	["🔥"] = 21, -- Ember Slash (weapon)
	["❄️"] = 22, -- Frost Lance (weapon)
	["⚡"] = 23, -- Chain Bolt (weapon)
	["✦"] = 24, -- empty skill slot
	["🔒"] = 25, -- locked skill
	["🪙"] = 26, -- coin (spare, not used yet)
} :: { [string]: number }

-- Shows `key`'s painted icon on `target`. Returns false (and leaves target alone) when there is
-- no sheet yet or no cell for that key, so the caller keeps its emoji.
function IconConfig.apply(target: ImageLabel, key: string?): boolean
	local cell = if key then IconConfig.Cells[key] else nil
	if IconConfig.Image == "" or cell == nil or IconConfig.sheetOk == false then
		return false
	end
	local size = IconConfig.Cell - IconConfig.Inset * 2
	target.Image = IconConfig.Image
	target.ImageRectOffset = Vector2.new(
		(cell % IconConfig.Columns) * IconConfig.Cell + IconConfig.Inset,
		(cell // IconConfig.Columns) * IconConfig.Cell + IconConfig.Inset
	)
	target.ImageRectSize = Vector2.new(size, size)
	target.ScaleType = Enum.ScaleType.Fit
	return true
end

function IconConfig.has(key: string?): boolean
	return IconConfig.Image ~= "" and IconConfig.sheetOk ~= false and key ~= nil and IconConfig.Cells[key] ~= nil
end

return IconConfig

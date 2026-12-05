--!strict
-- The armour grade ladder (DANA docs/concept/grades-visual-ladder.md; Orel 12-05 "consider Nir's grades";
-- picks page "grade look" = preview B for Orel and Nir). One ladder, Nir's RarityConfig ids Common..
-- Legendary. Look B grows by PIECE COUNT and FINISH, never by scaling a piece (MAX 12-05):
--   Common = the body only; Uncommon = + forearms / boots; Rare = + chest / knees / shins, seams painted;
--   Epic = the full set, seams glowing at half; Legendary = + helmet, cloak, gold trims, the full mask
--   (seams + core points + runes), sparkles. Which piece starts at which grade is per-set DATA (MinGrade).
-- A worn slot shows the WEARER's class set at the grade of what fills the slot:
--   body armour ("Armor"): the equipped item's grade, else the forge grade (ArmorLevel 1-5 = Common..
--   Legendary; 0 = Common); Helmet / Cape / Shield / Weapon: an equipped item only (none = not shown);
--   Amulet / Ring: UI only. A legend-set piece (GearConfig item.Set, "Boss", above the ladder) keeps its
--   own model (GearWorn) and the class pieces of that slot are left off.
-- The grade colour never touches the body (UI only). A class with no entry in Classes is untouched (its
-- loot keeps Nir's models; the Warrior benchmark keeps StormguardV2): the ladder turns on per class with
-- data only, once ARI's graded set is in (Tank first).

local RarityConfig = require(script.Parent.RarityConfig)

export type GradeId = RarityConfig.TierId

export type Grade = {
	Rank: number, -- 1 = Common ... 5 = Legendary (a piece shows when its slot's Rank >= its MinGrade's)
	Mask: "None" | "Seams" | "Full", -- which of the class's Surfaces templates the pieces wear
	Emissive: number, -- x the set's EmissiveStrength (0 = seams painted only, no glow)
	Runes: boolean, -- the core points + runes (in the Full mask; also a character attribute for class FX)
	Sparkles: boolean, -- the set sparkles + weapon aura (character attribute for the class FX)
}

export type ClassGrades = {
	Set: string, -- an ArmorSetConfig.Sets entry, authored complete (Legendary: every piece, gold trims)
	-- the set's Items -> the gear slot whose grade they follow ("Armor" body, "Helmet", "Cape", "Shield");
	-- an unlisted item = "Armor"
	ItemSlots: { [string]: string },
	-- the lowest grade an item (by Items name) or a single piece (by piece Model, wins) shows at;
	-- unlisted = Epic (the full set). Common shows nothing of the set (the body only).
	MinGrade: { [string]: GradeId },
	-- SurfaceAppearance templates per mask (ServerStorage.Models.Surfaces.<name>): None = seams painted in
	-- the ColorMap, no emissive; Seams = Mask_Seams; Full = Mask_Full (seams + core points + runes)
	Surfaces: { None: string, Seams: string, Full: string },
}

local ArmorGradeConfig = {
	Enabled = true,
	-- Studio only: workspace attribute 1-5 (or a grade id) = every slot of every graded class at that
	-- grade, loot or not (QUINN's grade picker; live servers ignore it)
	OverrideAttribute = "ArmorGradeOverride",
	ForgeAttribute = "ArmorLevel", -- player attribute (HubService), the body-armour fallback
	Ladder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { GradeId },
	DefaultMinGrade = "Epic" :: GradeId,
	Grades = {
		Common = { Rank = 1, Mask = "None", Emissive = 0, Runes = false, Sparkles = false },
		Uncommon = { Rank = 2, Mask = "None", Emissive = 0, Runes = false, Sparkles = false },
		Rare = { Rank = 3, Mask = "None", Emissive = 0, Runes = false, Sparkles = false }, -- painted seams
		Epic = { Rank = 4, Mask = "Seams", Emissive = 0.5, Runes = false, Sparkles = false }, -- half glow
		Legendary = { Rank = 5, Mask = "Full", Emissive = 1, Runes = true, Sparkles = true },
	} :: { [string]: Grade },
	BodySlot = "Armor", -- falls back to the forge grade
	LootOnlySlots = { "Helmet", "Cape", "Shield", "Weapon" }, -- Amulet / Ring: UI only
	-- character attributes the client FX read: GradeAttributePrefix .. slot = grade id ("" = none)
	GradeAttributePrefix = "ArmorGrade_",
	-- Per class (empty = the ladder is off for it). Tank first, from ARI's graded void set, e.g.:
	--   Tank = { Set = "TankVoidV2",
	--     ItemSlots = { Helmet = "Helmet", Cape = "Cape" },
	--     MinGrade = { Bracers = "Uncommon", Boots = "Uncommon", Chest = "Rare", Knees = "Rare",
	--       Shins = "Rare", Helmet = "Legendary", Cape = "Legendary", Trim_Gold = "Legendary" },
	--     Surfaces = { None = "TankVoidV2_Painted", Seams = "TankVoidV2_Seams", Full = "TankVoidV2_Full" } },
	Classes = {} :: { [string]: ClassGrades },
}

-- Is the ladder on for this class (its graded set data is filled in)?
function ArmorGradeConfig.covers(class: unknown): boolean
	return ArmorGradeConfig.Enabled and type(class) == "string" and ArmorGradeConfig.Classes[class] ~= nil
end

-- The grade id for a ladder rank 1-5 (clamped), or for an id; nil for anything else.
function ArmorGradeConfig.grade(value: unknown): GradeId?
	if type(value) == "number" then
		local ladder = ArmorGradeConfig.Ladder
		return ladder[math.clamp(math.floor(value), 1, #ladder)]
	elseif type(value) == "string" and ArmorGradeConfig.Grades[value] then
		return value :: GradeId
	end
	return nil
end

-- The forge grade from ArmorLevel (0 or 1 = Common ... 5+ = Legendary).
function ArmorGradeConfig.forgeGrade(level: unknown): GradeId
	return ArmorGradeConfig.grade(if type(level) == "number" then math.max(level, 1) else 1) :: GradeId
end

-- An equipped item's grade: its Rarity on the ladder (Boss counts as Legendary); a legend-set piece
-- (item.Set) or no item = nil.
function ArmorGradeConfig.itemGrade(item: { Rarity: string?, Set: string? }?): GradeId?
	if not item or item.Set then
		return nil
	end
	if item.Rarity == "Boss" then
		return "Legendary"
	end
	return ArmorGradeConfig.grade(item.Rarity)
end

-- The grade a slot shows: a legend-set piece = nil; else override (QA) > the item in it > the forge
-- grade (body only) > nil.
function ArmorGradeConfig.slotGrade(
	slot: string,
	item: { Rarity: string?, Set: string? }?,
	forgeLevel: unknown,
	override: unknown
): GradeId?
	if item and item.Set then
		return nil
	end
	local forced = ArmorGradeConfig.grade(override)
	if forced and (slot == ArmorGradeConfig.BodySlot or table.find(ArmorGradeConfig.LootOnlySlots, slot)) then
		return forced
	end
	local own = ArmorGradeConfig.itemGrade(item)
	if own then
		return own
	end
	if slot == ArmorGradeConfig.BodySlot then
		return ArmorGradeConfig.forgeGrade(forgeLevel)
	end
	return nil
end

-- Does a piece show at this grade? (piece Model first, then its item, then DefaultMinGrade)
function ArmorGradeConfig.shows(spec: ClassGrades, itemName: string, pieceModel: string, grade: GradeId): boolean
	local min = spec.MinGrade[pieceModel] or spec.MinGrade[itemName] or ArmorGradeConfig.DefaultMinGrade
	return ArmorGradeConfig.Grades[grade].Rank >= ArmorGradeConfig.Grades[min].Rank
end

return ArmorGradeConfig

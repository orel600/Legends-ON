--!strict
-- The armour grade ladder (DANA docs/concept/grades-visual-ladder.md section 7, 8ce6e74; picks page
-- "grade look" = preview B for Orel and Nir). One ladder, Nir's RarityConfig ids Common..Legendary.
-- Look B grows by PIECE COUNT and FINISH, never by scaling a piece (MAX 12-05):
--   Common = the body only; Uncommon = + forearms / boots; Rare = + chest / knees / shins, seams painted;
--   Epic = the full set, seams glowing at half; Legendary = + helmet, cloak, gold trims (gold palette),
--   the full mask (seams + core points + runes), sparkles.
-- Which piece enters at which group is per-set DATA: ArmorSetConfig.Sets.<Set>.Grades.<Group> = pieces
-- (a piece in no group = Epic, the full set).
-- A worn slot shows the WEARER's class set at the grade of what fills the slot:
--   a loot item: its own grade's finish, and its slot's pieces show whatever their group (a Rare loot
--   helmet on an Uncommon hero shows the helmet, Rare finish); body armour ("Armor") pieces follow the
--   item's grade groups;
--   no loot: the forge grade (ArmorLevel 1-5 = Common..Legendary; 0 = Common) for the ForgeSlots (body,
--   and helmet / cloak, which only show at Legendary by their group); Weapon / Shield: loot only;
--   Amulet / Ring: UI only. A legend-set piece (GearConfig item.Set, "Boss", above the ladder) keeps its
--   own model (GearWorn) and the class pieces of that slot are left off.
-- The grade colour never touches the body (UI only), except the Legendary gold trims. A class with no
-- entry in Classes is untouched (its loot keeps Nir's models); a BenchmarkOnly class is graded only while
-- its benchmark look is on (BenchmarkLookConfig.onFor).

local Bench = require(script.Parent.BenchmarkLookConfig)
local RarityConfig = require(script.Parent.RarityConfig)

export type GradeId = RarityConfig.TierId
export type Finish = "None" | "Seams" | "Full"

export type Grade = {
	Rank: number, -- 1 = Common ... 5 = Legendary
	Groups: { string }, -- the set's piece groups shown (ArmorSetConfig Sets.<Set>.Grades)
	Mask: Finish, -- which finish the pieces wear (ClassGrades.Finishes)
	EmissiveStrength: number, -- x the set's Build.EmissiveStrength (0 = seams painted only, no glow)
	GoldTrim: boolean, -- the gold palette (the Full finish's ColorMap) + gold trim pieces
	Sparkles: boolean, -- the set sparkles + weapon aura (character attribute for the class FX)
}

-- One finish: the SurfaceAppearance template cloned onto every piece (ServerStorage.Models.Surfaces.
-- <Template>, assets/models/Surfaces/<Template>.rbxmx, ARI); without it, the maps by id at runtime
-- (refused on most servers: then the set's base surface stays, one note).
export type FinishSpec = { Template: string, ColorMap: string, EmissiveMask: string }

export type ClassGrades = {
	Set: string, -- an ArmorSetConfig.Sets entry with Grades, authored complete at Legendary
	-- graded only while BenchmarkLookConfig.onFor(class) (the set rides the benchmark body)
	BenchmarkOnly: boolean,
	-- the set's Items -> the gear slot whose grade they follow; an unlisted item = "Armor" (body)
	ItemSlots: { [string]: string },
	-- the class weapon's detail (the Tank's rod checker) shows from this grade of the Weapon slot; below
	-- it the weapon is plain (PlainWeaponColor). nil = always detailed.
	WeaponDetailFrom: GradeId?,
	Finishes: { None: FinishSpec, Seams: FinishSpec, Full: FinishSpec },
}

local ArmorGradeConfig = {
	Enabled = true,
	-- Studio only: workspace attribute 1-5 (or a grade id) = every slot of every graded class at that
	-- grade, loot or not (QUINN's grade picker; live servers ignore it)
	OverrideAttribute = "ArmorGradeOverride",
	ForgeAttribute = "ArmorLevel", -- player attribute (HubService)
	Ladder = { "Common", "Uncommon", "Rare", "Epic", "Legendary" } :: { GradeId },
	DefaultGroup = "Epic", -- a set piece listed in no group
	Grades = {
		Common = { Rank = 1, Groups = {}, Mask = "None", EmissiveStrength = 0, GoldTrim = false, Sparkles = false },
		Uncommon = {
			Rank = 2,
			Groups = { "Uncommon" },
			Mask = "None",
			EmissiveStrength = 0,
			GoldTrim = false,
			Sparkles = false,
		},
		Rare = { -- painted seams
			Rank = 3,
			Groups = { "Uncommon", "Rare" },
			Mask = "None",
			EmissiveStrength = 0,
			GoldTrim = false,
			Sparkles = false,
		},
		Epic = { -- half glow (DANA: 1 if the preview shows Epic at full glow)
			Rank = 4,
			Groups = { "Uncommon", "Rare", "Epic" },
			Mask = "Seams",
			EmissiveStrength = 0.5,
			GoldTrim = false,
			Sparkles = true, -- (DANA G0, preview B: the glints start at Epic)
		},
		Legendary = {
			Rank = 5,
			Groups = { "Uncommon", "Rare", "Epic", "Legendary" },
			Mask = "Full",
			EmissiveStrength = 1,
			GoldTrim = true,
			Sparkles = true,
		},
	} :: { [string]: Grade },
	BodySlot = "Armor",
	Slots = { "Armor", "Helmet", "Cape", "Shield", "Weapon" }, -- Amulet / Ring: UI only
	ForgeSlots = { "Armor", "Helmet", "Cape" }, -- no loot: the forge grade (helmet / cloak by their group)
	-- character attributes the client FX read: GradeAttributePrefix .. slot = grade id ("" = none), and
	-- SparklesAttribute = true while any worn slot's grade has Sparkles
	GradeAttributePrefix = "ArmorGrade_",
	SparklesAttribute = "ArmorGradeSparkles",
	PlainWeaponColor = Color3.fromHex("1A1620"), -- a class weapon below its WeaponDetailFrom (DANA)
	Classes = {
		-- Tank: ARI's ClaudeV2 on the Benchmark A body (art/tank-bench-a @ 90c7258, tank-benchA-ids.json);
		-- finishes = ARI's Surfaces rbxmx (assets/models/Surfaces/ClaudeV2_*), ids for the runtime fallback.
		Tank = {
			Set = "ClaudeV2",
			BenchmarkOnly = true,
			ItemSlots = { Helmet = "Helmet", Cloak = "Cape" },
			WeaponDetailFrom = "Rare", -- (DANA ladder 0e2eb3b: plain dark heads at Common / Uncommon)
			Finishes = {
				None = { Template = "ClaudeV2_Painted", ColorMap = "110747252430101", EmissiveMask = "" },
				Seams = {
					Template = "ClaudeV2_Seams",
					ColorMap = "110747252430101", -- Set_ClaudeV2_palette
					EmissiveMask = "121748507732258", -- Set_ClaudeV2_Mask_Seams
				},
				-- INTERIM (MAX 12-05): no gold until ARI's thin-gold palette (art/tank-bench-a @ 2a00661)
				-- lands; ClaudeV2_Full still carries the old thick-band palette_gold. The base ClaudeV2
				-- template = base palette + the set's emissive mask (seams + core rune), i.e. the full glow.
				-- Then back to Template "ClaudeV2_Full" with the new ids.
				Full = {
					Template = "ClaudeV2",
					ColorMap = "110747252430101", -- Set_ClaudeV2_palette
					EmissiveMask = "85009625679318", -- Set_ClaudeV2_Mask_Full
				},
			},
		},
	} :: { [string]: ClassGrades },
}

-- Is the ladder on for this class now (its graded set data is in, and its benchmark look is on if the
-- set rides the benchmark body)?
function ArmorGradeConfig.covers(class: unknown): boolean
	if not ArmorGradeConfig.Enabled or type(class) ~= "string" then
		return false
	end
	local spec = ArmorGradeConfig.Classes[class]
	return spec ~= nil and (not spec.BenchmarkOnly or Bench.onFor(class))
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

export type SlotGrade = { grade: GradeId, loot: boolean }

-- What a slot shows: a legend-set piece = nil; else override (QA, as forge) > the item in it (loot) >
-- the forge grade (ForgeSlots) > nil.
function ArmorGradeConfig.slotGrade(
	slot: string,
	item: { Rarity: string?, Set: string? }?,
	forgeLevel: unknown,
	override: unknown
): SlotGrade?
	if item and item.Set then
		return nil
	end
	local forced = ArmorGradeConfig.grade(override)
	if forced then
		return { grade = forced, loot = false }
	end
	local own = ArmorGradeConfig.itemGrade(item)
	if own then
		return { grade = own, loot = true }
	end
	if table.find(ArmorGradeConfig.ForgeSlots, slot) then
		return { grade = ArmorGradeConfig.forgeGrade(forgeLevel), loot = false }
	end
	return nil
end

-- The group a set piece enters at (Grades lists piece Models per group; none = DefaultGroup).
function ArmorGradeConfig.groupOf(setGrades: { [string]: { string } }?, pieceModel: string): string
	if setGrades then
		for group, pieces in setGrades do
			if table.find(pieces, pieceModel) then
				return group
			end
		end
	end
	return ArmorGradeConfig.DefaultGroup
end

-- Does a piece show in a slot at this grade? A body-slot piece (or any forge-filled slot) by its group;
-- a loot item outside the body slot always shows in its slot (DANA 7.3).
function ArmorGradeConfig.shows(group: string, slot: string, at: SlotGrade): boolean
	if at.loot and slot ~= ArmorGradeConfig.BodySlot then
		return true
	end
	return table.find(ArmorGradeConfig.Grades[at.grade].Groups, group) ~= nil
end

return ArmorGradeConfig

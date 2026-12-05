--!strict
-- What ServerStorage.Models must contain, in ONE place, plus one line at server start saying whether
-- it does. CLAUDE.md rule 13: a model that no file recreates vanishes on the next rebuild, and the
-- game then falls back to its placeholder look without a word - "it looks fine" is not acceptance.
--   at start : ModelInventory.report() prints exactly one grep-able line,
--              "[Models] all 49 of 49 expected models are in ServerStorage.Models"
--              or "[Models] MISSING 2 of 49 ...: Models.Characters.TankRig (its static model is
--              used); Models.Props.DeadTree (the code-built tree is used)".
--   at use   : ModelInventory.note(key, message) warns the FIRST time something really falls back
--              while playing, never once per spawn.
-- The expected list is built from the configs that already name these models, so it cannot drift:
-- WaveConfig.CreatureTypes minus the types that wear a cousin's model (ModelSwapConfig
-- .CreatureVisualOf: an OPTIONAL own model is not a missing one), ModelSwapConfig (characters,
-- rigged visuals, weapons, the arrow),
-- ArmorSetConfig (every worn set's pieces) and RoomLookConfig (the dead-tree prop). Validator reads
-- the same list for its structural checks (class, PrimaryPart, feet pivot), so names live only here.
-- It must run AFTER the five weapon builders (they create their weapon at server start when the
-- place has no imported one), and it warns on live servers too, not only in Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ArmorSetConfig = require(ReplicatedStorage.Shared.Config.ArmorSetConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local RoomLookConfig = require(ReplicatedStorage.Shared.Config.RoomLookConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)

-- One model the game looks for in the place.
export type Entry = {
	Path: { string }, -- folders under ServerStorage.Models, e.g. { "ArmorSets", "Claude" }
	Name: string,
	What: string, -- plain words: what it is
	Fallback: string, -- what the game uses instead when it is not there
	NeedsPrimaryPart: boolean,
	FeetPivot: boolean, -- its pivot must sit at the bottom of its box (character models)
	AllowBasePart: boolean, -- a single Part is fine too (props, armour pieces)
	-- true = the game has another model for this slot by design, so its absence is NOT a miss. It
	-- stays in the list so that when someone does import it, it is still checked for class, pivot
	-- and PrimaryPart (Validator) instead of being used unexamined.
	Optional: boolean,
	-- folders under ServerStorage looked in BEFORE Path (the game's own lookup order), e.g. the
	-- Rojo-mapped { "ArmorSetTemplates", "Stormguard" } ahead of the Studio-only Models.ArmorSets
	First: { string }?,
}

local ModelInventory = {}

local LINE = "[Models]"

local function sortedKeys(map: { [string]: any }): { string }
	local keys: { string } = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys) -- a deterministic line: QA reads and compares it
	return keys
end

local function entry(
	path: { string },
	name: string,
	what: string,
	fallback: string,
	needsPrimaryPart: boolean,
	feetPivot: boolean,
	allowBasePart: boolean
): Entry
	return {
		Path = path,
		Name = name,
		What = what,
		Fallback = fallback,
		NeedsPrimaryPart = needsPrimaryPart,
		FeetPivot = feetPivot,
		AllowBasePart = allowBasePart,
		Optional = false, -- the caller sets it where a slot has a model of its own by design
	}
end

local function build(): { Entry }
	local list: { Entry } = {}

	-- Creatures: the types that need a model of their OWN (ModelSwap looks them up by type id).
	-- A stage 2 / 3 type listed in ModelSwapConfig.CreatureVisualOf wears its stage 1 cousin's model
	-- on purpose, and that cousin is already in this list, so its own model is optional: expecting one
	-- put 18 permanent "MISSING" entries in the one line whose whole job is to make a REAL fallback
	-- visible (Nir's W11-W28, 2.12). A model named after the type itself still wins when it is there.
	local cousinOf = ModelSwapConfig.CreatureVisualOf :: { [string]: string }
	for _, typeId in sortedKeys(WaveConfig.CreatureTypes :: any) do
		local cousin = cousinOf[typeId]
		local item = entry(
			{ ModelSwapConfig.CreaturesFolder },
			typeId,
			`creature {typeId}`,
			if cousin then `its cousin {cousin}'s model` else "its placeholder box",
			false,
			false,
			false
		)
		-- Optional, not dropped: ModelSwap prefers a model named after the type when one appears, so
		-- an imported Creatures.W11 must still be checked for class and pivot - it just is not a miss
		-- while it is absent, which is the normal state.
		item.Optional = cousin ~= nil
		table.insert(list, item)
	end

	-- Characters: the static model per kit, plus its rigged visual where that kit's flag is on.
	local characterNames = ModelSwapConfig.CharacterModelNames :: { [string]: string }
	local riggedOn = ModelSwapConfig.RiggedVisuals :: { [string]: boolean }
	local riggedNames = ModelSwapConfig.RiggedModelNames :: { [string]: string }
	for _, kit in sortedKeys(characterNames) do
		local static = characterNames[kit]
		table.insert(
			list,
			entry(
				{ ModelSwapConfig.CharactersFolder },
				static,
				`the {kit}'s character model`,
				"the default avatar look",
				true,
				true,
				false
			)
		)
		local rig = if riggedOn[kit] then riggedNames[kit] or static else nil
		if rig and rig ~= static then
			table.insert(
				list,
				entry(
					{ ModelSwapConfig.CharactersFolder },
					rig,
					`the {kit}'s rigged visual`,
					`its static model ({static})`,
					false, -- a rig is a MeshPart with bones under a Model: no PrimaryPart needed
					false,
					false
				)
			)
		end
	end

	-- Weapons. Five of these are BUILT at server start when the place has no imported one
	-- (Stormrend, the bow / quiver, the maces, the staff, the hooked blades), so one missing here
	-- after the builders ran means the builder itself did not produce it.
	local weaponsByKit = (ModelSwapConfig.WeaponAttach :: any) :: { [string]: { { Weapon: string } } }
	local seen: { [string]: boolean } = {}
	for _, kit in sortedKeys(weaponsByKit) do
		for _, weapon in weaponsByKit[kit] do
			if not seen[weapon.Weapon] then
				seen[weapon.Weapon] = true
				table.insert(
					list,
					entry(
						{ ModelSwapConfig.WeaponsFolder },
						weapon.Weapon,
						`the {kit}'s {weapon.Weapon}`,
						"the placeholder weapon",
						true,
						false,
						false
					)
				)
			end
		end
	end

	-- The archer's arrow (the server copies the Projectiles folder to ReplicatedStorage at start).
	table.insert(
		list,
		entry(
			{ ModelSwapConfig.ProjectilesFolder },
			ModelSwapConfig.ArrowModelName,
			"the archer's arrow",
			"the neon placeholder arrow",
			true,
			false,
			false
		)
	)

	-- Every piece of every worn armour set.
	local worn = ArmorSetConfig.Worn :: { [string]: string? }
	local setsSeen: { [string]: boolean } = {}
	for _, kit in sortedKeys(worn) do
		local setName = worn[kit]
		local set = if setName then ArmorSetConfig.Sets[setName] else nil
		if setName and set and not setsSeen[setName] then
			setsSeen[setName] = true
			for _, itemName in set.Equip do
				for _, piece in set.Items[itemName] or {} do
					local item = entry(
						{ ArmorSetConfig.Folder, setName },
						piece.Model,
						`armour piece {itemName}/{piece.Model} of set {setName} ({kit})`,
						"that piece is simply not worn",
						false,
						false,
						true
					)
					item.First = { ArmorSetConfig.TemplatesFolder, setName } -- (ArmorMount's order)
					table.insert(list, item)
				end
			end
		end
	end

	-- The dead-tree prop (rooms fall back to the code-built tree).
	local trees = RoomLookConfig.Trees
	table.insert(
		list,
		entry(
			{ trees.PropsFolder },
			trees.Template,
			"the dead-tree prop",
			"the code-built placeholder tree",
			false,
			false,
			true
		)
	)

	return list
end

local expected: { Entry }? = nil

-- Every model the game expects in the place, in a stable order.
function ModelInventory.expected(): { Entry }
	local list = expected
	if not list then
		list = build()
		expected = list
	end
	return list
end

local function under(root: Instance?, folders: { string }, name: string): Instance?
	local current = root
	for _, folder in folders do
		current = if current then current:FindFirstChild(folder) else nil
	end
	return if current then current:FindFirstChild(name) else nil
end

-- "ServerStorage.Models.Characters.TankRig" (or the First path, when the item is found there)
function ModelInventory.pathText(item: Entry): string
	local first = item.First
	local inFirst = first ~= nil and under(ServerStorage, first, item.Name) ~= nil
	local parts = if inFirst then { "ServerStorage" } else { "ServerStorage", ModelSwapConfig.RootFolder }
	for _, name in (if inFirst and first then first else item.Path) do
		table.insert(parts, name)
	end
	table.insert(parts, item.Name)
	return table.concat(parts, ".")
end

-- The instance at that path, whatever its class (nil = nothing there).
function ModelInventory.instance(item: Entry): Instance?
	local found = if item.First then under(ServerStorage, item.First, item.Name) else nil
	return found or under(ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder), item.Path, item.Name)
end

-- Is what we found something the game can actually use for this entry?
function ModelInventory.isUsable(item: Entry, found: Instance): boolean
	return found:IsA("Model") or (item.AllowBasePart and found:IsA("BasePart"))
end

-- One line at server start: everything present, or what is missing and what the game uses instead.
-- Returns how many are missing (0 = all there). Call it AFTER the weapon builders have run.
function ModelInventory.report(): number
	local missing: { string } = {}
	-- An Optional entry that is simply absent is not counted at all: it is neither missing nor a
	-- model the place is expected to have, so it must not swell the "x of y" either.
	local wanted = 0
	for _, item in ModelInventory.expected() do
		local found = ModelInventory.instance(item)
		if item.Optional and not found then
			continue
		end
		wanted += 1
		if not found or not ModelInventory.isUsable(item, found) then
			table.insert(missing, `{ModelInventory.pathText(item)} ({item.Fallback})`)
		end
	end
	if #missing == 0 then
		print(`{LINE} all {wanted} of {wanted} expected models are in ServerStorage.{ModelSwapConfig.RootFolder}`)
	else
		warn(
			`{LINE} MISSING {#missing} of {wanted} expected models in ServerStorage.{ModelSwapConfig.RootFolder}: {table.concat(
				missing,
				"; "
			)}`
		)
	end
	return #missing
end

-- A real fallback while playing: one warning the first time per `key`, never one per spawn.
-- (The startup line is the inventory; this says that something actually used the fallback.)
local noted: { [string]: boolean } = {}

function ModelInventory.note(key: string, message: string)
	if noted[key] then
		return
	end
	noted[key] = true
	warn(`{LINE} {message}`)
end

return ModelInventory

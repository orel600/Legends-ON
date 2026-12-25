--!strict
-- Special gear (GearConfig): the Armory in town, crafting, equipping, the visible pieces, and the
-- powers. Server only, no new remote: every display has a ProximityPrompt (client GearPrompt only
-- rewrites its text per player). Tap an item you do not own = craft it (and equip it); tap an
-- owned one = equip it; tap the equipped one = take it off.
-- Saved: data.Gear = { Owned = { [id] = true }, Equipped = { [slot] = id } } (made on load if missing).
-- Trophies: data.WildTrophies = { [id] = count } (shared with thread "Noelle 2"'s WildEliteService).
-- Player attributes for the client: Gear_<Slot> = equipped id or "", GearOwned = "id,id,...",
-- Trophy_<id> = count, Barrier / BarrierMax = current / full barrier points.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local GatherService = require(script.Parent.GatherService)
local GearModels = require(script.Parent.GearModels)
local GearWorn = require(script.Parent.GearWorn)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local StatusService = require(script.Parent.StatusService)
local TownProps = require(script.Parent.TownProps)
local PromptGuard = require(script.Parent.PromptGuard)

type Item = GearConfig.Item
type Combatant = HealthService.Combatant

local Items = GearConfig.Items
local LOOT_RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5 }
local FOLDER = "SpecialGear"
local WEAPON_FX = "GearWeaponFx"
local DECOR: TownProps.PartOpts = { decor = true }
local DECOR_NOCOLLIDE: TownProps.PartOpts = { decor = true, collide = false }

local GearService = {}

local V3 = Vector3.new
local C3 = Color3.fromRGB

local hitCount: { [Player]: number } = {}
local HIT_SLOTS = { "Helmet", "Armor", "Cape", "Amulet", "Ring" }
local lastHurt: { [Player]: number } = {}
local barrier: { [Player]: { points: number, brokeAt: number } } = {}

-- ===== Saved data =====

type GearData = { Owned: { [string]: boolean }, Equipped: { [string]: string } }

local function gearOf(player: Player): GearData?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.Gear) ~= "table" then
		data.Gear = {}
	end
	if type(data.Gear.Owned) ~= "table" then
		data.Gear.Owned = {}
	end
	if type(data.Gear.Equipped) ~= "table" then
		data.Gear.Equipped = {}
	end
	return data.Gear
end

local function trophiesOf(player: Player): { [string]: number }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.WildTrophies) ~= "table" then
		data.WildTrophies = {}
	end
	return data.WildTrophies
end

local function equipped(player: Player, slot: string): Item?
	local gear = gearOf(player)
	local id = if gear then gear.Equipped[slot] else nil
	return if id then Items[id] else nil
end

-- The legend set the player wears in full (helmet + chest + cape of one set), or nil.
local function fullSet(player: Player): GearConfig.Set?
	local gear = gearOf(player)
	if not gear then
		return nil
	end
	local helmet = gear.Equipped.Helmet
	local item = if helmet then Items[helmet] else nil
	local set = if item and item.Set then GearConfig.Sets[item.Set] else nil
	if not set then
		return nil
	end
	for slot, id in set.Pieces :: any do
		if gear.Equipped[slot] ~= id then
			return nil
		end
	end
	return set
end

-- Every worn piece's defence (chest, helmet, cape) plus the full-set bonus.
local function wornDefence(player: Player): { Item }
	local out: { Item } = {}
	for _, slot in { "Armor", "Helmet", "Cape", "Amulet", "Ring" } do
		local item = equipped(player, slot)
		if item then
			table.insert(out, item)
		end
	end
	local set = fullSet(player)
	if set then
		table.insert(out, set.Bonus)
	end
	return out
end

local function mirror(player: Player)
	local gear = gearOf(player)
	local trophies = trophiesOf(player)
	if not gear or not trophies then
		return
	end
	for _, slot in GearConfig.SlotOrder do
		player:SetAttribute(`Gear_{slot}`, gear.Equipped[slot] or "")
	end
	local set = fullSet(player)
	local setId = ""
	for id, s in GearConfig.Sets do
		if s == set then
			setId = id
		end
	end
	player:SetAttribute("GearSet", setId)
	local owned = {}
	for id in gear.Owned do
		table.insert(owned, id)
	end
	table.sort(owned)
	player:SetAttribute("GearOwned", table.concat(owned, ","))
	for _, id in GearConfig.TrophyOrder do
		player:SetAttribute(`Trophy_{id}`, trophies[id] or 0)
	end
end

-- For other services (e.g. drops): gives `count` of a trophy and updates the attributes.
function GearService.addTrophy(player: Player, id: string, count: number)
	local trophies = trophiesOf(player)
	if not trophies or not GearConfig.Trophies[id] or count <= 0 then
		return
	end
	trophies[id] = (trophies[id] or 0) + math.floor(count)
	mirror(player)
end

-- ===== Crafting =====

-- Wood, Stone and any other gathered item the cost names, as one table.
local function materialsOf(cost: GearConfig.Cost): { [string]: number }
	local out: { [string]: number } = {}
	if cost.Wood then
		out.Wood = cost.Wood
	end
	if cost.Stone then
		out.Stone = cost.Stone
	end
	for item, n in cost.Materials or {} do
		out[item] = n
	end
	return out
end

local function missingText(player: Player, cost: GearConfig.Cost): string?
	local data = PlayerData.get(player)
	local trophies = trophiesOf(player)
	if not data or not trophies then
		return nil
	end
	local missing: { string } = {}
	local coins = if type(data.Coins) == "number" then data.Coins else 0
	if cost.Coins and coins < cost.Coins then
		table.insert(missing, `{cost.Coins - coins} coins`)
	end
	for item, need in materialsOf(cost) do
		local have = GatherService.count(player, item)
		if have < need then
			table.insert(missing, `{need - have} {string.lower(item)}`)
		end
	end
	for _, id in GearConfig.TrophyOrder do
		local need = if cost.Trophies then cost.Trophies[id] else nil
		local have = trophies[id] or 0
		if need and have < need then
			table.insert(missing, `{need - have} {GearConfig.Trophies[id]}`)
		end
	end
	return if #missing > 0 then table.concat(missing, ", ") else ""
end

local function pay(player: Player, cost: GearConfig.Cost): boolean
	local trophies = trophiesOf(player)
	if not trophies then
		return false
	end
	-- everything was checked by missingText in the same frame (no yields), so this cannot half-fail
	local materials = materialsOf(cost)
	if cost.Coins and not RewardService.spendCoins(player, cost.Coins, "armory") then
		return false
	end
	if next(materials) and not GatherService.spend(player, materials) then
		RewardService.addCoins(player, cost.Coins or 0, "armory refund")
		return false
	end
	if cost.Trophies then
		for id, n in cost.Trophies do
			trophies[id] = (trophies[id] or 0) - n
		end
	end
	return true
end

local wear: (player: Player) -> ()

-- Crafts `id` if the player can (level, cost): pays, owns it, equips it. False = told why.
local function tryCraft(player: Player, gear: GearData, id: string, item: Item): boolean
	local name = item.Name
	local need = GearConfig.levelFor(item)
	local level = player:GetAttribute("Level") -- set by the server's LevelService only
	if need and (type(level) ~= "number" or level < need) then
		local text = string.gsub(GearConfig.Text.NeedLevel, "{level}", tostring(need))
		RewardService.notify(player, (string.gsub(text, "{name}", name)))
		return false
	end
	local missing = missingText(player, item.Cost)
	if missing == nil then
		RewardService.notify(player, GearConfig.Text.NotLoaded)
		return false
	elseif missing ~= "" then
		RewardService.notify(player, (string.gsub(GearConfig.Text.Missing, "{missing}", missing)))
		return false
	end
	if not pay(player, item.Cost) then
		return false
	end
	gear.Owned[id] = true
	gear.Equipped[item.Slot] = id
	RewardService.notify(player, (string.gsub(GearConfig.Text.Crafted, "{name}", name)))
	print(`[Gear] {player.Name} crafted {id}`)
	return true
end

local function onPrompt(player: Player, id: string)
	local item = Items[id]
	local gear = gearOf(player)
	if not item or not gear then
		RewardService.notify(player, GearConfig.Text.NotLoaded)
		return
	end
	local name = item.Name
	if gear.Owned[id] then
		if gear.Equipped[item.Slot] == id then
			gear.Equipped[item.Slot] = nil
			RewardService.notify(player, (string.gsub(GearConfig.Text.Removed, "{name}", name)))
		else
			gear.Equipped[item.Slot] = id
			RewardService.notify(player, (string.gsub(GearConfig.Text.Equipped, "{name}", name)))
		end
	elseif not tryCraft(player, gear, id, item) then
		return
	end
	if item.Slot == "Shield" then
		barrier[player] = nil -- a new shield starts full
	end
	mirror(player)
	wear(player)
end

local function setText(template: string, set: GearConfig.Set): string
	local text = string.gsub(template, "{name}", set.Name)
	return (string.gsub(text, "{bonus}", set.BonusText))
end

-- A legend-set stand: crafts the next missing piece (helmet, chest, cape); once all three are
-- owned it wears / takes off the whole set.
local function onSetPrompt(player: Player, setId: string)
	local set = GearConfig.Sets[setId]
	local gear = gearOf(player)
	if not set or not gear then
		RewardService.notify(player, GearConfig.Text.NotLoaded)
		return
	end
	local pieces = set.Pieces :: { [string]: string }
	local nextId: string? = nil
	for _, slot in GearConfig.SetPieceOrder do
		local id = pieces[slot]
		if id and not gear.Owned[id] then
			nextId = id
			break
		end
	end
	if nextId then
		local item = Items[nextId]
		if not item or not tryCraft(player, gear, nextId, item) then
			return
		end
		local complete = true
		for _, id in pieces do
			complete = complete and gear.Owned[id] == true
		end
		if complete then
			for slot, id in pieces do
				gear.Equipped[slot] = id
			end
			RewardService.notify(player, setText(GearConfig.Text.SetDone, set))
		end
	elseif fullSet(player) == set then
		for slot in pieces do
			gear.Equipped[slot] = nil
		end
		RewardService.notify(player, setText(GearConfig.Text.SetOff, set))
	else
		for slot, id in pieces do
			gear.Equipped[slot] = id
		end
		RewardService.notify(player, setText(GearConfig.Text.SetOn, set))
	end
	mirror(player)
	wear(player)
end

-- ===== Looks =====

local function weldTo(host: BasePart, p: BasePart, offset: CFrame)
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = host.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = host
	weld.Part1 = p
	weld.Parent = p
end

local function piece(
	folder: Instance,
	host: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local p = TownProps.part(folder, name, size, host.CFrame * offset, color, material, DECOR_NOCOLLIDE)
	weldTo(host, p, offset)
	return p
end

local function emitter(parent: Instance, color: Color3, rate: number, size: number, speed: number, life: number)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Rate = rate
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Parent = parent
	return e
end

local function buildArmor(folder: Instance, torso: BasePart, item: Item)
	local accent = item.Accent or item.Color
	local plate =
		piece(folder, torso, "Chest", V3(1.6, 1.7, 0.25), CFrame.new(0, 0.1, -0.55), item.Color, Enum.Material.Metal)
	piece(folder, torso, "Trim", V3(1.65, 0.18, 0.3), CFrame.new(0, -0.7, -0.56), accent, Enum.Material.Metal)
	for _, x in { -1, 1 } do
		piece(
			folder,
			torso,
			"Pauldron",
			V3(0.9, 0.45, 1.25),
			CFrame.new(x * 1.2, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-x * 18)),
			item.Color,
			Enum.Material.Metal
		)
		if item.Thorns then
			piece(
				folder,
				torso,
				"Spike",
				V3(0.18, 0.6, 0.18),
				CFrame.new(x * 1.35, 1.25, 0) * CFrame.Angles(0, 0, math.rad(-x * 25)),
				accent,
				Enum.Material.SmoothPlastic
			)
		end
	end
	if item.Rarity == "Legendary" then
		local gem =
			piece(folder, torso, "Gem", V3(0.35, 0.35, 0.2), CFrame.new(0, 0.3, -0.72), accent, Enum.Material.Neon)
		gem.CastShadow = false
	end
	return plate
end

-- A rigged hero body (ModelSwap) only wears pieces with a real imported model
-- (GearConfig.HeroWearsImportedOnly): the code-built loot looks are flat blocks on it (Asta 3, 5.12:
-- every Legendary-shield hero had a glowing yellow slab on its back).
local function heroRigged(character: Instance?): boolean
	local visual = if character then character:FindFirstChild(ModelSwapConfig.VisualName) else nil
	return visual ~= nil and visual:GetAttribute(ModelSwapConfig.RiggedAttribute) == true
end

local function standInHidden(character: Instance?, id: string?): boolean
	return GearConfig.HeroWearsImportedOnly and heroRigged(character) and not (id and GearModels.imported(id))
end

-- The real shield model on the back (GearModels), welded to the torso. False = no model imported.
local function shieldModel(folder: Instance, torso: BasePart, id: string, extra: number): boolean
	local model = GearModels.get(id)
	if not model then
		return false
	end
	local spot = GearConfig.ShieldBack
	local look = GearConfig.lookFor(id)
	local out = (if look then look.Out or 0 else 0) + extra
	local cf = torso.CFrame
		* CFrame.new(spot.Offset + Vector3.new(0, 0, out))
		* CFrame.Angles(0, 0, math.rad(spot.RollDegrees))
		* CFrame.Angles(0, math.pi, 0) -- the model's face (-Z) looks away from the back (+Z)
	model:PivotTo(cf)
	local handle = model.PrimaryPart :: BasePart
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = handle
	weld.Parent = handle
	model.Parent = folder
	return true
end

-- `extra` = studs farther out (over a worn cape, GearConfig.ShieldOverCape)
local function buildShield(folder: Instance, torso: BasePart, item: Item, id: string, extra: number)
	if shieldModel(folder, torso, id, extra) then
		return
	end
	local accent = item.Accent or item.Color
	local back = CFrame.new(0.25, -0.1, 0.75 + extra) * CFrame.Angles(0, 0, math.rad(12))
	piece(folder, torso, "Shield", V3(1.7, 2.1, 0.22), back, item.Color, Enum.Material.WoodPlanks)
	piece(folder, torso, "Rim", V3(1.85, 0.2, 0.26), back * CFrame.new(0, 1.0, 0), accent, Enum.Material.Metal)
	piece(folder, torso, "Rim", V3(1.85, 0.2, 0.26), back * CFrame.new(0, -1.0, 0), accent, Enum.Material.Metal)
	local boss =
		piece(folder, torso, "Boss", V3(0.55, 0.55, 0.3), back * CFrame.new(0, 0, 0.12), accent, Enum.Material.Metal)
	if item.Rarity ~= "Common" then
		boss.Material = Enum.Material.Neon
		boss.CastShadow = false
	end
end

-- Legendary glow (Nir 1.12): one invisible box round the torso emits rising gold motes, more for
-- each Legendary piece worn; a soft light only when the weapon has none (one light per hero).
local function legendAura(folder: Instance, torso: BasePart, count: number, lit: boolean)
	if count < 1 then
		return
	end
	local fx = GearLootConfig.LegendFx
	local box = piece(folder, torso, "LegendAura", V3(2.2, 2.6, 1.4), CFrame.new(0, -0.3, 0), fx.Color)
	box.Transparency = 1
	box.CastShadow = false
	local rate = math.min(fx.WornRate + (count - 1) * fx.WornRatePerPiece, fx.WornRateMax)
	local e = emitter(box, fx.Color, rate, fx.WornSize, 0.3, fx.WornLife)
	e.Name = "LegendAura"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.SpreadAngle = Vector2.new(15, 15)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = V3(0, fx.WornRise, 0)
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.LightInfluence = 0
	if not lit then
		local light = Instance.new("PointLight")
		light.Name = "LegendAura"
		light.Color = fx.Color
		light.Range = fx.WornLight.Range
		light.Brightness = fx.WornLight.Brightness
		light.Shadows = false
		light.Parent = box
	end
end

local function buildAura(folder: Instance, root: BasePart, item: Item)
	local look = GearConfig.Auras[item.Aura or ""]
	if not look then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "SkinAura"
	a0.Parent = root
	local e = emitter(a0, item.Color, look.Rate, look.Size, look.Speed, look.Lifetime)
	e.LightEmission = look.Light
	if item.Aura == "Snow" or item.Aura == "Leaves" then
		e.Acceleration = Vector3.new(0, -2, 0)
		a0.Position = Vector3.new(0, 2, 0)
	elseif item.Aura == "Embers" then
		e.Acceleration = Vector3.new(0, 3, 0)
		a0.Position = Vector3.new(0, -1.5, 0)
	end
	local top = Instance.new("Attachment")
	top.Name = "SkinTrailTop"
	top.Position = Vector3.new(0, 1, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "SkinTrailBottom"
	bottom.Position = Vector3.new(0, -1.5, 0)
	bottom.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(item.Color)
	trail.LightEmission = look.Light
	trail.Lifetime = 0.35
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.Parent = root
	-- everything made on the root is listed so a re-wear removes it
	for _, made in { a0, top, bottom, trail } do
		local tag = Instance.new("ObjectValue")
		tag.Name = "SkinPiece"
		tag.Value = made
		tag.Parent = folder
	end
end

-- The warrior's Stormrend wears the crafted sword's real model: Stormrend's own parts, lights and
-- particles are hidden (and given back on unequip), the model is welded to its Handle, so the
-- attack swings move it. The client skips Stormrend's lightning arcs while GearLook is set.
local GEAR_LOOK = "GearSwordLook"
local function dressSword(weapon: Instance, id: string?)
	local sword = weapon:FindFirstChild(StormrendConfig.ModelName)
	if not sword or not sword:IsA("Model") or not sword.PrimaryPart then
		return
	end
	local handle = sword.PrimaryPart :: BasePart
	local old = sword:FindFirstChild(GEAR_LOOK)
	if old then
		old:Destroy()
	end
	-- the sword sits inside KitWeapon (Character.KitWeapon.Stormrend): find the character above it
	local character = sword.Parent
	while character and not character:FindFirstChildOfClass("Humanoid") do
		character = character.Parent
	end
	-- a loot sword without a real model keeps the class weapon on a rigged hero (no flat stand-in)
	local model = if id and not standInHidden(character, id) then GearModels.get(id) else nil
	local hide = model ~= nil
	for _, d in sword:GetDescendants() do
		if d:IsA("BasePart") and d ~= handle then
			local saved = d:GetAttribute("GearSavedT")
			if hide and saved == nil then
				d:SetAttribute("GearSavedT", d.Transparency)
				d.Transparency = 1
			elseif not hide and type(saved) == "number" then
				d.Transparency = saved
				d:SetAttribute("GearSavedT", nil)
			end
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") then
			local saved = d:GetAttribute("GearSavedOn")
			if hide and saved == nil then
				d:SetAttribute("GearSavedOn", d.Enabled)
				d.Enabled = false
			elseif not hide and type(saved) == "boolean" then
				d.Enabled = saved
				d:SetAttribute("GearSavedOn", nil)
			end
		end
	end
	sword:SetAttribute("GearLook", if model then id else nil)
	if not model then
		return
	end
	model.Name = GEAR_LOOK
	-- The extra tilt was tuned for the plain R15 hand. A rigged hero's sword handle already sits on the
	-- tuned rig grip (ModelSwapConfig RigGrip*, PR 230), so adding the tilt on top bent every gear
	-- sword 50 deg out of the hand (Asta 3, 4.12: Cindermaw's Jaw at 53 up / 49 out, not 35 up / straight).
	local rigged = heroRigged(character)
	local turn = if rigged then Vector3.zero else GearConfig.HeldRotationDegrees
	model:PivotTo(handle.CFrame * CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z)))
	local grip = model.PrimaryPart :: BasePart
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = grip
	weld.Parent = grip
	model.Parent = sword
end

-- Glow + particles on the class weapon (KitWeapon, every class has one).
local function enchantWeapon(character: Model, item: Item?, id: string?)
	local weapon = character:FindFirstChild("KitWeapon")
	if not weapon then
		return
	end
	dressSword(weapon, if item then id else nil)
	for _, d in weapon:GetDescendants() do
		if d.Name == WEAPON_FX then
			d:Destroy()
		end
	end
	if not item then
		return
	end
	local biggest: BasePart? = nil
	-- with an Armory sword model on, the glow goes on the model (Stormrend's parts are hidden)
	local look = weapon:FindFirstChild(GEAR_LOOK, true)
	for _, d in (look or weapon):GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and (not biggest or d.Size.Magnitude > biggest.Size.Magnitude) then
			biggest = d
		end
	end
	if not biggest then
		return
	end
	local fx = Instance.new("Attachment")
	fx.Name = WEAPON_FX
	fx.Parent = biggest
	-- loot weapons glow by tier (thread "Gauche 5"): Common none, Uncommon faint ... Legendary full
	local rank = if item.Loot then (LOOT_RANK[item.Rarity] or 1) else 5
	if rank < 2 then
		return
	end
	local rate = if item.Rarity == "Legendary" then 14 elseif rank >= 4 then 9 else rank * 2
	local e = emitter(fx, item.Color, rate, 0.3, 1.5, 0.6)
	e.Name = WEAPON_FX
	if rank < 3 then
		return
	end
	local light = Instance.new("PointLight")
	light.Name = WEAPON_FX
	light.Color = item.Color
	light.Range = 7
	light.Brightness = if rank >= 4 then 1.2 else 0.6
	light.Parent = biggest
end

-- Phone budget (Asta 3, 01.12: a full Legendary hero had 5 lights + 5 emitters): gear keeps ONE
-- light per hero (the weapon's eye first, then the weapon glow, then the aura) and at most the
-- aura + one weapon emitter. Only gear effects are touched (worn pieces, gear folder, class weapon).
local function capFx(character: Model)
	local lights: { Light } = {}
	local emitters: { ParticleEmitter } = {}
	for _, name in { FOLDER, GearConfig.WornFolder, "KitWeapon" } do
		local holder = character:FindFirstChild(name)
		if holder then
			for _, d in holder:GetDescendants() do
				if d:IsA("Light") then
					table.insert(lights, d)
				elseif d:IsA("ParticleEmitter") then
					table.insert(emitters, d)
				end
			end
		end
	end
	local function lightRank(l: Light): number
		local parent = l.Parent
		if parent and parent.Name == "Eye" then
			return 3
		elseif l.Name == WEAPON_FX then
			return 2
		end
		return 1
	end
	local keep: Light? = nil
	for _, l in lights do
		if not keep or lightRank(l) > lightRank(keep :: Light) then
			keep = l
		end
	end
	for _, l in lights do
		if l ~= keep then
			l:Destroy()
		end
	end
	local aura, glint = false, false
	for _, e in emitters do
		aura = aura or e.Name == "LegendAura"
		glint = glint or (e.Parent ~= nil and (e.Parent :: Instance).Name == "Eye")
	end
	for _, e in emitters do
		local inEye = e.Parent ~= nil and (e.Parent :: Instance).Name == "Eye"
		if e.Name == "LegendAura" or inEye then
			continue
		end
		-- the aura replaces the small piece sparkles; an eye glint replaces the weapon sparks
		if (aura and e.Name == "LootSparkle") or (glint and e.Name == WEAPON_FX) or (aura and glint) then
			e:Destroy()
		end
	end
end

wear = function(player: Player)
	local character = player.Character
	local gear = gearOf(player)
	if not character or not gear then
		return
	end
	local old = character:FindFirstChild(FOLDER)
	if old then
		for _, tag in old:GetChildren() do
			if tag:IsA("ObjectValue") and tag.Value then
				tag.Value:Destroy()
			end
		end
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = character
	-- Studio only, the Warrior demo ("/dbg wfx demo"): the hero is shown bare, as approved (no gear
	-- pieces, auras or sword skin over him). Looks only: the barrier and stats below are unchanged.
	local bare = RunService:IsStudio()
		and ReplicatedStorage:GetAttribute("WarriorDemo") == true
		and player:GetAttribute("Class") == "Warrior"
	local torso = if bare then nil else character:FindFirstChild("UpperTorso")
	local root = if bare then nil else character:FindFirstChild("HumanoidRootPart")
	local armor = equipped(player, "Armor")
	local shield = equipped(player, "Shield")
	local skin = equipped(player, "Skin")
	if torso and torso:IsA("BasePart") then
		if armor and not armor.Set and not armor.Base and not standInHidden(character, nil) then
			buildArmor(folder, torso, armor) -- the old chest pieces keep their plate look
		end
		if shield and not standInHidden(character, gear.Equipped.Shield) then
			-- over the cape, not hidden under it (Asta 3, 01.12)
			local extra = if gear.Equipped.Cape then GearConfig.ShieldOverCape else 0
			if gear.Equipped.Cape then
				local capeKey = GearConfig.modelKey(gear.Equipped.Cape)
				local class = player:GetAttribute("Class")
				local share = GearConfig.ShieldCapeClassScale[class :: any] or 1
				extra += (GearConfig.ShieldCapeExtra[capeKey] or 0) * share
				if player:GetAttribute("Class") == "Tank" then
					extra += GearConfig.ShieldTankCapeExtra[capeKey] or 0
				end
			end
			buildShield(folder, torso, shield, gear.Equipped.Shield, extra)
		end
	end
	if root and root:IsA("BasePart") and skin then
		buildAura(folder, root, skin)
	end
	local weaponItem = equipped(player, "Weapon")
	enchantWeapon(character, if bare then nil else weaponItem, if bare then nil else gear.Equipped.Weapon)
	if torso and torso:IsA("BasePart") then
		local legends = 0
		for _, slot in { "Weapon", "Shield", "Helmet", "Armor", "Cape", "Amulet", "Ring" } do
			local worn = equipped(player, slot)
			if worn and worn.Rarity == "Legendary" then
				legends += 1
			end
		end
		-- enchantWeapon lights every crafted weapon and loot weapons from Rare up
		local lit = weaponItem ~= nil and (not weaponItem.Loot or (LOOT_RANK[weaponItem.Rarity] or 1) >= 3)
		legendAura(folder, torso, legends, lit)
	end
	local kit = player:GetAttribute("Class")
	GearWorn.dress(
		character,
		if bare
			then {}
			else {
				Helmet = gear.Equipped.Helmet,
				Armor = gear.Equipped.Armor,
				Cape = gear.Equipped.Cape,
				Amulet = gear.Equipped.Amulet,
			},
		if type(kit) == "string" then kit else nil
	)
	local combatant = HealthService.get(character)
	local maxHealth = if combatant then combatant.maxHealth else 100
	local max = if shield then math.floor((shield.BarrierShare or 0) * maxHealth) else 0
	player:SetAttribute("BarrierMax", max)
	if not barrier[player] then
		barrier[player] = { points = max, brokeAt = 0 }
	end
	player:SetAttribute("Barrier", math.min(barrier[player].points, max))
	capFx(character)
end

-- ===== Powers =====

-- Open world (wild camps, roaming monsters, training dummies) unless GearConfig.ArenaToo.
local function powersOn(model: Model?): boolean
	if GearConfig.ArenaToo or not model then
		return true
	end
	local room = model:GetAttribute("Room")
	return type(room) ~= "number" or room > WildConfig.FirstRoomId
end

-- The arena rooms are far east of the town (ArenaConfig.Origin); regen stays out of Orel's runs.
local function inArena(character: Model): boolean
	local at = character:GetPivot().Position
	return not GearConfig.ArenaToo and math.abs(at.X - ArenaConfig.Origin.X) < 300
end

local function flash(at: Vector3, color: Color3, size: number, seconds: number)
	if not GearConfig.Flashes then
		return -- (Orel 12.03: no pre-toolkit effects in combat; to be rebuilt with the new systems)
	end
	local p = TownProps.part(workspace, "GearFlash", Vector3.one * size, CFrame.new(at), color, Enum.Material.Neon, {
		shape = Enum.PartType.Ball,
		decor = true,
		collide = false,
		transparency = 0.35,
	})
	Debris:AddItem(p, seconds)
end

local function bolt(a: Vector3, b: Vector3, color: Color3)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return
	end
	local p = TownProps.part(
		workspace,
		"GearBolt",
		Vector3.new(0.25, 0.25, length),
		CFrame.lookAt((a + b) / 2, b),
		color,
		Enum.Material.Neon,
		DECOR_NOCOLLIDE
	)
	Debris:AddItem(p, 0.2)
end

local function rootPos(model: Model): Vector3?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function nearbyCreatures(from: Model, radius: number, limit: number): { Model }
	local center = rootPos(from)
	if not center then
		return {}
	end
	local found: { { model: Model, d: number } } = {}
	local folder = workspace:FindFirstChild("Creatures")
	if not folder then
		return {}
	end
	for _, m in folder:GetChildren() do
		if m ~= from and m:IsA("Model") then
			local c = HealthService.get(m)
			local p = rootPos(m)
			if c and c.alive and c.team ~= "Players" and p and (p - center).Magnitude <= radius then
				table.insert(found, { model = m, d = (p - center).Magnitude })
			end
		end
	end
	table.sort(found, function(x, y)
		return x.d < y.d
	end)
	local out = {}
	for i = 1, math.min(limit, #found) do
		out[i] = found[i].model
	end
	return out
end

local function extraHit(target: Model, amount: number, player: Player)
	local character = player.Character
	if amount <= 0 or not character then
		return
	end
	HealthService.applyDamage(target, amount, {
		attacker = character,
		attackerPlayer = player,
		lingering = true, -- no "direct": never re-triggers a power
		guardable = false, -- a lingering tick is never guarded (MAX 3.12), like MageService's
	})
end

local function burn(target: Model, total: number, player: Player, color: Color3)
	local ticks = GearConfig.BurnTicks
	local root = target:FindFirstChild("HumanoidRootPart")
	if root then
		local fire = emitter(root, color, 18, 0.5, 2, 0.5)
		fire.Acceleration = Vector3.new(0, 6, 0)
		Debris:AddItem(fire, ticks * GearConfig.BurnTickSeconds)
	end
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(GearConfig.BurnTickSeconds)
			local c = HealthService.get(target)
			if not c or not c.alive then
				return
			end
			extraHit(target, total / ticks, player)
		end
	end)
end

local function powers(item: Item, target: Combatant, amount: number, player: Player, n: number)
	local model = target.model
	local at = rootPos(model)
	if item.BurnShare then
		burn(model, amount * item.BurnShare, player, item.Color)
	end
	if item.SlowSeconds then
		StatusService.apply(model, "Slowed", item.SlowSeconds)
	end
	if item.FreezeEvery and n % item.FreezeEvery == 0 then
		local seconds = item.FreezeSeconds or 1
		StatusService.apply(model, "Rooted", seconds)
		StatusService.stagger(model, seconds)
		if at then
			flash(at, item.Color, 5, seconds)
		end
	end
	if item.LifeSteal and player.Character then
		local healed = HealthService.heal(player.Character, amount * item.LifeSteal)
		local mine = rootPos(player.Character)
		if healed > 0 and mine then
			flash(mine, item.Color, 1.2, 0.25)
		end
	end
	if item.ChainEvery and n % item.ChainEvery == 0 and at then
		local from = at
		for _, other in nearbyCreatures(model, GearConfig.ChainRadius, item.ChainTargets or 3) do
			local to = rootPos(other)
			if to then
				bolt(from, to, item.Color)
				from = to
				task.defer(extraHit, other, amount * (item.ChainShare or 0.5), player)
			end
		end
	end
	if item.BiteEvery and n % item.BiteEvery == 0 and at then
		flash(at, item.Accent or item.Color, 3, 0.2)
		task.defer(extraHit, model, amount * (item.BiteShare or 0.5), player)
	end
	if item.SplashShare and at then
		flash(at, item.Accent or item.Color, GearConfig.SplashRadius * 0.6, 0.15)
		for _, other in nearbyCreatures(model, GearConfig.SplashRadius, 6) do
			task.defer(extraHit, other, amount * item.SplashShare, player)
		end
	end
end

local function onHit(target: Combatant, amount: number, info: HealthService.DamageInfo)
	local player = info.attackerPlayer
	if not player or not info.direct or target.player or amount <= 0 then
		return
	end
	local item = equipped(player, "Weapon")
	local set = fullSet(player)
	-- loot gear (thread "Gauche 5"): helmets, capes, amulets and rings can carry hit powers too
	local extras: { Item } = {}
	for _, slot in HIT_SLOTS do
		local piece = equipped(player, slot)
		if piece and piece.Loot then
			table.insert(extras, piece)
		end
	end
	if (not item and not set and #extras == 0) or not powersOn(target.model) then
		return
	end
	hitCount[player] = (hitCount[player] or 0) + 1
	local n = hitCount[player]
	if item then
		powers(item, target, amount, player, n)
	end
	for _, piece in extras do
		powers(piece, target, amount, player, n)
	end
	if set then
		powers(set.Bonus, target, amount, player, n)
	end
end

-- Armor (less damage + thorns) and the shield barrier, against creature hits only.
-- Might (loot gear, thread "Gauche 5"): every worn piece's multiplier on your direct hits.
local function might(player: Player): number
	local m = 1
	for _, slot in GearConfig.SlotOrder do
		local piece = equipped(player, slot)
		if piece and piece.Might then
			m *= piece.Might
		end
	end
	return m
end

local function defend(target: Combatant, amount: number, info: HealthService.DamageInfo): number
	local attacker = info.attackerPlayer
	if attacker and not target.player and info.direct and amount > 0 and powersOn(target.model) then
		return amount * might(attacker)
	end
	local player = target.player
	if not player or info.attackerPlayer or not info.attacker or amount <= 0 then
		return amount
	end
	local source = HealthService.get(info.attacker)
	if not source or source.team == "Players" or not powersOn(info.attacker) then
		return amount
	end
	lastHurt[player] = os.clock()
	local thorns = 0
	for _, piece in wornDefence(player) do
		if piece.DamageTaken then
			amount *= piece.DamageTaken
		end
		thorns += piece.Thorns or 0
	end
	if thorns > 0 then
		local attacker = info.attacker
		task.defer(extraHit, attacker, amount * thorns, player)
	end
	local shield = equipped(player, "Shield")
	local state = barrier[player]
	if shield and state and state.points > 0 then
		local soaked = math.min(state.points, amount)
		state.points -= soaked
		amount -= soaked
		local at = rootPos(target.model)
		if at then
			flash(at, shield.Accent or shield.Color, 6, 0.12)
		end
		if state.points <= 0 then
			state.brokeAt = os.clock()
			if shield.BreakBlast and at then
				flash(at, shield.Accent or shield.Color, GearConfig.BlastRadius, 0.25)
				for _, other in nearbyCreatures(target.model, GearConfig.BlastRadius, 8) do
					task.defer(extraHit, other, shield.BreakBlast, player)
				end
			end
		end
		state.brokeAt = os.clock()
		player:SetAttribute("Barrier", math.floor(state.points))
	end
	return amount
end

-- Once a second: barrier refills after Recharge seconds without a hit; armor regen out of a fight.
local function tick()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local c = if character then HealthService.get(character) else nil
		if not c or not c.alive or c.downed then
			continue
		end
		local shield = equipped(player, "Shield")
		local state = barrier[player]
		if shield and state then
			local max = (shield.BarrierShare or 0) * c.maxHealth
			if state.points < max and now - state.brokeAt >= (shield.Recharge or 10) then
				state.points = max
				player:SetAttribute("Barrier", math.floor(max))
				local at = rootPos(character :: Model)
				if at then
					flash(at, shield.Accent or shield.Color, 6, 0.3)
				end
			end
		end
		local regen = 0
		for _, piece in wornDefence(player) do
			regen = math.max(regen, piece.Regen or 0)
		end
		if
			regen > 0
			and c.health < c.maxHealth
			and now - (lastHurt[player] or 0) >= GearConfig.RegenDelay
			and character
			and not inArena(character)
		then
			HealthService.heal(character, c.maxHealth * regen)
		end
	end
end

-- ===== The Armory =====

-- The real model on the rack, standing on the pedestal (sword point up, shield facing the lane).
local function modelOn(m: Model, top: CFrame, id: string, item: Item): BasePart?
	local model = GearModels.get(id)
	local look = GearConfig.Looks[id]
	if not model or not look then
		return nil
	end
	local lift = if item.Slot == "Weapon"
		then (look.GripShare or 0.15) * look.Length + 0.25 -- pommel just above the pedestal
		else look.Length / 2 + 0.2
	model:PivotTo(top * CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(look.RackYawDegrees or 0), 0))
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model.Parent = m
	-- The name label floats LabelGap studs above the model's top (on its centre it covered the
	-- shield when seen from above, Asta 30.11). label() adds 2.6 above its host: an invisible anchor.
	local cf, extents = model:GetBoundingBox()
	local anchor = Instance.new("Part")
	anchor.Name = "LabelAnchor"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(cf.Position + Vector3.new(0, extents.Y / 2 + GearConfig.LabelGap - 2.6, 0))
	anchor.Parent = m
	-- the prompt and light go on the model's biggest part
	local biggest: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (not biggest or d.Size.Magnitude > biggest.Size.Magnitude) then
			biggest = d
		end
	end
	return biggest
end

local function previewOn(m: Model, top: CFrame, item: Item, id: string)
	local accent = item.Accent or item.Color
	local shown: BasePart
	local real = if item.Slot == "Weapon" or item.Slot == "Shield" then modelOn(m, top, id, item) else nil
	if real then
		shown = real
	elseif item.Slot == "Weapon" then
		-- a floating blade, point up
		shown = TownProps.part(
			m,
			"Blade",
			V3(0.35, 3, 0.12),
			top * CFrame.new(0, 2.2, 0),
			item.Color,
			Enum.Material.Neon,
			DECOR
		)
		TownProps.part(m, "Guard", V3(1.2, 0.2, 0.25), top * CFrame.new(0, 0.65, 0), accent, Enum.Material.Metal, DECOR)
		TownProps.part(m, "Hilt", V3(0.22, 0.8, 0.22), top * CFrame.new(0, 0.2, 0), C3(70, 50, 34), nil, DECOR)
	elseif item.Slot == "Armor" then
		TownProps.part(
			m,
			"Post",
			V3(0.3, 1.6, 0.3),
			top * CFrame.new(0, 0.8, 0),
			C3(90, 64, 40),
			Enum.Material.Wood,
			DECOR
		)
		shown = TownProps.part(
			m,
			"Plate",
			V3(1.8, 1.5, 0.5),
			top * CFrame.new(0, 2.2, 0),
			item.Color,
			Enum.Material.Metal,
			DECOR
		)
		for _, x in { -1, 1 } do
			TownProps.part(
				m,
				"Pauldron",
				V3(0.7, 0.4, 0.9),
				top * CFrame.new(x * 1.05, 2.9, 0) * CFrame.Angles(0, 0, math.rad(-x * 18)),
				accent,
				Enum.Material.Metal,
				DECOR
			)
		end
	elseif item.Slot == "Shield" then
		shown = TownProps.part(
			m,
			"Shield",
			V3(1.6, 2, 0.25),
			top * CFrame.new(0, 1.3, 0),
			item.Color,
			Enum.Material.WoodPlanks,
			DECOR
		)
		TownProps.part(
			m,
			"Boss",
			V3(0.55, 0.55, 0.2),
			top * CFrame.new(0, 1.3, -0.2),
			accent,
			Enum.Material.Neon,
			DECOR
		)
	else
		shown =
			TownProps.part(m, "Orb", V3(1.2, 1.2, 1.2), top * CFrame.new(0, 1.4, 0), item.Color, Enum.Material.Neon, {
				shape = Enum.PartType.Ball,
				decor = true,
				transparency = 0.25,
			})
		local look = GearConfig.Auras[item.Aura or ""]
		if look then
			emitter(shown, item.Color, look.Rate, look.Size, look.Speed, look.Lifetime)
		end
	end
	shown.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = item.Color
	light.Range = 6
	light.Brightness = if item.Rarity == "Legendary" then 1.6 else 0.9
	light.Parent = shown
	return shown
end

local function label(host: BasePart, item: Item)
	local rarity = GearConfig.Rarities[item.Rarity] or GearConfig.Rarities.Common
	local gui = Instance.new("BillboardGui")
	gui.Name = "GearLabel"
	gui.Size = UDim2.fromOffset(190, 52)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = GearConfig.LabelDistance
	gui.LightInfluence = 0
	gui.Parent = host
	CollectionService:AddTag(gui, "GearLabel") -- client GearPrompt shows only the nearest one
	local function line(text: string, y: number, h: number, color: Color3, bold: boolean)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0, h)
		t.Position = UDim2.fromOffset(0, y)
		t.Text = text
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.3
		t.TextScaled = true
		t.TextWrapped = true
		t.Font = if bold then Enum.Font.FredokaOne else Enum.Font.GothamMedium
		t.Parent = gui
	end
	local need = GearConfig.levelFor(item)
	local tag = if need then `{rarity.Label}, Lv {need}` else rarity.Label
	line(`{item.Name}  ({tag})`, 0, 22, rarity.Color, true)
	line(item.Text, 23, 28, Color3.new(1, 1, 1), false)
end

local function display(parent: Instance, cf: CFrame, id: string, item: Item)
	local m = Instance.new("Model")
	m.Name = `Gear_{id}`
	m.Parent = parent
	local rarity = GearConfig.Rarities[item.Rarity] or GearConfig.Rarities.Common
	TownProps.part(
		m,
		"Pedestal",
		V3(2.2, 1.6, 2.2),
		cf * CFrame.new(0, 0.8, 0),
		TownConfig.Palette.Stone,
		Enum.Material.Slate
	)
	TownProps.part(m, "Rim", V3(2.35, 0.2, 2.35), cf * CFrame.new(0, 1.65, 0), rarity.Color, Enum.Material.Neon, DECOR).CastShadow =
		false
	local shown = previewOn(m, cf * CFrame.new(0, 1.75, 0), item, id)
	local anchor = m:FindFirstChild("LabelAnchor")
	label(if anchor and anchor:IsA("BasePart") then anchor else shown, item)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GearPrompt"
	prompt.ObjectText = item.Name
	prompt.ActionText = "Craft"
	prompt.MaxActivationDistance = GearConfig.PromptDistance
	prompt.HoldDuration = GearConfig.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("GearId", id)
	prompt.Parent = shown
	CollectionService:AddTag(prompt, "GearPrompt")
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		onPrompt(player, id)
	end)
end

-- A legend set on a dressed stand (GearWorn.dressStand): one prompt for the whole set.
local function displaySet(parent: Instance, cf: CFrame, setId: string)
	local set = GearConfig.Sets[setId]
	if not set then
		warn(`GearService: no GearConfig set {setId}`)
		return
	end
	local m = Instance.new("Model")
	m.Name = `GearSet_{setId}`
	m.Parent = parent
	local rarity = GearConfig.Rarities[set.Rarity] or GearConfig.Rarities.Common
	TownProps.part(
		m,
		"Pedestal",
		V3(2.4, 0.6, 2.4),
		cf * CFrame.new(0, 0.3, 0),
		TownConfig.Palette.Stone,
		Enum.Material.Slate
	)
	TownProps.part(m, "Rim", V3(2.55, 0.16, 2.55), cf * CFrame.new(0, 0.62, 0), rarity.Color, Enum.Material.Neon, DECOR).CastShadow =
		false
	local body = GearWorn.dressStand(m, cf * CFrame.new(0, 0.7, 0), setId)
	if not body then
		return
	end
	-- the label floats over the helmet (antlers and crowns reach about 7 studs up)
	local anchor = Instance.new("Part")
	anchor.Name = "LabelAnchor"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.CFrame = cf * CFrame.new(0, 5.4, 0)
	anchor.Parent = m
	label(
		anchor,
		{
			Slot = "Set",
			Name = set.Name,
			Rarity = set.Rarity,
			Color = set.Color,
			Text = set.BonusText,
			Cost = {},
		} :: Item
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GearPrompt"
	prompt.ObjectText = set.Name
	prompt.ActionText = "Craft"
	prompt.MaxActivationDistance = GearConfig.PromptDistance
	prompt.HoldDuration = GearConfig.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("GearSet", setId)
	prompt.Parent = body
	CollectionService:AddTag(prompt, "GearPrompt")
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		onSetPrompt(player, setId)
	end)
end

local function buildArmory(parent: Instance)
	local armory = GearConfig.Armory
	local folder = Instance.new("Folder")
	folder.Name = "Armory"
	folder.Parent = parent
	-- a gate arch with the sign over the way in (from the west lane)
	local gate = TownProps.yawCFrame(armory.SignAt, 0)
	for _, x in { -4, 4 } do
		TownProps.part(
			folder,
			"GatePost",
			V3(1, 9, 1),
			gate * CFrame.new(x, 4.5, 0),
			TownConfig.Palette.WoodDark,
			Enum.Material.Wood
		)
	end
	TownProps.part(
		folder,
		"GateBeam",
		V3(10, 1, 1.2),
		gate * CFrame.new(0, 9.2, 0),
		TownConfig.Palette.WoodDark,
		Enum.Material.Wood
	)
	TownProps.sign(folder, gate * CFrame.new(0, 7.6, -0.7), armory.Sign, 7)
	for _, rack in armory.Racks do
		local base = TownProps.yawCFrame(rack.Origin, rack.Yaw)
		local sets: { string } = (rack :: any).Sets or {}
		local count = #rack.Items + #sets
		local spacing = (rack :: any).Spacing or armory.Spacing
		local width = count * spacing
		-- a low wall behind the rack with the category sign
		local wallH = (rack :: any).WallHeight or 4
		TownProps.part(
			folder,
			"RackWall",
			V3(width + 1, wallH, 0.8),
			base * CFrame.new(0, wallH / 2, 2),
			TownConfig.Palette.WoodDark,
			Enum.Material.WoodPlanks
		)
		local signY = (rack :: any).SignHeight or 5
		TownProps.sign(folder, base * CFrame.new(0, signY, 1.5), rack.Label, math.min(width, 8))
		for i, id in rack.Items do
			local item = Items[id]
			if item then
				local x = (i - (count + 1) / 2) * spacing
				display(folder, base * CFrame.new(x, 0, 0), id, item)
			else
				warn(`GearService: no GearConfig item {id}`)
			end
		end
		for i, setId in sets do
			local x = (#rack.Items + i - (count + 1) / 2) * spacing
			displaySet(folder, base * CFrame.new(x, 0, 0), setId)
		end
	end
end

-- ===== Lifecycle =====

local function onCharacter(player: Player, character: Model)
	character:WaitForChild("UpperTorso", 10)
	character:WaitForChild("KitWeapon", 6) -- KitService / ModelSwap dress the hero first
	task.wait(0.5)
	if player.Character == character and character.Parent then
		barrier[player] = nil
		wear(player)
	end
	-- a class swap rebuilds the weapon: enchant the new one
	character.ChildAdded:Connect(function(child: Instance)
		if child.Name == "KitWeapon" then
			task.wait(0.2)
			local gear = gearOf(player)
			enchantWeapon(character, equipped(player, "Weapon"), if gear then gear.Equipped.Weapon else nil)
		elseif child.Name == ModelSwapConfig.VisualName then
			-- a class swap rebuilt the body: the helmet / chest / cape must ride the new rig's bones
			task.wait(0.3)
			if player.Character == character and character.Parent then
				wear(player)
			end
		elseif child:IsA("Accessory") and child:FindFirstChild("Handle") == nil then
			return
		elseif child:IsA("Accessory") then
			-- hair that loads after the helmet: hide it too (thread "Gauche 5")
			task.defer(function()
				local gear = gearOf(player)
				if gear and gear.Equipped.Helmet and player.Character == character then
					local handle = child:FindFirstChild("Handle")
					if handle and handle:IsA("BasePart") and handle:GetAttribute("GearHairT") == nil then
						local kind = child.AccessoryType
						if kind == Enum.AccessoryType.Hair or kind == Enum.AccessoryType.Hat then
							local item = Items[gear.Equipped.Helmet]
							local rigged = character:FindFirstChild(ModelSwapConfig.VisualName) ~= nil
							if item and (item.Set or item.Base) and not rigged then
								handle:SetAttribute("GearHairT", handle.Transparency)
								handle.Transparency = 1
							end
						end
					end
				end
			end)
		end
	end)
end

-- Call after TownService.start() and before PlayerData.start() (registers onLoaded).
-- List each rarity's unlock in the level-up popup when hero levels exist (LevelService, PR #13).
local function listUnlocks()
	local module = (script.Parent :: Instance):FindFirstChild("LevelService")
	if not module or not module:IsA("ModuleScript") then
		return
	end
	local ok, LevelService = pcall(require, module)
	if not ok or type(LevelService) ~= "table" or type((LevelService :: any).addUnlock) ~= "function" then
		return
	end
	for rarity, level in GearConfig.MinLevelByRarity do
		if level > 1 then
			local rarityName = (GearConfig.Rarities[rarity] or GearConfig.Rarities.Common).Label;
			(LevelService :: any).addUnlock(level, (string.gsub(GearConfig.Text.Unlock, "{rarity}", rarityName)))
		end
	end
end

-- ===== For the loot drops + the bag (thread "Gauche 5") =====

-- Bag swaps work anywhere, so a changed shield starts EMPTY and refills after its Recharge.
local function emptyBarrier(player: Player)
	barrier[player] = { points = 0, brokeAt = os.clock() }
end

local function rankOf(item: Item?): number
	return if item then (LOOT_RANK[item.Rarity] or 1) else 0
end

-- Gives a found item. Returns "new" (and whether it was put on: an empty slot, or a better tier
-- than what is worn), "duplicate", or nil (not loaded / unknown id).
function GearService.give(player: Player, id: string): (string?, boolean)
	local item = Items[id]
	local gear = gearOf(player)
	if not item or not gear then
		return nil, false
	end
	if gear.Owned[id] then
		return "duplicate", false
	end
	gear.Owned[id] = true
	local worn = equipped(player, item.Slot)
	-- never auto-swap a legend-set piece (its set bonus) or a weapon that carries a skill
	local keep = worn ~= nil and (worn.Set ~= nil or WeaponSkillConfig.ByWeapon[gear.Equipped[item.Slot] or ""] ~= nil)
	-- Asta 6 (2.12): a Warrior auto-wore a robe. Found gear that does not suit your class goes in the
	-- bag only (you can still wear it from there).
	local class = player:GetAttribute("Class")
	local suits = GearLootConfig.fits(item.Base, if type(class) == "string" then class else nil)
	local put = not keep and suits and rankOf(item) > rankOf(worn)
	if put then
		gear.Equipped[item.Slot] = id
		if item.Slot == "Shield" then
			emptyBarrier(player)
		end
	end
	mirror(player)
	if put then
		wear(player)
	end
	return "new", put
end

-- The bag's tap: wear an owned item, or take it off if it is worn. Returns the player-facing line.
function GearService.toggle(player: Player, id: string): string?
	local item = Items[id]
	local gear = gearOf(player)
	if not item or not gear or not gear.Owned[id] or item.Slot == "" then
		return nil
	end
	local line: string
	if gear.Equipped[item.Slot] == id then
		gear.Equipped[item.Slot] = nil
		line = (string.gsub(GearConfig.Text.Removed, "{name}", item.Name))
	else
		gear.Equipped[item.Slot] = id
		line = (string.gsub(GearConfig.Text.Equipped, "{name}", item.Name))
	end
	if item.Slot == "Shield" then
		emptyBarrier(player) -- a swap anywhere refills only after Recharge (no tap-to-refill)
	end
	mirror(player)
	wear(player)
	return line
end

function GearService.start()
	task.spawn(GearModels.prewarm)
	-- the uploaded phase 1 models: load, then dress whoever joined meanwhile (their first dress had stand-ins)
	task.spawn(function()
		if GearModels.preloadAssets(GearConfig.ModelLoadTimeout) > 0 then
			for _, player in Players:GetPlayers() do
				wear(player)
			end
		end
	end)
	buildArmory(workspace:FindFirstChild(TownConfig.FolderName) or workspace)
	listUnlocks()
	HealthService.addDamageModifier("gear", defend)
	HealthService.onDamaged(onHit)
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			onCharacter(player, character)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		hitCount[player] = nil
		lastHurt[player] = nil
		barrier[player] = nil
	end)
	PlayerData.onLoaded(function(player: Player)
		mirror(player)
		wear(player)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn(`GearService tick failed: {err}`)
			end
		end
	end)
end

return GearService

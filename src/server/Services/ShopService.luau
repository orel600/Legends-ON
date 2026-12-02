--!strict
-- Town shops: item displays with "Buy" prompts in front of the shops (ShopConfig), coins via
-- RewardService, owned items saved in PlayerData (Items / Titles / Title, created on load if missing).
-- Consumables are auto-used in a fight; titles are cosmetic (player attribute "Title" = the text).
-- For UI (Gauche): every display prompt is named "ShopItemPrompt" with attributes ItemId, Price, Label,
-- Kind; players carry attributes "Item_<ItemId>" (count) and "Title" (equipped text, "" = none).
-- Server-authoritative: no remote, the prompt trigger is the only input.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BookConfig = require(ReplicatedStorage.Shared.Config.BookConfig)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local TownProps = require(script.Parent.TownProps)
local PromptGuard = require(script.Parent.PromptGuard)

type Item = ShopConfig.Item

local ShopService = {}

local lastAutoUse: { [Player]: number } = {}

-- Owned-item tables, created on the saved data if this save predates the shop.
local function inventory(player: Player): ({ [string]: number }?, { [string]: boolean }?, { [string]: any }?)
	local data = PlayerData.get(player)
	if not data then
		return nil, nil, nil
	end
	if type(data.Items) ~= "table" then
		data.Items = {}
	end
	if type(data.Titles) ~= "table" then
		data.Titles = {}
	end
	if type(data.Title) ~= "string" then
		data.Title = ""
	end
	return data.Items, data.Titles, data
end

-- A title's text: a shop title (ShopConfig) or a Legends Book title (BookConfig.Titles).
local function titleText(id: string): string?
	local item = ShopConfig.Items[id]
	if item and item.Kind == "Title" then
		return item.Text
	end
	local bookTitle = BookConfig.Titles[id]
	return if bookTitle then bookTitle.Text else nil
end

local function publish(player: Player)
	local items, _, data = inventory(player)
	if not items or not data then
		return
	end
	for id, item in ShopConfig.Items do
		if item.Kind == "Consumable" then
			local count = items[id]
			player:SetAttribute(`Item_{id}`, if type(count) == "number" then count else 0)
		end
	end
	player:SetAttribute("Title", titleText(data.Title) or "")
end

local function buy(player: Player, id: string)
	local item = ShopConfig.Items[id]
	local items, titles, data = inventory(player)
	if not item or not items or not titles or not data then
		return
	end
	if item.Kind == "Title" then
		if titles[id] then
			-- already owned: the prompt equips / unequips it for free
			data.Title = if data.Title == id then "" else id
			publish(player)
			RewardService.notify(player, if data.Title == id then `Title on: {item.Text}` else "Title off")
			return
		end
		if not RewardService.spendCoins(player, item.Price, item.Label) then
			RewardService.notify(player, `Need {item.Price} coins (you have {data.Coins or 0})`)
			return
		end
		titles[id] = true
		data.Title = id
		publish(player)
		RewardService.notify(player, `New title: {player.DisplayName} {item.Text}!`)
		return
	end
	local count = if type(items[id]) == "number" then items[id] else 0
	local maxCarry = item.MaxCarry or 1
	if count >= maxCarry then
		RewardService.notify(player, `You can carry only {maxCarry} {item.Label}`)
		return
	end
	if not RewardService.spendCoins(player, item.Price, item.Label) then
		RewardService.notify(player, `Need {item.Price} coins (you have {data.Coins or 0})`)
		return
	end
	items[id] = count + 1
	publish(player)
	RewardService.notify(
		player,
		`Bought {item.Label} ({count + 1}/{maxCarry}). Used by itself when you're hurt in a fight.`
	)
end

-- A free consumable (town errand rewards, ErrandService), up to its MaxCarry. True if it fit.
function ShopService.give(player: Player, id: string): boolean
	local item = ShopConfig.Items[id]
	local items = inventory(player)
	if not item or item.Kind ~= "Consumable" or not items then
		return false
	end
	local count = if type(items[id]) == "number" then items[id] else 0
	if count >= (item.MaxCarry or 1) then
		return false
	end
	items[id] = count + 1
	publish(player)
	return true
end

-- Gives a title (Legends Book page rewards) and wears it. False if unknown or already owned.
function ShopService.grantTitle(player: Player, id: string): boolean
	local _, titles, data = inventory(player)
	if not titles or not data or not titleText(id) or titles[id] then
		return false
	end
	titles[id] = true
	data.Title = id
	publish(player)
	return true
end

-- Wears an owned title ("" = none). False if the player does not own it.
function ShopService.equipTitle(player: Player, id: string): boolean
	local _, titles, data = inventory(player)
	if not titles or not data or (id ~= "" and (not titles[id] or not titleText(id))) then
		return false
	end
	data.Title = id
	publish(player)
	return true
end

-- Text of a title id, or nil (Legends Book UI messages).
function ShopService.titleText(id: string): string?
	return titleText(id)
end

-- Consumables, best first (Priority).
local consumables: { { id: string, item: Item } } = {}
for id, item in ShopConfig.Items do
	if item.Kind == "Consumable" then
		table.insert(consumables, { id = id, item = item })
	end
end
table.sort(consumables, function(a, b)
	return (a.item.Priority or 99) < (b.item.Priority or 99)
end)

local function autoUse(target: HealthService.Combatant, _amount: number, info: HealthService.DamageInfo)
	local player = target.player
	if not player or target.health <= 0 or not info.attacker then
		return
	end
	local source = HealthService.get(info.attacker)
	if not source or source.team == "Players" then
		return -- only creatures' hits trigger it
	end
	local now = os.clock()
	if now - (lastAutoUse[player] or 0) < ShopConfig.AutoUseCooldown then
		return
	end
	local items = inventory(player)
	if not items then
		return
	end
	local share = target.health / target.maxHealth
	for _, entry in consumables do
		local count = items[entry.id]
		if type(count) == "number" and count > 0 and share < (entry.item.HealBelow or 0) then
			items[entry.id] = count - 1
			lastAutoUse[player] = now
			HealthService.heal(target.model, target.maxHealth * (entry.item.HealShare or 0))
			publish(player)
			RewardService.notify(player, `{entry.item.Label}! ({count - 1} left)`)
			return
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Displays

local function display(parent: Instance, cf: CFrame, id: string, item: Item)
	local m = Instance.new("Model")
	m.Name = `Shop_{id}`
	m.Parent = parent
	local part = TownProps.part
	part(
		m,
		"Table",
		Vector3.new(2, 2.6, 1.6),
		cf * CFrame.new(0, 1.3, 0),
		TownConfig.Palette.Wood,
		Enum.Material.WoodPlanks
	)
	local shown: BasePart
	if item.Look == "Potion" then
		shown = TownProps.cylinder(
			m,
			"Bottle",
			1,
			0.8,
			cf * CFrame.new(0, 3.1, 0),
			item.Color,
			Enum.Material.Glass,
			{ decor = true }
		)
		shown.Transparency = 0.15
		TownProps.cylinder(
			m,
			"Neck",
			0.5,
			0.3,
			cf * CFrame.new(0, 3.85, 0),
			item.Color,
			Enum.Material.Glass,
			{ decor = true }
		)
		TownProps.cylinder(
			m,
			"Cork",
			0.25,
			0.32,
			cf * CFrame.new(0, 4.2, 0),
			TownConfig.Palette.Wood,
			nil,
			{ decor = true }
		)
		local glow = Instance.new("PointLight")
		glow.Color = item.Color
		glow.Range = 5
		glow.Brightness = 0.8
		glow.Parent = shown
	elseif item.Look == "Bread" then
		shown =
			part(m, "Loaf", Vector3.new(1.4, 0.7, 0.9), cf * CFrame.new(0, 2.95, 0), item.Color, nil, { decor = true })
		part(
			m,
			"Crust",
			Vector3.new(1.2, 0.2, 0.7),
			cf * CFrame.new(0, 3.35, 0),
			Color3.fromRGB(170, 110, 50),
			nil,
			{ decor = true }
		)
	else
		shown = TownProps.cylinder(
			m,
			"Scroll",
			1.4,
			0.5,
			cf * CFrame.new(0, 2.85, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(240, 228, 196),
			nil,
			{ decor = true }
		)
		part(
			m,
			"Ribbon",
			Vector3.new(0.25, 0.55, 0.55),
			cf * CFrame.new(0, 2.85, 0),
			item.Color,
			Enum.Material.Fabric,
			{ decor = true }
		)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShopItemPrompt"
	prompt.ObjectText = `{item.Label} - {item.Price} coins`
	prompt.ActionText = "Buy"
	prompt.MaxActivationDistance = ShopConfig.PromptDistance
	prompt.HoldDuration = ShopConfig.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	-- Zora 2 (Asta's run 2.12: one E press bought a draught AND took Orrin's quest): only the nearest
	-- button per key shows, like the talk prompts
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt:SetAttribute("ItemId", id)
	prompt:SetAttribute("Price", item.Price)
	prompt:SetAttribute("Label", item.Label)
	prompt:SetAttribute("Kind", item.Kind)
	prompt.Parent = shown
	CollectionService:AddTag(prompt, "ShopItemPrompt")
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		buy(player, id)
	end)
end

-- Where an item's display stands: in front of its building's door, or beside its stall.
local function displayCFrame(item: Item): CFrame?
	local stallIndex = tonumber(string.match(item.Shop, "^Stall(%d+)$"))
	if stallIndex then
		local stall = TownConfig.Stalls[stallIndex]
		if not stall then
			return nil
		end
		local o = ShopConfig.StallDisplayOffset
		return TownProps.yawCFrame(stall.Position, stall.Yaw)
			* CFrame.new(o.X - (item.Slot - 1) * ShopConfig.DisplaySpacing, o.Y, o.Z)
	end
	for _, b in TownConfig.Buildings do
		if b.Sign == item.Shop then
			local o = ShopConfig.DisplayOffset
			local x = o.X + (item.Slot - 1) * ShopConfig.DisplaySpacing
			return TownProps.yawCFrame(b.Position, b.Yaw)
				* CFrame.new(x, TownConfig.Ground.StreetTop, -b.Size.Z / 2 + o.Z)
		end
	end
	return nil
end

-- Call after TownService.start() and before PlayerData.start() (registers onLoaded).
function ShopService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Shops"
	folder.Parent = workspace:FindFirstChild(TownConfig.FolderName) or workspace
	for id, item in ShopConfig.Items do
		local cf = displayCFrame(item)
		if cf then
			display(folder, cf, id, item)
		else
			warn(`ShopService: no shop "{item.Shop}" for item {id}`)
		end
	end
	HealthService.onDamaged(autoUse)
	PlayerData.onLoaded(publish)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		lastAutoUse[player] = nil
	end)
end

return ShopService

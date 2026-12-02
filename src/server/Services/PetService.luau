--!strict
-- Pets (PetConfig): the Pet Nest on the fountain square sells eggs (coins, or wood + stone). An egg
-- hatches one pet by rarity weight; a new pet that is rarer than the equipped one is equipped at once.
-- The nest's "Swap pet" prompt cycles through the pets you own. The equipped pet is one anchored,
-- non-colliding model in workspace.Pets (attributes OwnerId, PetId, Hover); every client moves it
-- next to its owner (PetFollow), so the server never streams its position.
-- Bonus: Boosts provider -> extra coins / XP / gathered items for the equipped pet.
-- Server-authoritative: no remote, prompt triggers are the only input.
-- Players carry attributes "Pet" (equipped id, "" = none) and "PetsOwned" (distinct pets).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GatherService = require(script.Parent.GatherService)
local Boosts = require(script.Parent.Boosts)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownProps = require(script.Parent.TownProps)
local PromptGuard = require(script.Parent.PromptGuard)

type Pet = PetConfig.Pet
type Egg = PetConfig.Egg

local PetService = {}

local rng = Random.new()
local lastHatch: { [Player]: number } = {}
local spawned: { [Player]: Model } = {}
local petFolder: Folder = nil :: any

-- ===== Saved data =====

local function owned(player: Player): ({ [string]: number }?, { [string]: any }?)
	local data = PlayerData.get(player)
	if not data then
		return nil, nil
	end
	if type(data.Pets) ~= "table" then
		data.Pets = {}
	end
	if type(data.Pet) ~= "string" or not PetConfig.Pets[data.Pet] then
		data.Pet = ""
	end
	return data.Pets, data
end

local function ownedCount(pets: { [string]: number }): number
	local n = 0
	for id, count in pets do
		if PetConfig.Pets[id] and type(count) == "number" and count > 0 then
			n += 1
		end
	end
	return n
end

local function rarityOrder(id: string): number
	local pet = PetConfig.Pets[id]
	return if pet then PetConfig.Rarities[pet.Rarity].Order else 0
end

-- Owned pet ids, rarest first, then by name (the swap order).
local function ownedList(pets: { [string]: number }): { string }
	local list: { string } = {}
	for id, count in pets do
		if PetConfig.Pets[id] and type(count) == "number" and count > 0 then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = rarityOrder(a), rarityOrder(b)
		if ra ~= rb then
			return ra > rb
		end
		return a < b
	end)
	return list
end

-- ===== Bonus =====

local function bonusFor(player: Player, kind: string): number
	local data = PlayerData.get(player)
	local pet = data and type(data.Pet) == "string" and PetConfig.Pets[data.Pet]
	if not pet then
		return 0
	end
	return (pet.Bonus :: any)[kind] or 0
end

local function bonusText(pet: Pet): string
	local parts: { string } = {}
	local b = pet.Bonus
	if b.Coins then
		table.insert(parts, `+{math.round(b.Coins * 100)}% coins`)
	end
	if b.Xp then
		table.insert(parts, `+{math.round(b.Xp * 100)}% XP`)
	end
	if b.Gather then
		table.insert(parts, `+{math.round(b.Gather * 100)}% wood & stone`)
	end
	return table.concat(parts, ", ")
end

-- ===== Pet models =====

local NO_HIT = { decor = true, collide = false }

local function eyes(m: Model, at: CFrame, gap: number, size: number)
	for _, side in { -1, 1 } do
		TownProps.part(
			m,
			"Eye",
			Vector3.new(size, size, size),
			at * CFrame.new(side * gap, 0, 0),
			Color3.fromRGB(25, 22, 30),
			Enum.Material.SmoothPlastic,
			{ shape = Enum.PartType.Ball, decor = true, collide = false }
		)
	end
end

-- Placeholder looks from plain parts, pivot on the ground under the pet, front = -Z.
-- Each has one strong shape: a leaf sprout, big fox ears, a glowing back ridge, curled horns.
local function buildPlaceholder(m: Model, pet: Pet): BasePart
	local p = TownProps.part
	local c, a = pet.Color, pet.Accent
	local body: BasePart
	if pet.Look == "Mossling" then
		body = p(m, "Body", Vector3.new(1.7, 1.7, 1.7), CFrame.new(0, 0.85, 0), c, Enum.Material.Grass, {
			shape = Enum.PartType.Ball,
			decor = true,
			collide = false,
		})
		p(m, "Stem", Vector3.new(0.15, 0.5, 0.15), CFrame.new(0, 1.85, 0), a, nil, NO_HIT)
		p(
			m,
			"LeafL",
			Vector3.new(0.7, 0.08, 0.35),
			CFrame.new(-0.3, 2.1, 0) * CFrame.Angles(0, 0, math.rad(25)),
			a,
			nil,
			NO_HIT
		)
		p(
			m,
			"LeafR",
			Vector3.new(0.7, 0.08, 0.35),
			CFrame.new(0.3, 2.1, 0) * CFrame.Angles(0, 0, math.rad(-25)),
			a,
			nil,
			NO_HIT
		)
		eyes(m, CFrame.new(0, 1.05, -0.78), 0.3, 0.26)
	elseif pet.Look == "Rimepup" then
		body = p(m, "Body", Vector3.new(1.1, 1, 1.7), CFrame.new(0, 0.95, 0.1), c, nil, NO_HIT)
		local head = CFrame.new(0, 1.55, -0.85)
		p(
			m,
			"Head",
			Vector3.new(1.1, 1.1, 1.1),
			head,
			c,
			nil,
			{ shape = Enum.PartType.Ball, decor = true, collide = false }
		)
		p(m, "Snout", Vector3.new(0.45, 0.35, 0.5), head * CFrame.new(0, -0.15, -0.6), c, nil, NO_HIT)
		for _, side in { -1, 1 } do
			p(
				m,
				"Ear",
				Vector3.new(0.12, 0.75, 0.45),
				head * CFrame.new(side * 0.35, 0.7, 0) * CFrame.Angles(0, 0, math.rad(-side * 15)),
				a,
				nil,
				{
					wedge = true,
					decor = true,
					collide = false,
				}
			)
			for _, z in { -0.55, 0.65 } do
				p(m, "Leg", Vector3.new(0.25, 0.55, 0.25), CFrame.new(side * 0.35, 0.28, z), c, nil, NO_HIT)
			end
		end
		p(
			m,
			"Tail",
			Vector3.new(0.5, 0.5, 1.3),
			CFrame.new(0, 1.35, 1.35) * CFrame.Angles(math.rad(35), 0, 0),
			a,
			Enum.Material.Ice,
			NO_HIT
		)
		eyes(m, head * CFrame.new(0, 0.12, -0.5), 0.24, 0.2)
	elseif pet.Look == "Cinderkit" then
		body = p(m, "Body", Vector3.new(1, 0.6, 1.9), CFrame.new(0, 0.6, 0), c, Enum.Material.Basalt, NO_HIT)
		local head = CFrame.new(0, 0.75, -1.25)
		p(m, "Head", Vector3.new(0.9, 0.6, 0.8), head, c, Enum.Material.Basalt, NO_HIT)
		p(
			m,
			"Tail",
			Vector3.new(0.4, 0.35, 1.4),
			CFrame.new(0, 0.55, 1.55) * CFrame.Angles(math.rad(-10), 0, 0),
			c,
			Enum.Material.Basalt,
			NO_HIT
		)
		local ridge = p(m, "Ridge", Vector3.new(0.3, 0.3, 2.4), CFrame.new(0, 0.98, 0.2), a, Enum.Material.Neon, NO_HIT)
		local glow = Instance.new("PointLight")
		glow.Color = a
		glow.Range = 7
		glow.Brightness = 1.2
		glow.Parent = ridge
		for _, side in { -1, 1 } do
			for _, z in { -0.6, 0.6 } do
				p(m, "Leg", Vector3.new(0.5, 0.3, 0.3), CFrame.new(side * 0.6, 0.3, z), c, Enum.Material.Basalt, NO_HIT)
			end
		end
		eyes(m, head * CFrame.new(0, 0.2, -0.38), 0.25, 0.22)
	else -- Gnarlet
		body = p(m, "Body", Vector3.new(1.9, 1.9, 1.9), CFrame.new(0, 1.05, 0), c, Enum.Material.Fabric, {
			shape = Enum.PartType.Ball,
			decor = true,
			collide = false,
		})
		for _, side in { -1, 1 } do
			p(
				m,
				"HornBase",
				Vector3.new(0.3, 0.7, 0.3),
				CFrame.new(side * 0.55, 2, -0.35) * CFrame.Angles(0, 0, math.rad(-side * 30)),
				a,
				nil,
				NO_HIT
			)
			p(
				m,
				"HornTip",
				Vector3.new(0.22, 0.55, 0.22),
				CFrame.new(side * 0.85, 2.4, -0.45) * CFrame.Angles(math.rad(-30), 0, math.rad(side * 20)),
				a,
				nil,
				NO_HIT
			)
			for _, z in { -0.55, 0.55 } do
				p(
					m,
					"Hoof",
					Vector3.new(0.4, 0.35, 0.4),
					CFrame.new(side * 0.5, 0.18, z),
					Color3.fromRGB(60, 44, 34),
					nil,
					NO_HIT
				)
			end
		end
		p(m, "Snout", Vector3.new(0.8, 0.5, 0.4), CFrame.new(0, 0.8, -0.95), a, nil, NO_HIT)
		local glow = Instance.new("PointLight")
		glow.Color = PetConfig.Rarities.Legendary.Color
		glow.Range = 6
		glow.Brightness = 0.8
		glow.Parent = body
		eyes(m, CFrame.new(0, 1.35, -0.85), 0.35, 0.24)
	end
	return body
end

local function template(id: string): Model?
	local root = ServerStorage:FindFirstChild(ModelSwapConfig.RootFolder)
	local pets = root and root:FindFirstChild("Pets")
	local found = pets and pets:FindFirstChild(id)
	return if found and found:IsA("Model") then found else nil
end

local function nameTag(parent: BasePart, pet: Pet)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PetTag"
	gui.Size = UDim2.fromOffset(120, 24)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	gui.MaxDistance = PetConfig.Follow.NameDistance
	gui.AlwaysOnTop = false
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = pet.Name
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = PetConfig.Rarities[pet.Rarity].Color
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
end

local function despawn(player: Player)
	local old = spawned[player]
	spawned[player] = nil
	if old then
		old:Destroy()
	end
end

local function spawnPet(player: Player)
	despawn(player)
	local _, data = owned(player)
	local pet = data and PetConfig.Pets[data.Pet]
	if not data or not pet then
		player:SetAttribute("Pet", "")
		return
	end
	local m: Model
	local tag: BasePart
	local t = template(data.Pet)
	if t then
		m = t:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				d.Massless = true
			end
		end
		-- Any size / pivot from the import: scale to Height, pivot at the bottom centre, face forward.
		local box, size = m:GetBoundingBox()
		if size.Y > 0 then
			m:ScaleTo(m:GetScale() * pet.Height / size.Y)
			box, size = m:GetBoundingBox()
		end
		m.WorldPivot = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
			* CFrame.Angles(0, math.rad(PetConfig.ModelYaw), 0)
		tag = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) :: BasePart
		if pet.Glow and tag then
			local glow = Instance.new("PointLight")
			glow.Color = pet.Glow
			glow.Range = 7
			glow.Brightness = 1
			glow.Parent = tag
		end
	else
		m = Instance.new("Model")
		tag = buildPlaceholder(m, pet)
	end
	m.Name = `Pet_{player.UserId}`
	m:SetAttribute("OwnerId", player.UserId)
	m:SetAttribute("PetId", data.Pet)
	m:SetAttribute("Hover", pet.Hover)
	if tag then
		nameTag(tag, pet)
	end
	-- Start beside the owner (clients take over from here).
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		m:PivotTo(CFrame.new(root.Position + Vector3.new(2, -2.5, 2)))
	end
	m.Parent = petFolder
	spawned[player] = m
	player:SetAttribute("Pet", data.Pet)
end

local function publish(player: Player)
	local pets = owned(player)
	player:SetAttribute("PetsOwned", if pets then ownedCount(pets) else 0)
	spawnPet(player)
end

-- ===== Hatching and swapping =====

local function roll(egg: Egg): string
	local total = 0
	for id, w in egg.Weights do
		if PetConfig.Pets[id] then
			total += w
		end
	end
	local pick = rng:NextNumber(0, total)
	local last = ""
	for id, w in egg.Weights do
		if PetConfig.Pets[id] then
			last = id
			pick -= w
			if pick <= 0 then
				return id
			end
		end
	end
	return last
end

-- The egg's weights, limited to pets of at least `minOrder` rarity.
local function rollAtLeast(egg: Egg, minOrder: number): string?
	local total = 0
	for id, w in egg.Weights do
		if PetConfig.Pets[id] and rarityOrder(id) >= minOrder then
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	local pick = rng:NextNumber(0, total)
	local last: string? = nil
	for id, w in egg.Weights do
		if PetConfig.Pets[id] and rarityOrder(id) >= minOrder then
			last = id
			pick -= w
			if pick <= 0 then
				return id
			end
		end
	end
	return last
end

-- A normal roll, unless a pity counter is full: then the best due rarity is guaranteed.
-- Counters (data.PetPity = { [rarity] = hatches without it }) reset when that rarity or better drops.
local function pityRoll(egg: Egg, data: { [string]: any }): string
	if type(data.PetPity) ~= "table" then
		data.PetPity = {}
	end
	local counters = data.PetPity
	local id: string? = nil
	local dueOrder = 0
	for rarity, limit in PetConfig.Pity do
		local order = PetConfig.Rarities[rarity].Order
		if (counters[rarity] or 0) + 1 >= limit and order > dueOrder then
			dueOrder = order
		end
	end
	if dueOrder > 0 then
		id = rollAtLeast(egg, dueOrder)
	end
	local result = id or roll(egg)
	local got = rarityOrder(result)
	for rarity in PetConfig.Pity do
		if got >= PetConfig.Rarities[rarity].Order then
			counters[rarity] = 0
		else
			counters[rarity] = (counters[rarity] or 0) + 1
		end
	end
	return result
end

-- "Legendary for sure in 3 hatches!" when a guarantee is close, else "".
local function pityHint(data: { [string]: any }): string
	local counters = if type(data.PetPity) == "table" then data.PetPity else {}
	local best, bestLeft = "", math.huge
	for rarity, limit in PetConfig.Pity do
		local left = limit - (counters[rarity] or 0)
		if
			left <= PetConfig.PityHintBelow
			and PetConfig.Rarities[rarity].Order
				> (PetConfig.Rarities[best] and PetConfig.Rarities[best].Order or 0)
		then
			best, bestLeft = rarity, left
		end
	end
	if best == "" then
		return ""
	end
	return if bestLeft <= 1 then ` Next egg: {best} for sure!` else ` {best} for sure within {bestLeft} eggs!`
end

local function hatch(player: Player, eggId: string)
	local egg = PetConfig.Eggs[eggId]
	local pets, data = owned(player)
	if not egg or not pets or not data then
		return
	end
	local now = os.clock()
	if now - (lastHatch[player] or 0) < PetConfig.HatchCooldown then
		return
	end
	if egg.Coins then
		if not RewardService.spendCoins(player, egg.Coins, egg.Label) then
			RewardService.notify(player, `Need {egg.Coins} coins (you have {data.Coins or 0})`)
			return
		end
	elseif egg.Resources then
		if not GatherService.spend(player, egg.Resources) then
			RewardService.notify(player, `Need {GatherService.describe(egg.Resources)}`)
			return
		end
	else
		return
	end
	lastHatch[player] = now

	local id = pityRoll(egg, data)
	local pet = PetConfig.Pets[id]
	local had = type(pets[id]) == "number" and pets[id] > 0
	pets[id] = (if type(pets[id]) == "number" then pets[id] else 0) + 1
	print(`[Pets] {player.Name} hatched {id} ({pet.Rarity}) from {eggId}`)
	if had then
		RewardService.addCoins(player, PetConfig.DuplicateCoins, "pet")
		RewardService.notify(
			player,
			`{pet.Rarity} {pet.Name} again! You already have one: +{PetConfig.DuplicateCoins} coins back.`
				.. pityHint(data)
		)
	else
		local equipNow = rarityOrder(id) > rarityOrder(data.Pet)
		if equipNow then
			data.Pet = id
		end
		RewardService.notify(
			player,
			`You hatched a {pet.Rarity} {pet.Name}, {pet.Home}! ({bonusText(pet)})`
				.. (if equipNow then "" else " Swap pets at the nest.")
				.. pityHint(data)
		)
	end
	publish(player)
end

local function swap(player: Player)
	local pets, data = owned(player)
	if not pets or not data then
		return
	end
	local list = ownedList(pets)
	if #list == 0 then
		RewardService.notify(player, "No pets yet. Hatch an egg first!")
		return
	end
	local index = table.find(list, data.Pet) or 0
	data.Pet = list[index % #list + 1]
	local pet = PetConfig.Pets[data.Pet]
	publish(player)
	RewardService.notify(player, `{pet.Name} is with you ({bonusText(pet)})`)
end

-- ===== The nest =====

local function prompt(parent: Instance, objectText: string, actionText: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ObjectText = objectText
	pp.ActionText = actionText
	pp.MaxActivationDistance = PetConfig.PromptDistance
	pp.HoldDuration = PetConfig.PromptHoldSeconds
	pp.RequiresLineOfSight = false
	pp.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	pp.Parent = parent
	return pp
end

local function eggDisplay(parent: Model, cf: CFrame, id: string, egg: Egg)
	local p = TownProps.part
	p(
		parent,
		"Pedestal",
		Vector3.new(2, 2.2, 2),
		cf * CFrame.new(0, 1.1, 0),
		TownConfig.Palette.Wood,
		Enum.Material.WoodPlanks
	)
	p(
		parent,
		"Straw",
		Vector3.new(0.4, 1.9, 1.9),
		cf * CFrame.new(0, 2.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(214, 186, 110),
		Enum.Material.Grass,
		{ shape = Enum.PartType.Cylinder, decor = true }
	)
	local shell =
		p(parent, "Egg", Vector3.new(1.3, 1.3, 1.3), cf * CFrame.new(0, 3.2, 0), egg.Color, nil, { decor = true })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 1.3, 1)
	mesh.Parent = shell
	for i, offset in { Vector3.new(0.4, 0.3, -0.45), Vector3.new(-0.45, -0.1, -0.35), Vector3.new(0.05, 0.55, 0.55) } do
		p(
			parent,
			`Spot{i}`,
			Vector3.new(0.3, 0.3, 0.3),
			cf * CFrame.new(0, 3.2, 0) * CFrame.new(offset),
			egg.Spots,
			nil,
			{
				shape = Enum.PartType.Ball,
				decor = true,
			}
		)
	end
	local price = if egg.Coins then `{egg.Coins} coins` else GatherService.describe(egg.Resources or {})
	local pp = prompt(shell, `{egg.Label} - {price}`, "Hatch")
	pp.Name = "PetEggPrompt"
	pp:SetAttribute("EggId", id)
	pp.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, pp) then
			return
		end
		hatch(player, id)
	end)
end

local function buildNest()
	local n = PetConfig.Nest
	local base = TownProps.yawCFrame(n.Position, n.Yaw) * CFrame.new(0, TownConfig.Ground.StreetTop, 0)
	local m = Instance.new("Model")
	m.Name = "PetNest"
	m.Parent = workspace:FindFirstChild(TownConfig.FolderName) or workspace
	local count = 0
	for _ in PetConfig.Eggs do
		count += 1
	end
	for id, egg in PetConfig.Eggs do
		local x = (egg.Slot - (count + 1) / 2) * PetConfig.SlotSpacing
		eggDisplay(m, base * CFrame.new(x, 0, 0), id, egg)
	end
	-- Sign post behind the eggs, with the swap prompt.
	local back = base * CFrame.new(0, 0, 1.8)
	TownProps.part(
		m,
		"Post",
		Vector3.new(0.4, 4.6, 0.4),
		back * CFrame.new(0, 2.3, 0),
		TownConfig.Palette.WoodDark,
		Enum.Material.Wood
	)
	local sign = TownProps.sign(m, back * CFrame.new(0, 4.4, -0.3), n.Sign, 4.8)
	local pp = prompt(sign, "Your pets", "Swap pet")
	pp.Name = "PetSwapPrompt"
	pp.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, pp) then
			swap(player)
		end
	end)
end

-- Call after GatherService / TownService and before PlayerData.start() (registers onLoaded).
function PetService.start()
	petFolder = Instance.new("Folder")
	petFolder.Name = "Pets"
	petFolder.Parent = workspace
	buildNest()
	Boosts.register(bonusFor)
	PlayerData.onLoaded(publish)
	Players.PlayerRemoving:Connect(function(player: Player)
		despawn(player)
		lastHatch[player] = nil
	end)
end

return PetService

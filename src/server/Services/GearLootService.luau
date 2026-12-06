--!strict
-- Gear loot drops (GearLootConfig, thread "Gauche 5"). When a player kills an open-world monster,
-- it may drop one piece of gear (bosses drop more). The monster's tier (creature attribute "Tier",
-- set by thread "Lucky 2"; none = Common) sets the chance and how rare the item is. A pity counter
-- makes sure nobody goes PityKills kills without a drop.
-- The drop: the item itself floating over the ground with a beam in its tier colour and its name.
-- Only the killer can take it: walk near it (it comes to you anyway after FlySeconds).
-- New item = owned (+ worn when the slot is empty or it is a better tier). Duplicate = coins.
-- Arena kills never drop (Orel's arena keeps its balance). The bag: client GearBag, remote GearEquip.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local GearLootLooks = require(ReplicatedStorage.Shared.GearLootLooks)
local GearModels = require(script.Parent.GearModels)
local GearService = require(script.Parent.GearService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local MovementService = require(script.Parent.MovementService)
local PlayerData = require(script.Parent.PlayerData)
local PlayerService = require(script.Parent.PlayerService)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

local Drops = GearLootConfig.Drops
local LOOT_TAG = "WildLoot" -- client WildEliteFx spins / bobs it and bursts when it is taken
local FOLDER = "GearLootDrops"

local GearLootService = {}

type Drop = { host: BasePart, model: Model, id: string, owner: Player, shownAt: number, expiresAt: number }

local rng = Random.new()
local drops: { Drop } = {}
local dry: { [Player]: number } = {} -- kills since the last drop
local folder: Folder? = nil

local function fill(template: string, values: { [string]: string | number }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else `{key}`
		end)
	)
end

local function pick(weights: { [string]: number } | { number }, keys: { string }?): string?
	local total = 0
	local list: { [any]: number } = weights :: any
	local order: { any } = keys or {}
	if not keys then
		for k in list do
			table.insert(order, k)
		end
		table.sort(order)
	end
	for _, k in order do
		total += list[k] or 0
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for _, k in order do
		roll -= list[k] or 0
		if roll <= 0 then
			return k
		end
	end
	return order[#order]
end

local function classOf(player: Player): string?
	local class = player:GetAttribute("Class")
	return if type(class) == "string" then class else nil
end

-- Rolls one item id for a kill of `tier`, leaning toward `class`'s helmets / armor (Drops.ClassBias).
local function rollItem(tier: string, class: string?): string?
	local weights = Drops.Weights[tier] or Drops.Weights.Common
	local byTier: { [string]: number } = {}
	for i, t in GearLootConfig.Tiers do
		byTier[t] = weights[i] or 0
	end
	local itemTier = pick(byTier, GearLootConfig.Tiers :: any)
	local slot = pick(Drops.SlotWeights, GearLootConfig.Slots)
	if not itemTier or not slot then
		return nil
	end
	local bases: { string } = {}
	for _, baseId in GearLootConfig.BaseOrder do
		if GearLootConfig.Bases[baseId].Slot == slot then
			table.insert(bases, baseId)
		end
	end
	if #bases == 0 then
		return nil
	end
	if class and rng:NextNumber() < Drops.ClassBias then
		local fitting: { string } = {}
		for _, baseId in bases do
			if GearLootConfig.fits(baseId, class) then
				table.insert(fitting, baseId)
			end
		end
		if #fitting > 0 then
			bases = fitting
		end
	end
	return GearLootConfig.id(bases[rng:NextInteger(1, #bases)], itemTier)
end

local function inArena(position: Vector3, model: Model): boolean
	local room = model:GetAttribute("Room")
	if type(room) == "number" and room <= WildConfig.FirstRoomId then
		return true
	end
	return math.abs(position.X - ArenaConfig.Origin.X) < 300
end

local function ground(position: Vector3): Vector3
	local y = MovementService.groundY(position)
	return Vector3.new(position.X, if y then y else position.Y - 3, position.Z)
end

local function fitSize(model: Model, size: number)
	local _, box = model:GetBoundingBox()
	local biggest = math.max(box.X, box.Y, box.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * size / biggest)
	end
end

local function spawnDrop(at: Vector3, id: string, owner: Player)
	local item = GearConfig.Items[id]
	local look = item and GearLootConfig.TierLooks[item.Rarity]
	local parent = folder
	if not item or not look or not parent then
		return
	end
	local spread = Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
	local spot = at + spread
	-- never at the player's feet (a melee kill is right next to you): push it out to MinDistance
	local character = owner.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local flat = Vector3.new(spot.X - root.Position.X, 0, spot.Z - root.Position.Z)
		if flat.Magnitude < Drops.MinDistance then
			local dir = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
			spot = Vector3.new(root.Position.X, spot.Y, root.Position.Z) + dir * Drops.MinDistance
		end
	end
	local base = ground(spot)
	local host = Instance.new("Part")
	host.Name = id
	host.Size = Vector3.one * 0.4
	host.Transparency = 1
	host.Color = look.Color -- the client's pick-up burst uses it
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CFrame = CFrame.new(base + Vector3.new(0, Drops.FloatHeight, 0))
	host:SetAttribute("NoTilt", true) -- WildEliteFx: spin upright, no gem tilt
	host.Parent = parent
	-- a weapon with a real 3D model (GearConfig.Looks) drops as that model, else the code-built look
	local model = (if item.Slot == "Weapon" and GearConfig.lookFor(id) then GearModels.get(id) else nil)
		or GearLootLooks.any(id, item)
	if model then
		local size = if item.Slot == "Ring" or item.Slot == "Amulet"
			then Drops.SmallSize
			elseif item.Slot == "Weapon" then Drops.WeaponSize
			else Drops.Size
		fitSize(model, size)
		-- spin round the piece's middle (not its grip / hinge)
		local centre = model:GetBoundingBox()
		-- weapons lean over, so the spin shows the flat of the blade (upright, only its edge showed)
		local lean = if item.Slot == "Weapon" then CFrame.Angles(0, 0, math.rad(Drops.WeaponLean)) else CFrame.identity
		model:PivotTo(host.CFrame * lean * centre:Inverse() * model:GetPivot())
		local handle = model.PrimaryPart :: BasePart
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host
		weld.Part1 = handle
		weld.Parent = handle
		model.Parent = host
	end
	-- one light per drop: a real model with its own eye light needs no second one (review, PR #79)
	local light = Instance.new("PointLight")
	light.Color = look.Color
	light.Range = 6 + look.Rank * 2
	light.Brightness = if item.Rarity == "Legendary" then GearLootConfig.LegendFx.DropLightBrightness else 1.5
	light.Shadows = false
	if model and model:FindFirstChildWhichIsA("Light", true) then
		light:Destroy() -- the model's own eye light is enough
	else
		light.Parent = host
	end
	if item.Rarity == "Legendary" then
		-- rising gold motes round the floating piece (Nir 1.12), one emitter per drop
		local fx = GearLootConfig.LegendFx
		local box = Instance.new("Part")
		box.Name = "LegendFx"
		box.Size = fx.DropBox
		box.Transparency = 1
		box.Anchored = true
		box.CanCollide = false
		box.CanQuery = false
		box.CanTouch = false
		box.CastShadow = false
		box.CFrame = host.CFrame
		box.Parent = host
		local e = Instance.new("ParticleEmitter")
		e.Name = "LegendFx"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(15, 15)
		e.Color = ColorSequence.new(fx.Color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Rate = fx.DropRate
		e.Lifetime = NumberRange.new(fx.DropLife * 0.6, fx.DropLife)
		e.Speed = NumberRange.new(0.2, 0.5)
		e.Acceleration = Vector3.new(0, fx.DropRise, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, fx.DropSize), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.1, 1)
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Parent = box
	end
	-- the ground ring: short glowing segments round the drop, the middle left open (a halo, not a plate)
	local ringLook = Drops.GroundRing
	local step = 2 * math.pi / ringLook.Segments
	local length = 2 * ringLook.Radius * math.sin(step / 2) + 0.04
	for i = 1, ringLook.Segments do
		local angle = (i - 0.5) * step
		local seg = Instance.new("Part")
		seg.Name = "Ring"
		seg.Size = Vector3.new(length, 0.06, ringLook.Width)
		seg.CFrame = CFrame.new(base + Vector3.new(0, 0.06, 0))
			* CFrame.Angles(0, -angle, 0)
			* CFrame.new(0, 0, -ringLook.Radius)
		seg.Material = Enum.Material.Neon
		seg.Color = look.Color
		seg.Transparency = ringLook.Transparency
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.CastShadow = false
		seg.Parent = host
	end
	-- the beam: taller for better tiers
	local height = Drops.BeamHeight[item.Rarity] or 0
	if height > 0 then
		local beam = Instance.new("Part")
		beam.Name = "Beam"
		beam.Shape = Enum.PartType.Cylinder
		-- the beam starts ABOVE the floating piece, so it never hides it (Asta 3 round 3)
		local start = Drops.FloatHeight + Drops.WeaponSize / 2 + 0.3
		beam.Size = Vector3.new(height, 0.2 + look.Rank * 0.04, 0.2 + look.Rank * 0.04)
		beam.CFrame = CFrame.new(base + Vector3.new(0, start + height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		beam.Material = Enum.Material.Neon
		beam.Color = look.Color
		beam.Transparency = 0.5
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Parent = host
	end
	-- the name in its tier colour
	-- set up like the Armory labels, which render on phones (Asta 3: the AlwaysOnTop / scale-sized
	-- one never showed): offset size, explicit Adornee, above the piece's top
	local gui = Instance.new("BillboardGui")
	gui.Name = "LootName"
	gui.Adornee = host
	gui.Size = UDim2.fromOffset(200, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, Drops.WeaponSize / 2 + 0.8, 0)
	gui.MaxDistance = Drops.LabelDistance
	gui.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextWrapped = true
	text.TextColor3 = look.Color
	text.TextStrokeTransparency = 0.3
	text.Text = item.Name
	text.Parent = gui
	gui.Parent = host
	CollectionService:AddTag(host, LOOT_TAG)
	table.insert(drops, {
		host = host,
		model = model :: any,
		id = id,
		owner = owner,
		shownAt = os.clock(),
		expiresAt = os.clock() + Drops.FlySeconds,
	})
end

local function collect(drop: Drop)
	local player = drop.owner
	local item = GearConfig.Items[drop.id]
	if not item or player.Parent == nil then
		return
	end
	local result, worn = GearService.give(player, drop.id)
	local slotName = string.lower(item.Slot)
	if result == "new" then
		local template = if worn then GearLootConfig.Text.FoundWorn else GearLootConfig.Text.Found
		RewardService.notify(player, fill(template, { tier = item.Rarity, slot = slotName, name = item.Name }))
		print(`[GearLoot] {player.Name} found {drop.id}{if worn then " (wearing)" else ""}`)
	elseif result == "duplicate" then
		local coins = Drops.SalvageCoins[item.Rarity] or 3
		RewardService.addCoins(player, coins, "gear salvage")
		RewardService.notify(player, fill(GearLootConfig.Text.Salvaged, { name = item.Name, coins = coins }))
	end
end

local function update()
	local now = os.clock()
	for i = #drops, 1, -1 do
		local drop = drops[i]
		local player = drop.owner
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local gone = player.Parent == nil
		local near = root
			and root:IsA("BasePart")
			and now >= drop.shownAt + Drops.ShowSeconds
			and (root.Position - drop.host.Position).Magnitude <= Drops.PickupRange
		if gone or near or now >= drop.expiresAt then
			if not gone then
				collect(drop)
			end
			drop.host:Destroy()
			table.remove(drops, i)
		end
	end
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	local model = target.model
	if target.player or target.team ~= "Creatures" or not model then
		return
	end
	if model:GetAttribute("WorldBoss") == true then
		return -- the hourly world boss shares its loot with everyone who fought (WorldBossService.dropFor)
	end
	local credited = KillCredit.credited(target, info) -- the killer + wild helpers: each rolls their own drop
	if #credited == 0 then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local at = if root and root:IsA("BasePart") then root.Position else model:GetPivot().Position
	if inArena(at, model) then
		return
	end
	-- the tier from thread "Lucky 2"; until it is in the game, elites count as Epic and the world boss as Boss
	local tierAttr = model:GetAttribute("Tier")
	local tier = if type(tierAttr) == "string" and Drops.Weights[tierAttr]
		then tierAttr
		elseif model:GetAttribute("WildBoss") == true then "Boss"
		elseif model:GetAttribute("EliteAffix") ~= nil then "Epic"
		else "Common"
	for i, player in credited do
		-- helpers' drops land on a small ring around the killer's, so name labels don't overlap
		local spot = if i == 1 then at else at + Vector3.new(math.cos(i * 2.1), 0, math.sin(i * 2.1)) * Drops.RingSpread
		if PlayerData.get(player) then
			local count = dry[player] or (Drops.PityKills - Drops.FirstDropKills)
			count += 1
			local chance = Drops.Chance[tier] or Drops.Chance.Common
			if count < Drops.PityKills and rng:NextNumber() > chance then
				dry[player] = count
			else
				dry[player] = 0
				for _ = 1, Drops.Count[tier] or 1 do
					local id = rollItem(tier, classOf(player))
					if id then
						spawnDrop(spot, id, player)
					end
				end
			end
		end
	end
end

-- `count` gear drops of a `tier` kill for `player` at `at` (only they can take them). Used by the
-- hourly world boss so every fighter gets their own loot, not just the one who landed the last hit.
function GearLootService.dropFor(player: Player, tier: string, at: Vector3, count: number)
	if player.Parent == nil or not PlayerData.get(player) then
		return
	end
	-- several pieces land on a ring, so their name labels do not overlap (Studio 1.12)
	local turn = rng:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local id = rollItem(tier, classOf(player))
		if id then
			local a = turn + (i / count) * math.pi * 2
			local ring = if count > 1 then Vector3.new(math.cos(a), 0, math.sin(a)) * Drops.RingSpread else Vector3.zero
			spawnDrop(at + ring, id, player)
		end
	end
end

-- Straight into the bag, no drop on the ground (a player leaving before their loot landed).
function GearLootService.giveNow(player: Player, tier: string, count: number)
	if not PlayerData.get(player) then
		return
	end
	for _ = 1, count do
		local id = rollItem(tier, classOf(player))
		if id then
			GearService.give(player, id)
		end
	end
end

local function validEquip(id: any): boolean
	return type(id) == "string" and #id <= 64 and GearConfig.Items[id] ~= nil
end

-- Studio only (testers set these on workspace from the command bar / MCP; cleared after use):
--   Test_GearDrop = "<id>" | "<Tier>"  -- a drop in front of every player (a tier = a random item of it)
--   Test_GearGive = "<id>" | "<Tier>" | "all"  -- straight into every player's bag (worn if better)
--   Test_GearWear = "<id>"             -- every player who owns it wears / takes it off
local function testHooks()
	if not RunService:IsStudio() then
		return
	end
	local function idsFor(value: string): { string }
		if GearConfig.Items[value] then
			return { value }
		end
		local out: { string } = {}
		for _, baseId in GearLootConfig.BaseOrder do
			for _, tier in GearLootConfig.Tiers do
				if value == "all" or value == tier then
					table.insert(out, GearLootConfig.id(baseId, tier))
				end
			end
		end
		return out
	end
	local function on(name: string, handler: (string) -> ())
		workspace:GetAttributeChangedSignal(name):Connect(function()
			local value = workspace:GetAttribute(name)
			if type(value) ~= "string" then
				return
			end
			local ok, err = pcall(handler, value)
			if not ok then
				warn(`GearLoot {name}: {err}`)
			end
			workspace:SetAttribute(name, nil)
		end)
	end
	on("Test_GearDrop", function(value)
		local ids = idsFor(value)
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and #ids > 0 then
				local id = if GearConfig.Items[value] then value else ids[rng:NextInteger(1, #ids)]
				spawnDrop(root.Position + root.CFrame.LookVector * 12, id, player)
			end
		end
	end)
	on("Test_GearGive", function(value)
		for _, player in Players:GetPlayers() do
			for _, id in idsFor(value) do
				GearService.give(player, id)
			end
		end
	end)
	on("Test_GearWear", function(value)
		for _, player in Players:GetPlayers() do
			GearService.toggle(player, value)
		end
	end)
end

function GearLootService.start()
	local f = Instance.new("Folder")
	f.Name = FOLDER
	f.Parent = workspace
	folder = f
	HealthService.onDied(onDied)
	testHooks()
	Remotes.onEvent("GearEquip", validEquip, function(player: Player, id: string)
		local line = GearService.toggle(player, id)
		if line then
			RewardService.notify(player, line)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		dry[player] = nil
	end)
	-- Leaving (or shutdown) with gear still on the ground: it goes into the bag first.
	-- Both are registered before PlayerData.start(), so they run before its leave / shutdown save
	-- (audit 2.12 #11).
	local function keepDrops(player: Player?)
		for i = #drops, 1, -1 do
			local drop = drops[i]
			if player == nil or drop.owner == player then
				local ok, err = pcall(collect, drop)
				if not ok then
					warn(`GearLootService: keeping a drop failed: {err}`)
				end
				drop.host:Destroy()
				table.remove(drops, i)
			end
		end
	end
	PlayerService.onLeave(function(player: Player)
		keepDrops(player)
	end)
	game:BindToClose(function()
		keepDrops(nil)
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(update)
			if not ok then
				warn(`GearLootService update failed: {err}`)
			end
		end
	end)
end

return GearLootService

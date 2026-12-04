--!strict
-- The gear screen (thread "Gauche 5", rebuilt in "Gauche 6" after Nir 2.12: "where is the picture of
-- the item, how do I know what is on the hero and what is in the bag?"). Like an RPG inventory:
--   * Left: YOUR hero in 3D (a copy of your character, drag to turn) with the 8 gear sockets around
--     it, each showing the picture of what you wear there. Below: what all your gear adds up to.
--     The Weapon socket shows your class weapon when no found weapon enchants it.
--   * Right: the bag, one picture tile per piece, framed and lit in its rarity colour, a check on
--     what you wear and a gold dot on what is new. Tap a socket = only that kind; tap again = all.
--   * Tap a tile = a details card: big picture, stats compared with what you wear now (green / red),
--     the power line, and Wear / Take off.
-- Pictures: loot gear is built here from Shared.GearLootLooks; imported and Armory pieces and the
-- class weapons come from ReplicatedStorage.<UiConfig.GearBag.IconFolder> (server GearIcons).
-- Reads only the attributes GearService sets: GearOwned ("id,id,..."), Gear_<Slot>, Class. Sends
-- only GearEquip (the server checks you own it; the same id again takes it off).
-- Desktop: a "Gear" button next to Book; phones: the Menu sheet's Gear entry. +N = new since last look.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearLootConfig = require(ReplicatedStorage.Shared.Config.GearLootConfig)
local GearLootLooks = require(ReplicatedStorage.Shared.GearLootLooks)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local Look = UiConfig.GearBag
local W, H = Look.Size.X, Look.Size.Y
local LEFT_W = 272 -- hero column
local RIGHT_X = LEFT_W + 22
local RIGHT_W = W - RIGHT_X - 14
local TOP = 30 -- below the title plaque

type Item = GearConfig.Item

local GearBag = {}

function GearBag.toggle() end

-- ===== Small helpers =====

local function text(parent: Instance, value: string, size: number, font: Enum.Font?): TextLabel
	local label = UiKit.label(parent, value, size, font)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

local function frame(parent: Instance, size: UDim2, position: UDim2): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = position
	f.Parent = parent
	return f
end

local function rank(rarity: string): number
	local look = GearLootConfig.TierLooks[rarity]
	return if look then look.Rank else 0
end

local function rarityColor(rarity: string): Color3
	local r = GearConfig.Rarities[rarity]
	return if r then r.Color else Theme.TextColor
end

local function slotName(slot: string): string
	local plural = GearLootConfig.SlotNames[slot] or slot
	-- "Helmets" -> "Helmet" for one item; Armor stays
	return if string.sub(plural, -1) == "s" and slot ~= "Armor" then string.sub(plural, 1, -2) else plural
end

local function owned(player: Player): { string }
	local out: { string } = {}
	local value = player:GetAttribute("GearOwned")
	if type(value) == "string" then
		for id in string.gmatch(value, "[%w_]+") do
			if GearConfig.Items[id] then
				table.insert(out, id)
			end
		end
	end
	return out
end

local function wornId(player: Player, slot: string): string?
	local id = player:GetAttribute(`Gear_{slot}`)
	return if type(id) == "string" and id ~= "" and GearConfig.Items[id] then id else nil
end

local function className(player: Player): string?
	local kit = player:GetAttribute("Class")
	return if type(kit) == "string" and kit ~= "" then kit else nil
end

-- ===== Stats: the numbers that matter, as "higher is better" percentages =====

type Stat = { key: string, label: string, value: (Item) -> number?, unit: string }
local function share(field: string): (Item) -> number?
	return function(item: Item): number?
		local v = (item :: any)[field]
		return if type(v) == "number" then v * 100 else nil
	end
end
local STATS: { Stat } = {
	{
		key = "Might",
		label = "Damage",
		unit = "%",
		value = function(item: Item): number?
			return if item.Might then (item.Might - 1) * 100 else nil
		end,
	},
	{
		key = "DamageTaken",
		label = "Protection",
		unit = "%",
		value = function(item: Item): number?
			return if item.DamageTaken then (1 - item.DamageTaken) * 100 else nil
		end,
	},
	{ key = "BarrierShare", label = "Barrier", unit = "% HP", value = share("BarrierShare") },
	{ key = "LifeSteal", label = "Life steal", unit = "%", value = share("LifeSteal") },
	{ key = "Regen", label = "Regen", unit = "% HP/s", value = share("Regen") },
	{ key = "Thorns", label = "Thorns", unit = "%", value = share("Thorns") },
	{ key = "BurnShare", label = "Burn", unit = "%", value = share("BurnShare") },
	{
		key = "SlowSeconds",
		label = "Slow",
		unit = " s",
		value = function(item: Item): number?
			return item.SlowSeconds
		end,
	},
}

local function fmt(n: number): string
	local r = math.floor(n * 10 + 0.5) / 10
	return if r == math.floor(r) then tostring(math.floor(r)) else string.format("%.1f", r)
end

-- ===== Pictures =====

local iconFolder: Instance? = nil
local templates: { [string]: Model | false } = {}

local function skinOrb(item: Item): Model
	local model = Instance.new("Model")
	local orb = Instance.new("Part")
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * 1.2
	orb.Material = Enum.Material.Neon
	orb.Color = item.Color
	orb.Anchored = true
	orb.Parent = model
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.12, 2, 2)
	ring.Material = Enum.Material.Neon
	ring.Color = item.Accent or item.Color
	ring.Transparency = 0.35
	ring.Anchored = true
	ring.CFrame = CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(20), 0, 0)
	ring.Parent = model
	model.PrimaryPart = orb
	return model
end

-- Puts a character copy in its rest pose (the copy keeps the frame of the animation it was cloned in:
-- a hero stuck mid-stride). Motor6D joints go back to C0 * C1^-1; gear welded on keeps its place
-- on its body part. Call it while the copy is outside the world (no joint solving).
local function restPose(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	type Edge = { other: BasePart, rel: CFrame }
	local edges: { [BasePart]: { Edge } } = {}
	local function link(a: BasePart?, b: BasePart?, rel: CFrame)
		if not a or not b or a == b then
			return
		end
		edges[a] = edges[a] or {}
		table.insert(edges[a], { other = b, rel = rel })
		edges[b] = edges[b] or {}
		table.insert(edges[b], { other = a, rel = rel:Inverse() })
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			link(d.Part0, d.Part1, d.C0 * d.C1:Inverse())
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then -- welds: keep the parts as placed
			local p0: BasePart?, p1: BasePart? = (d :: any).Part0, (d :: any).Part1
			if p0 and p1 then
				link(p0, p1, p0.CFrame:ToObjectSpace(p1.CFrame))
			end
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			-- the plain avatar's joints (Asta 3, 2.12: 15 of these, no Motor6D): rest = the attachments meet
			local a = d.Attachment0.Parent
			local b = d.Attachment1.Parent
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				link(a, b, d.Attachment0.CFrame * d.Attachment1.CFrame:Inverse())
			end
		elseif d:IsA("RigidConstraint") and d.Attachment0 and d.Attachment1 then
			local a = d.Attachment0.Parent
			local b = d.Attachment1.Parent
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				link(a, b, a.CFrame:ToObjectSpace(b.CFrame))
			end
		end
	end
	local done: { [BasePart]: boolean } = { [root] = true }
	local queue: { BasePart } = { root }
	while #queue > 0 do
		local part = table.remove(queue, 1) :: BasePart
		for _, edge in edges[part] or {} do
			if not done[edge.other] then
				done[edge.other] = true
				edge.other.CFrame = part.CFrame * edge.rel
				table.insert(queue, edge.other)
			end
		end
	end
end

-- Neon has no glow inside a ViewportFrame: it renders as flat, glaring colour (Asta 3, 2.12, the
-- Legendary trim). In pictures it becomes polished metal of a slightly deeper colour instead.
local function tame(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			d.Material = Enum.Material.Metal
			d.Color = d.Color:Lerp(Color3.new(0, 0, 0), Look.NeonDarken)
		end
	end
end

local function template(id: string): Model?
	local cached = templates[id]
	if cached ~= nil then
		return if cached then cached else nil
	end
	local item = GearConfig.Items[id]
	local model: Model? = nil
	local fromServer = if iconFolder then iconFolder:FindFirstChild(id) else nil
	if fromServer and fromServer:IsA("Model") then
		model = fromServer:Clone()
	elseif item and item.Base then
		local ok, built = pcall(GearLootLooks.any, id, item)
		model = if ok then built else nil
	elseif item and item.Slot == "Skin" then
		model = skinOrb(item)
	end
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BillboardGui") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		tame(model)
		templates[id] = model
	elseif fromServer == nil and iconFolder == nil then
		-- the server folder has not arrived yet: try again next time
		return nil
	else
		templates[id] = false
	end
	return model
end

-- Frames the model in a square ViewportFrame: turned IconYaw, seen from IconPitch above.
local function frameCamera(viewport: ViewportFrame, model: Model, yaw: number, pitch: number, fill: number)
	local camera = viewport.CurrentCamera or Instance.new("Camera")
	camera.FieldOfView = Look.IconFov
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude / 2
	local dist = radius / math.sin(math.rad(Look.IconFov / 2)) * fill
	local turn = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
	local center = cf.Position
	camera.CFrame = CFrame.lookAt(center + turn:VectorToWorldSpace(Vector3.new(0, 0, -dist)), center)
end

local function newViewport(parent: Instance): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Look.IconAmbient
	viewport.LightColor = Look.IconLight
	viewport.ZIndex = 2 -- above a well's plate
	viewport.LightDirection = Vector3.new(0.6, -1, 1)
	viewport.Parent = parent
	return viewport
end

-- The item's picture inside `parent` (fills it). false = no picture (the caller shows a letter).
local function picture(parent: Instance, id: string): boolean
	local base = template(id)
	if not base then
		return false
	end
	local model = base:Clone()
	local item = GearConfig.Items[id]
	local slot = if item then item.Slot else "Weapon"
	-- swords and weapons lie across the tile like in every RPG bag
	local tilt = if slot == "Weapon" or string.sub(id, 1, 6) == "Class_"
		then CFrame.Angles(0, 0, math.rad(-42))
		else CFrame.identity
	model:PivotTo(tilt)
	local viewport = newViewport(parent)
	model.Parent = viewport
	local yaw = if slot == "Cape" then 180 - Look.IconYaw else Look.IconYaw
	frameCamera(viewport, model, yaw, Look.IconPitch, if slot == "Weapon" then Look.WeaponFill else Look.ItemFill)
	return true
end

-- An empty socket shows a dim grey outline of that kind of gear (like the silhouettes in RPG menus).
local ghostIds: { [string]: string | false } = {}
local function ghost(parent: Instance, slot: string): boolean
	local pick = ghostIds[slot]
	if pick == nil then
		pick = false
		for id, item in GearConfig.Items do
			if item.Slot == slot and (item.Base ~= nil or slot == "Skin") and item.Rarity == "Common" then
				pick = id
				break
			end
		end
		if not pick then
			for id, item in GearConfig.Items do
				if item.Slot == slot and (item.Base ~= nil or slot == "Skin") then
					pick = id
					break
				end
			end
		end
		ghostIds[slot] = pick
	end
	if not pick or not picture(parent, pick :: string) then
		return false
	end
	local viewport = parent:FindFirstChildOfClass("ViewportFrame")
	if viewport then
		for _, d in viewport:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(150, 130, 105)
				d.Material = Enum.Material.SmoothPlastic
			end
		end
		viewport.ImageTransparency = 0.55
	end
	return true
end

-- ===== Tiles =====

-- A rarity-lit well: dark at the top, the rarity colour glowing up from the bottom, rarity rim.
local function well(parent: Instance, size: UDim2, position: UDim2, color: Color3, thick: number): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Look.TileBase:Lerp(color, Look.TileGlow)
	UiKit.corner(f, 6)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(0.42, 0.42, 0.42), Color3.new(1, 1, 1))
	g.Parent = f
	UiKit.sheen(UiKit.stroke(f, color, 0, thick))
	if Look.PlateTransparency < 1 then
		local plate = Instance.new("Frame")
		plate.Name = "Plate"
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.Position = UDim2.fromScale(0.5, 0.5)
		plate.Size = UDim2.fromScale(Look.PlateSize, Look.PlateSize)
		local lift = 0
		for name, r in GearConfig.Rarities do
			if r.Color == color then
				lift = Look.PlateLift[name] or 0
			end
		end
		plate.BackgroundColor3 = Look.TileBase:Lerp(Look.PlateLight, lift)
		plate.BackgroundTransparency = Look.PlateTransparency
		plate.BorderSizePixel = 0
		plate.ZIndex = 1
		UiKit.corner(plate, 999)
		plate.Parent = f
	end
	local gem = UiKit.gem(f, UDim2.new(1, -8, 1, -8), color, 9)
	gem.ZIndex = 3
	f.Parent = parent
	return f
end

local function letter(parent: Instance, slot: string, color: Color3)
	local l = UiKit.label(parent, string.sub(slotName(slot), 1, 1), 30)
	l.TextColor3 = color
	l.TextTransparency = 0.3
end

-- a green "WORN" ribbon along the bottom of a tile
-- a green check badge in the top-right corner of what you wear
local function wornBadge(parent: Instance)
	local b = Instance.new("Frame")
	b.Name = "Worn"
	b.Size = UDim2.fromOffset(22, 22)
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -3, 0, 3)
	b.BackgroundColor3 = Theme.Emerald
	b.BorderSizePixel = 0
	b.ZIndex = 4
	UiKit.corner(b, 11)
	UiKit.stroke(b, Theme.TextColor, 0, 1.5)
	local t = UiKit.label(b, "✔", 15)
	t.ZIndex = 4
	t.TextStrokeTransparency = 1
	b.Parent = parent
end

local function newDot(parent: Instance)
	local d = Instance.new("Frame")
	d.Name = "NewDot"
	d.Size = UDim2.fromOffset(12, 12)
	d.Position = UDim2.fromOffset(5, 5)
	d.BackgroundColor3 = Look.NewDot
	d.BorderSizePixel = 0
	d.ZIndex = 4
	UiKit.corner(d, 6)
	UiKit.stroke(d, Theme.Ink, 0.2, 1)
	d.Parent = parent
end

-- ===== The screen =====

function GearBag.start()
	local player = Players.LocalPlayer
	local remote = Net.getEvent("GearEquip")
	local gui = UiKit.screen("GearBag", 22)
	local compact = UiKit.compact()

	iconFolder = ReplicatedStorage:FindFirstChild(Look.IconFolder)
	if not iconFolder then
		task.spawn(function()
			iconFolder = ReplicatedStorage:WaitForChild(Look.IconFolder, 60)
			table.clear(templates)
		end)
	end

	local open = UiKit.button(gui, "Gear", UDim2.fromOffset(90, 44), UDim2.fromOffset(422, 112)) -- right of Book
	open.Name = "OpenGear"
	open.Visible = not compact -- phones: Gear lives in the Menu sheet

	local setOpen: (boolean) -> ()
	-- Named "Panel": HudVisibility looks for it.
	local panel = UiKit.window(gui, UDim2.fromOffset(W, H), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), {
		title = "Gear",
		onClose = function()
			setOpen(false)
		end,
		gem = Theme.Ruby,
		blur = true,
	})
	panel.Visible = false

	-- ----- left: the hero -----
	local heroCol = frame(panel, UDim2.fromOffset(LEFT_W, H - TOP - 12), UDim2.fromOffset(12, TOP))
	local stage = Instance.new("Frame")
	stage.Name = "Hero"
	stage.Size = UDim2.new(1, -2 * (Look.Socket + 10), 0, 4 * Look.Socket + 3 * 8)
	stage.Position = UDim2.fromOffset(Look.Socket + 10, 8)
	stage.BackgroundColor3 = Color3.fromRGB(96, 74, 52)
	stage.BorderSizePixel = 0
	UiKit.corner(stage, 8)
	local stageLight = Instance.new("UIGradient")
	stageLight.Rotation = 90
	stageLight.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(0.45, 0.45, 0.45)),
		ColorSequenceKeypoint.new(0.6, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.new(0.35, 0.35, 0.35)),
	})
	stageLight.Parent = stage
	UiKit.stroke(stage, Theme.Bronze, 0.2, 1)
	stage.Parent = heroCol
	local plinth = Instance.new("Frame") -- a soft gold pool of light at the hero's feet
	plinth.Size = UDim2.new(0.8, 0, 0, 16)
	plinth.AnchorPoint = Vector2.new(0.5, 1)
	plinth.Position = UDim2.new(0.5, 0, 1, -6)
	plinth.BackgroundColor3 = Theme.Gold
	plinth.BackgroundTransparency = 0.72
	plinth.BorderSizePixel = 0
	UiKit.corner(plinth, 8)
	plinth.Parent = stage
	local heroView = newViewport(stage)
	heroView.Name = "View"
	local heroWorld = Instance.new("WorldModel")
	heroWorld.Parent = heroView
	local heroYaw = Look.HeroYaw
	local heroCopy: Model? = nil

	local dragHint = text(heroCol, "Drag to turn", 15, Theme.BodyFont)
	dragHint.TextXAlignment = Enum.TextXAlignment.Center
	dragHint.TextColor3 = Theme.MutedText
	dragHint.Position = UDim2.fromOffset(Look.Socket + 10, 8 + stage.Size.Y.Offset + 2)
	dragHint.Size = UDim2.new(1, -2 * (Look.Socket + 10), 0, 17)

	-- what everything you wear adds up to
	local sumBox = Instance.new("Frame")
	sumBox.Size = UDim2.new(1, 0, 0, 66)
	sumBox.Position = UDim2.new(0, 0, 1, -66)
	UiKit.inset(sumBox)
	sumBox.Parent = heroCol
	local sumTitle = text(sumBox, "Your gear gives", 15, Theme.BodyFont)
	sumTitle.TextColor3 = Theme.Gold
	sumTitle.Size = UDim2.new(1, -16, 0, 18)
	sumTitle.Position = UDim2.fromOffset(8, 4)
	local sumText = text(sumBox, "", 16, Theme.BodyFont)
	sumText.Size = UDim2.new(1, -16, 0, 40)
	sumText.Position = UDim2.fromOffset(8, 22)
	sumText.TextWrapped = true
	sumText.TextScaled = true -- many powers: shrink a little rather than spill out of the box
	local sumCap = Instance.new("UITextSizeConstraint")
	sumCap.MaxTextSize = 16
	sumCap.MinTextSize = 10
	sumCap.Parent = sumText
	sumText.TextYAlignment = Enum.TextYAlignment.Top

	-- the sockets
	local sockets: { [string]: Frame } = {}
	local filter: string? = nil -- nil = all; else a slot
	local bagEmpty = false
	local shownFilter: string? = "none"
	local render: () -> ()
	local showDetails: (string) -> ()
	local function socketAt(slot: string, x: number, y: number)
		local holder = frame(heroCol, UDim2.fromOffset(Look.Socket, Look.Socket), UDim2.fromOffset(x, y))
		holder.Name = slot
		sockets[slot] = holder
	end
	for i, slot in Look.LeftSlots do
		socketAt(slot, 0, 8 + (i - 1) * (Look.Socket + 8))
	end
	for i, slot in Look.RightSlots do
		socketAt(slot, LEFT_W - Look.Socket, 8 + (i - 1) * (Look.Socket + 8))
	end

	-- ----- right: the bag -----
	local bagCol = frame(panel, UDim2.fromOffset(RIGHT_W, H - TOP - 12), UDim2.fromOffset(RIGHT_X, TOP))
	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(0, 2, 1, -20)
	divider.Position = UDim2.fromOffset(RIGHT_X - 12, TOP + 10)
	divider.BackgroundColor3 = Theme.Bronze
	divider.BackgroundTransparency = 0.3
	divider.BorderSizePixel = 0
	divider.Parent = panel

	local head = text(bagCol, "Bag", 18)
	head.TextColor3 = Theme.Gold
	head.Size = UDim2.new(1, -120, 0, 24)
	head.Position = UDim2.fromOffset(2, 6)
	local showAll = UiKit.button(bagCol, "Show all", UDim2.fromOffset(104, 30), UDim2.new(1, -106, 0, 3))
	showAll.TextSize = 14
	showAll.Activated:Connect(function()
		filter = nil
		render()
		MusicDirector.playUi("Click")
	end)

	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Items"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(0, 40)
	grid.Size = UDim2.new(1, 0, 1, -40)
	grid.ScrollBarThickness = 5
	grid.ScrollBarImageColor3 = Theme.Gold
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = bagCol
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingLeft = UDim.new(0, 3)
	pad.Parent = grid
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(Look.Tile, Look.Tile)
	layout.CellPadding = UDim2.fromOffset(Look.TileGap, Look.TileGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local empty = text(bagCol, "", 15, Theme.BodyFont)
	empty.Size = UDim2.new(1, -20, 0, 80)
	empty.Position = UDim2.fromOffset(6, 60)
	empty.TextWrapped = true
	empty.TextColor3 = Theme.MutedText
	empty.TextYAlignment = Enum.TextYAlignment.Top

	-- ----- details card (over the bag) -----
	local details = Instance.new("Frame")
	details.Name = "Details"
	details.Size = UDim2.fromScale(1, 1)
	details.BackgroundColor3 = Theme.PanelColor
	details.BorderSizePixel = 0
	details.Visible = false
	details.Active = true -- taps on the card never reach the tiles under it
	details.ZIndex = 10
	UiKit.corner(details, 6)
	UiKit.shade(details, 0.7)
	UiKit.stroke(details, Theme.Bronze, 0.1, 1)
	details.Parent = bagCol

	-- new = owned ids you have not seen in the bag yet (this session; the first load counts as seen)
	local seenIds: { [string]: boolean } = {}
	local primed = false
	local function prime()
		if primed or player:GetAttribute("GearOwned") == nil then
			return
		end
		primed = true
		for _, id in owned(player) do
			seenIds[id] = true
		end
	end
	prime()
	local function newCount(): number
		local n = 0
		for _, id in owned(player) do
			if not seenIds[id] then
				n += 1
			end
		end
		return n
	end
	local function badge()
		prime()
		local n = if primed then newCount() else 0
		open.Text = if n > 0 then `Gear +{n}` else "Gear"
	end

	-- ----- hero copy -----
	local function placeHero()
		local copy = heroCopy
		if not copy then
			return
		end
		copy:PivotTo(CFrame.Angles(0, math.rad(heroYaw), 0))
		local camera = heroView.CurrentCamera or Instance.new("Camera")
		camera.FieldOfView = 26
		camera.Parent = heroView
		heroView.CurrentCamera = camera
		local box, size = copy:GetBoundingBox()
		local height = math.max(size.Y, 4)
		local dist = (height / 2) / math.tan(math.rad(13)) * 1.08
		local center = Vector3.new(0, box.Position.Y, 0) -- x/z on the body: capes and staffs skew the box
		camera.CFrame = CFrame.lookAt(center + Vector3.new(0, height * 0.06, -dist), center)
	end
	local function copyHero()
		local character = player.Character
		if heroCopy then
			heroCopy:Destroy()
			heroCopy = nil
		end
		if not character or not character.PrimaryPart then
			return
		end
		local was = character.Archivable
		character.Archivable = true
		local ok, copy = pcall(function(): Model
			return character:Clone()
		end)
		character.Archivable = was
		if not ok or not copy then
			return
		end
		for _, d in copy:GetDescendants() do
			if
				d:IsA("BaseScript")
				or d:IsA("Sound")
				or d:IsA("BillboardGui")
				or d:IsA("Light")
				or d:IsA("ParticleEmitter")
				or d:IsA("Trail")
				or d:IsA("Beam")
				or d:IsA("ForceField")
			then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "HumanoidRootPart" then
					d.Transparency = 1
				end
			elseif d:IsA("Humanoid") then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
		tame(copy)
		local ok2 = pcall(restPose, copy)
		if not ok2 then
			warn("[GearBag] hero rest pose failed; showing the copy as cloned")
		end
		copy.Parent = heroWorld
		heroCopy = copy
		placeHero()
	end

	local dragging: InputObject? = nil
	local lastX = 0
	heroView.Active = true
	heroView.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = input
			lastX = input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not dragging or not panel.Visible then
			return
		end
		if
			input == dragging
			or (
				input.UserInputType == Enum.UserInputType.MouseMovement
				and dragging.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			heroYaw += (input.Position.X - lastX) * Look.DragTurn
			lastX = input.Position.X
			placeHero()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)

	-- ----- rendering -----
	local function clear(parent: Instance, keep: Instance?)
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") and child ~= keep then
				child:Destroy()
			end
		end
	end

	local function classItemText(kit: string?): string
		local weapon = if kit then Look.ClassWeapons[kit] else nil
		return weapon or "Class weapon"
	end

	local function drawSocket(slot: string)
		local holder = sockets[slot]
		clear(holder)
		local id = wornId(player, slot)
		local item = if id then GearConfig.Items[id] else nil
		local color = if item then rarityColor(item.Rarity) else Theme.Bronze
		local isFilter = filter == slot
		local w = well(holder, UDim2.fromScale(1, 1), UDim2.new(), color, if isFilter then 3 else 2)
		if not item then
			w.BackgroundColor3 = Look.TileBase
		end
		if isFilter then
			local s = w:FindFirstChildOfClass("UIStroke")
			if s then
				s.Color = Theme.Gold
			end
		end
		local shown = false
		if id then
			shown = picture(w, id)
		elseif slot == "Weapon" then
			local kit = className(player)
			if kit and iconFolder and iconFolder:FindFirstChild(`Class_{kit}`) then
				templates[`Class_{kit}`] = nil
				shown = picture(w, `Class_{kit}`)
			end
		end
		if not shown and not item then
			shown = ghost(w, slot)
		end
		if not shown then
			letter(w, slot, if item then color else Theme.Bronze)
		end
		local caption = UiKit.label(w, slotName(slot), 13, Theme.BodyFont)
		caption.Size = UDim2.new(1, 0, 0, 16)
		caption.AnchorPoint = Vector2.new(0, 1)
		caption.Position = UDim2.fromScale(0, 1)
		caption.TextColor3 = if item then Theme.TextColor else Theme.MutedText
		caption.TextStrokeTransparency = 0.2
		caption.ZIndex = 3
		local hit = Instance.new("TextButton")
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = w
		hit.Activated:Connect(function()
			MusicDirector.playUi("Click")
			-- one tap = only that kind in the bag (Asta 3: opening the card first took 2 taps)
			filter = if filter == slot then nil else slot
			details.Visible = false
			render()
		end)
	end

	local function summary()
		local might, protect, barrier, steal, regen, thorns = 1, 1, 0, 0, 0, 0
		for _, slot in Look.SlotOrder do
			local id = wornId(player, slot)
			local item = if id then GearConfig.Items[id] else nil
			if item then
				might *= item.Might or 1
				protect *= item.DamageTaken or 1
				barrier += item.BarrierShare or 0
				steal += item.LifeSteal or 0
				regen += item.Regen or 0
				thorns += item.Thorns or 0
			end
		end
		local function pct(n: number): number
			return math.floor(n * 100 + 0.5)
		end
		-- whole numbers and one entry per power, so it fits two lines on a phone (Asta 3: it was cut)
		local parts: { string } = {}
		if might > 1.0001 then
			table.insert(parts, `Damage +{pct(might - 1)}%`)
		end
		if protect < 0.9999 then
			table.insert(parts, `Protection +{pct(1 - protect)}%`)
		end
		if barrier > 0 then
			table.insert(parts, `Barrier {pct(barrier)}%`)
		end
		if steal > 0 then
			table.insert(parts, `Life steal {pct(steal)}%`)
		end
		if regen > 0 then
			table.insert(parts, `Regen {fmt(regen * 100)}%/s`)
		end
		if thorns > 0 then
			table.insert(parts, `Thorns {pct(thorns)}%`)
		end
		sumText.Text = if #parts > 0 then table.concat(parts, ",  ") else "Nothing yet: wear gear to get stronger."
	end

	-- Pictures are made only for tiles that scroll into view (a full bag is 170 pieces; phones).
	local waiting: { { well: Frame, id: string } } = {}
	local function fillVisible()
		if #waiting == 0 or not grid.Visible or grid.AbsoluteSize.Y < 1 then
			return
		end
		local top = grid.AbsolutePosition.Y - Look.Tile * 2
		local bottom = grid.AbsolutePosition.Y + grid.AbsoluteSize.Y + Look.Tile * 2
		for i = #waiting, 1, -1 do
			local entry = waiting[i]
			local y = entry.well.AbsolutePosition.Y
			if entry.well.Parent == nil then
				table.remove(waiting, i)
			elseif y >= top and y <= bottom then
				table.remove(waiting, i)
				local item = GearConfig.Items[entry.id]
				if not picture(entry.well, entry.id) then
					letter(entry.well, item.Slot, rarityColor(item.Rarity))
				end
			end
		end
	end
	grid:GetPropertyChangedSignal("CanvasPosition"):Connect(fillVisible)
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(fillVisible)
	grid:GetPropertyChangedSignal("Visible"):Connect(fillVisible)
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fillVisible)

	local function tile(id: string, order: number, isNew: boolean, worn: boolean)
		local item = GearConfig.Items[id]
		local color = rarityColor(item.Rarity)
		local holder = frame(grid, UDim2.new(), UDim2.new())
		holder.LayoutOrder = order
		local w = well(holder, UDim2.fromScale(1, 1), UDim2.new(), color, if worn then 3 else 2)
		table.insert(waiting, { well = w, id = id })
		if worn then
			wornBadge(w)
		end
		if isNew then
			newDot(w)
		end
		local hit = Instance.new("TextButton")
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = w
		hit.Activated:Connect(function()
			MusicDirector.playUi("Click")
			seenIds[id] = true
			local dot = w:FindFirstChild("NewDot")
			if dot then
				dot:Destroy()
			end
			showDetails(id)
			badge()
		end)
	end

	local function classTile(order: number)
		local kit = className(player)
		local holder = frame(grid, UDim2.new(), UDim2.new())
		holder.LayoutOrder = order
		local w = well(holder, UDim2.fromScale(1, 1), UDim2.new(), Theme.Gold, 2)
		local shown = false
		if kit and iconFolder and iconFolder:FindFirstChild(`Class_{kit}`) then
			shown = picture(w, `Class_{kit}`)
		end
		if not shown then
			letter(w, "Weapon", Theme.Gold)
		end
		local hit = Instance.new("TextButton")
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = w
		hit.Activated:Connect(function()
			MusicDirector.playUi("Click")
			showDetails("Class")
		end)
	end

	render = function()
		prime()
		for _, slot in Look.SlotOrder do
			drawSocket(slot)
		end
		summary()
		clear(grid)
		table.clear(waiting)
		if filter ~= shownFilter then
			grid.CanvasPosition = Vector2.zero -- a new list starts at the top (Asta 3: opened at the bottom)
			shownFilter = filter
		end
		local ids = owned(player)
		local wornSet: { [string]: boolean } = {}
		for _, slot in Look.SlotOrder do
			local id = wornId(player, slot)
			if id then
				wornSet[id] = true
			end
		end
		local list: { string } = {}
		for _, id in ids do
			if filter == nil or GearConfig.Items[id].Slot == filter then
				table.insert(list, id)
			end
		end
		local slotRank: { [string]: number } = {}
		for i, slot in Look.SlotOrder do
			slotRank[slot] = i
		end
		table.sort(list, function(a: string, b: string): boolean
			local ia, ib = GearConfig.Items[a], GearConfig.Items[b]
			local na, nb = not seenIds[a], not seenIds[b]
			if na ~= nb then
				return na
			end
			if rank(ia.Rarity) ~= rank(ib.Rarity) then
				return rank(ia.Rarity) > rank(ib.Rarity)
			end
			if ia.Slot ~= ib.Slot then
				return (slotRank[ia.Slot] or 99) < (slotRank[ib.Slot] or 99)
			end
			return ia.Name < ib.Name
		end)
		local order = 0
		if filter == "Weapon" then
			order += 1
			classTile(order)
		end
		for _, id in list do
			order += 1
			tile(id, order, primed and not seenIds[id], wornSet[id] == true)
		end
		local label = if filter then (GearLootConfig.SlotNames[filter] or filter) else "Bag"
		head.Text = `{label}  ({#list})`
		task.defer(fillVisible) -- after the grid layout has placed the new tiles
		showAll.Visible = filter ~= nil and not details.Visible
		bagEmpty = #list == 0 and filter ~= "Weapon"
		empty.Visible = bagEmpty and not details.Visible
		empty.Text = if filter == "Skin"
			then "Skins are made at the Armory in town."
			elseif
				filter
			then `No {string.lower(GearLootConfig.SlotNames[filter] or filter)} yet. Monsters in the wild drop gear: stronger monsters drop rarer gear.`
			else "Your bag is empty. Monsters in the wild drop gear: stronger monsters drop rarer gear."
	end

	-- the details card for one id ("Class" = your class weapon)
	showDetails = function(id: string)
		clear(details)
		details.Visible = true
		local isClass = id == "Class"
		local item: Item? = if isClass then nil else GearConfig.Items[id]
		local kit = className(player)
		local color = if item then rarityColor(item.Rarity) else Theme.Gold

		local big = well(details, UDim2.fromOffset(176, 176), UDim2.fromOffset(12, 12), color, 3)
		local shown = false
		if isClass then
			if kit and iconFolder and iconFolder:FindFirstChild(`Class_{kit}`) then
				shown = picture(big, `Class_{kit}`)
			end
		elseif item then
			shown = picture(big, id)
		end
		if not shown then
			letter(big, if item then item.Slot else "Weapon", color)
		end

		local x = 202
		local name = text(details, if item then item.Name else classItemText(kit), 22)
		name.TextColor3 = color
		name.Size = UDim2.new(1, -x - 10, 0, 26)
		name.Position = UDim2.fromOffset(x, 12)
		local sub = text(
			details,
			if item then `{item.Rarity} {slotName(item.Slot)}` else "Your class weapon",
			16,
			Theme.BodyFont
		)
		sub.TextColor3 = Theme.MutedText
		sub.Size = UDim2.new(1, -x - 10, 0, 18)
		sub.Position = UDim2.fromOffset(x, 38)

		local y = 62
		local wornNow: string? = if item then wornId(player, item.Slot) else nil
		local isWorn = item ~= nil and wornNow == id
		local other = if item and wornNow and wornNow ~= id then GearConfig.Items[wornNow] else nil
		if item then
			for _, stat in STATS do
				local v = stat.value(item)
				local was = if other then stat.value(other) else nil
				if v or (was and not isWorn) then
					local row = frame(details, UDim2.new(1, -x - 10, 0, 22), UDim2.fromOffset(x, y))
					local l = text(row, stat.label, 17, Theme.BodyFont)
					l.Size = UDim2.fromScale(0.5, 1)
					local val = text(row, `{fmt(v or 0)}{stat.unit}`, 17)
					val.Size = UDim2.fromScale(0.25, 1)
					val.Position = UDim2.fromScale(0.5, 0)
					if not isWorn then
						local diff = (v or 0) - (was or 0)
						if math.abs(diff) > 0.05 then
							local d = text(row, if diff > 0 then `+{fmt(diff)}` else `-{fmt(-diff)}`, 17)
							d.Size = UDim2.fromScale(0.25, 1)
							d.Position = UDim2.fromScale(0.75, 0)
							d.TextColor3 = if diff > 0 then Look.Better else Look.Worse
						end
					end
					y += 23
				end
			end
		end
		local lineText = if item
			then item.Text
			else "Weapons you find in the wild ENCHANT it: it glows and gets their power. Pick one in the Weapons list."
		if item and item.Slot == "Weapon" and kit and kit ~= "Warrior" then
			lineText ..= `  (enchants your {classItemText(kit)})`
		end
		if item and item.Set then
			local set = GearConfig.Sets[item.Set]
			if set then
				lineText ..= `\nSet: {set.Name}. {set.BonusText}`
			end
		end
		local line = text(details, lineText, 16, Theme.BodyFont)
		line.TextWrapped = true
		line.TextTruncate = Enum.TextTruncate.AtEnd
		line.TextYAlignment = Enum.TextYAlignment.Top
		line.Size = UDim2.new(1, -x - 10, 0, math.max(40, (H - TOP - 12) - y - 96))
		line.Position = UDim2.fromOffset(x, y + 4)

		local status = text(details, "", 16, Theme.BodyFont)
		status.Size = UDim2.new(1, -24, 0, 18)
		status.Position = UDim2.new(0, 12, 1, -82)
		if isClass then
			local enchant = wornId(player, "Weapon")
			status.Text = if enchant then `Enchanted by: {GearConfig.Items[enchant].Name}` else "No enchant yet"
			status.TextColor3 = Theme.MutedText
		elseif isWorn then
			status.Text = "You are wearing this"
			status.TextColor3 = Look.Better
		elseif other then
			status.Text = `Wearing now: {other.Name}`
			status.TextColor3 = rarityColor(other.Rarity)
		else
			status.Text = if item and item.Slot == "Weapon"
				then `Not on: your {classItemText(kit)} has no enchant yet`
				else `Nothing worn there yet`
			status.TextColor3 = Theme.MutedText
		end

		local back = UiKit.button(details, "Back", UDim2.fromOffset(110, 46), UDim2.new(0, 12, 1, -56))
		back.TextSize = 17
		back.Activated:Connect(function()
			details.Visible = false
			MusicDirector.playUi("Click")
		end)
		if item then
			local act = UiKit.button(
				details,
				if isWorn then "Take off" else "Wear",
				UDim2.new(1, -146, 0, 46),
				UDim2.new(0, 134, 1, -56),
				if isWorn then "Plain" else "Gold"
			)
			act.TextSize = 19
			act.Activated:Connect(function()
				remote:FireServer(id)
				MusicDirector.playUi("Click")
			end)
		end
	end

	local currentDetails: string? = nil
	local baseShow = showDetails
	showDetails = function(id: string)
		currentDetails = id
		baseShow(id)
	end
	details:GetPropertyChangedSignal("Visible"):Connect(function()
		if not details.Visible then
			currentDetails = nil
		end
		grid.Visible = not details.Visible
		head.Visible = not details.Visible
		showAll.Visible = filter ~= nil and not details.Visible
		empty.Visible = bagEmpty and not details.Visible
	end)

	setOpen = function(on: boolean)
		if on then
			panel.Visible = true
			details.Visible = false
			filter = nil
			copyHero()
			render()
			badge()
			MusicDirector.playUi("Whoosh")
		else
			-- what you saw is no longer new
			for _, id in owned(player) do
				seenIds[id] = true
			end
			badge()
			UiKit.hide(panel)
		end
	end
	GearBag.toggle = function()
		setOpen(not panel.Visible)
	end
	open.Activated:Connect(GearBag.toggle)

	local pending = 0
	local function changed()
		badge()
		if not panel.Visible then
			return
		end
		render()
		if currentDetails then
			baseShow(currentDetails)
		end
		-- the server re-dresses the hero: copy it again once that has happened
		pending += 1
		local token = pending
		task.delay(Look.RefreshDelay, function()
			if token == pending and panel.Visible then
				copyHero()
			end
		end)
	end
	player:GetAttributeChangedSignal("GearOwned"):Connect(changed)
	player:GetAttributeChangedSignal("Class"):Connect(changed)
	for _, slot in Look.SlotOrder do
		player:GetAttributeChangedSignal(`Gear_{slot}`):Connect(changed)
	end
	player.CharacterAdded:Connect(function()
		if panel.Visible then
			task.delay(1, copyHero)
		end
	end)
end

return GearBag

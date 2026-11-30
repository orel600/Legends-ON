--!strict
-- Town errands on screen (server ErrandService, numbers ErrandConfig). Reads player attributes only:
--   Errand = "text|progress|goal", ErrandReady, ErrandTurnIn (giver Id), ErrandOffers ("Id,Id"),
--   ErrandFind (Finds key).
-- 1. A slim line at the top centre, under the hunter's bounty line when that one shows (lobby only).
-- 2. A gold "!" over givers with a new errand for you, a "?" over the one to return to (grey until
--    ready); their prompt reads "Quest" then, "Talk" otherwise (set locally, per player).
-- 3. The active find spot gets a light beam you can see from afar; other find spots' prompts are off.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ErrandConfig = require(ReplicatedStorage.Shared.Config.ErrandConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local DONE_COLOR = Color3.fromRGB(110, 220, 120)
local OFFER_COLOR = Color3.fromRGB(255, 210, 70)
local WAIT_COLOR = Color3.fromRGB(190, 190, 190)
local BEAM_COLOR = Color3.fromRGB(255, 225, 120)
local HEIGHT = 18
local TOP = 32 -- same slot as BountyLine (under the compass)
local TOP_UNDER_BOUNTY = 54 -- BountyLine is 18 tall at 32: 4 px gap

local Errands = {}

local player = Players.LocalPlayer

local function inLobby(): boolean
	local zone = player:GetAttribute("Zone")
	return zone == "Town" or zone == "Meadow"
end

local function giverShort(id: string?): string
	for _, giver in ErrandConfig.Givers do
		if giver.Id == id then
			return string.match(giver.Name, "(%S+)$") or giver.Name
		end
	end
	return "the townsfolk"
end

---------------------------------------------------------------------------------------------------
-- 1. Line

local function startLine()
	local gui = UiKit.screen("ErrandLine")
	local panel = UiKit.panel(gui, UDim2.fromOffset(0, HEIGHT), UDim2.new(0.5, 0, 0, TOP), Vector2.new(0.5, 0))
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local label = UiKit.label(panel, "", 14, Theme.BodyFont)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	local sizeCap = Instance.new("UITextSizeConstraint")
	sizeCap.MaxTextSize = 13
	sizeCap.Parent = label

	local wasReady: boolean? = nil
	local function refresh()
		local raw = player:GetAttribute("Errand")
		local text, progress, goal
		if type(raw) == "string" then
			text, progress, goal = string.match(raw, "^(.*)|(%d+)|(%d+)$")
		end
		if not text or not inLobby() then
			panel.Visible = false
			wasReady = nil
			return
		end
		local bountyShown = type(player:GetAttribute("Bounty")) == "string"
		panel.Position = UDim2.new(0.5, 0, 0, if bountyShown then TOP_UNDER_BOUNTY else TOP)
		local ready = player:GetAttribute("ErrandReady") == true
		local p, g = tonumber(progress) or 0, math.max(1, tonumber(goal) or 1)
		panel.Visible = true
		if ready then
			label.Text = `✓ {text}: go to {giverShort(player:GetAttribute("ErrandTurnIn") :: string?)}`
			label.TextColor3 = DONE_COLOR
		else
			label.Text = if g > 1 then `{text}  {p}/{g}` else text
			label.TextColor3 = Theme.TextColor
		end
		if ready and wasReady == false then
			pop:pop(1.2, 0.3)
			MusicDirector.playUi("LevelUp")
		end
		wasReady = ready
	end

	for _, name in { "Errand", "ErrandReady", "ErrandTurnIn", "Bounty", "Zone" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

---------------------------------------------------------------------------------------------------
-- 2. Giver markers

type GiverView = { model: Model, board: BillboardGui, mark: TextLabel, prompt: ProximityPrompt? }
local givers: { GiverView } = {}

local function offersSet(): { [string]: boolean }
	local set = {}
	local raw = player:GetAttribute("ErrandOffers")
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

local function refreshGivers()
	local offers = offersSet()
	local turnIn = player:GetAttribute("ErrandTurnIn")
	local ready = player:GetAttribute("ErrandReady") == true
	for _, view in givers do
		local id = view.model:GetAttribute("GiverId")
		local text, color = "", OFFER_COLOR
		if turnIn == id then
			text, color = "?", if ready then OFFER_COLOR else WAIT_COLOR
		elseif offers[id] then
			text = "!"
		end
		view.mark.Text = text
		view.mark.TextColor3 = color
		view.board.Enabled = text ~= ""
		if view.prompt then
			view.prompt.ActionText = if text ~= "" then "Quest" else "Talk"
		end
	end
end

local function addGiver(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local root = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart")
	if not root then
		return
	end
	local board = Instance.new("BillboardGui")
	board.Name = "ErrandMark"
	board.Size = UDim2.fromScale(2.6, 2.6) -- studs: stays small on phones (30.11: 2.2 read weakly)
	local offset = instance:GetAttribute("MarkerOffset") -- e.g. stall keepers: above the awning
	board.StudsOffsetWorldSpace =
		Vector3.new(0, if type(offset) == "number" then offset else ErrandConfig.MarkerOffset, 0)
	board.MaxDistance = 140
	board.LightInfluence = 0
	board.Enabled = false
	board.Adornee = root
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromScale(1, 1)
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.TextStrokeTransparency = 0.2
	-- a thick dark outline so the mark reads on light walls too (Studio 30.11: cream tavern wall)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 16, 12)
	stroke.Thickness = 3
	stroke.Transparency = 0.1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = mark
	mark.Text = ""
	mark.Parent = board
	board.Parent = root
	table.insert(givers, {
		model = instance,
		board = board,
		mark = mark,
		prompt = instance:FindFirstChild("ErrandPrompt", true) :: ProximityPrompt?,
	})
	refreshGivers()
end

---------------------------------------------------------------------------------------------------
-- 3. Find beacons

type FindView = { model: Model, prompt: ProximityPrompt?, beam: BasePart? }
local finds: { FindView } = {}

local function refreshFinds()
	local active = player:GetAttribute("ErrandFind")
	local ready = player:GetAttribute("ErrandReady") == true
	for _, view in finds do
		local on = active ~= nil and view.model:GetAttribute("FindId") == active and not ready
		if view.prompt then
			view.prompt.Enabled = on
		end
		if on and not view.beam then
			local beam = Instance.new("Part")
			beam.Name = "ErrandBeam"
			beam.Anchored = true
			beam.CanCollide = false
			beam.CanQuery = false
			beam.CanTouch = false
			beam.CastShadow = false
			beam.Material = Enum.Material.Neon
			beam.Color = BEAM_COLOR
			beam.Transparency = 0.55
			beam.Shape = Enum.PartType.Cylinder
			local h = ErrandConfig.BeamHeight
			beam.Size = Vector3.new(h, 1.2, 1.2)
			beam.CFrame = CFrame.new(view.model:GetPivot().Position + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			beam.Parent = view.model
			view.beam = beam
		elseif not on and view.beam then
			view.beam:Destroy()
			view.beam = nil
		end
	end
end

local function addFind(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	table.insert(finds, {
		model = instance,
		prompt = instance:FindFirstChild("ErrandFindPrompt", true) :: ProximityPrompt?,
	})
	refreshFinds()
end

---------------------------------------------------------------------------------------------------

function Errands.start()
	startLine()
	for _, m in CollectionService:GetTagged("ErrandGiver") do
		addGiver(m)
	end
	CollectionService:GetInstanceAddedSignal("ErrandGiver"):Connect(addGiver)
	for _, m in CollectionService:GetTagged("ErrandFind") do
		addFind(m)
	end
	CollectionService:GetInstanceAddedSignal("ErrandFind"):Connect(addFind)
	for _, name in { "ErrandOffers", "ErrandTurnIn", "ErrandReady" } do
		player:GetAttributeChangedSignal(name):Connect(refreshGivers)
	end
	for _, name in { "ErrandFind", "ErrandReady" } do
		player:GetAttributeChangedSignal(name):Connect(refreshFinds)
	end
end

return Errands

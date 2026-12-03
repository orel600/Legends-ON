--!strict
-- Town errands on screen (server ErrandService, numbers ErrandConfig). Reads player attributes only:
--   Errand = "text|progress|goal", ErrandReady, ErrandTurnIn (giver Id), ErrandOffers ("Id,Id"),
--   ErrandFind (Finds key).
-- 1. A slim line at the top centre, under the hunter's bounty line when that one shows (lobby only).
-- 2. A gold "!" over givers with a new errand for you, a "?" over the one to return to (grey until
--    ready); their prompt reads "Quest" then, "Talk" otherwise (set locally, per player).
-- 3. The active find spot gets a light beam you can see from afar; other find spots' prompts are off.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ErrandConfig = require(ReplicatedStorage.Shared.Config.ErrandConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local TownMap = require(script.Parent.TownMap)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local DONE_COLOR = Color3.fromRGB(110, 220, 120)
local OFFER_COLOR = Color3.fromRGB(255, 210, 70)
local WAIT_COLOR = UiConfig.Theme.MutedText
local BEAM_COLOR = Color3.fromRGB(255, 225, 120)
local HEIGHT = 18
local TOP = 32 -- same slot as BountyLine (under the compass)
local TOP_UNDER_BOUNTY = 54 -- BountyLine is 18 tall at 32: 4 px gap

local Errands = {}

local player = Players.LocalPlayer

-- The whole open world (town, meadow and the zones), like the bounty line: an errand can send you
-- into Frostfang or the Ember Wastes, so it must not vanish there.
local function inLobby(): boolean
	return WorldZones.isOverworld(player:GetAttribute("Zone"))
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
	UiKit.topEdge(gui)
	local panel = UiKit.panel(gui, UDim2.fromOffset(0, HEIGHT), UDim2.new(0.5, 0, 0, TOP), Vector2.new(0.5, 0))
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local label = UiKit.label(panel, "", 13, Theme.BodyFont)
	label.Size = UDim2.fromScale(0, 1)
	UiKit.fitWidth(label) -- Asta 6: measured width (AutomaticSize ran words together on phones)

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
			MusicDirector.playUi("QuestDone")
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

-- The beacon lives in OUR OWN folder, never inside the find model: that model is the server's and
-- the engine streams it in and out as the player walks, so a 60-stud part of ours inside it is a
-- local instance in the middle of a subtree neither side owns.
-- It is NOT the cause of the Find prompt failure of 3.12, which was my guess and is disproven:
-- QUINN reproduced that build with the beacon still inside the model and the prompt showed fine, so
-- that failure was environmental (Studio auto-updated between her runs). This stands on practice
-- alone. The cost of owning the part is that it no longer dies with the model, so a view losing its
-- model has to take its beacon with it - see the prune in refreshFinds and the watch in addFind.
local beamFolder: Folder? = nil

local function beamParent(): Folder
	local folder = beamFolder
	if not folder or not folder:IsDescendantOf(workspace) then
		folder = Instance.new("Folder")
		folder.Name = "ErrandBeams"
		folder.Parent = workspace
		beamFolder = folder
	end
	return folder
end

local function refreshFinds()
	local active = player:GetAttribute("ErrandFind")
	local ready = player:GetAttribute("ErrandReady") == true
	local night = TownClock.isNight(Lighting.ClockTime)
	for i = #finds, 1, -1 do
		local view = finds[i]
		-- Streaming: a find model comes and goes as the player walks, and every arrival adds a view.
		-- Drop the ones whose model has left the world, or the list grows all session and we keep
		-- writing Enabled on prompts inside models that are not there any more.
		if not view.model:IsDescendantOf(workspace) then
			if view.beam then
				view.beam:Destroy() -- ours now, so it no longer goes away with the model
			end
			table.remove(finds, i)
			continue
		end
		local on = active ~= nil and view.model:GetAttribute("FindId") == active and not ready
		-- Resolve the prompt HERE rather than once on arrival: with StreamingEnabled the model and
		-- its CollectionService tag can replicate before their descendants, so the lookup at arrival
		-- can come back empty - and that find's prompt would then never be enabled again all session.
		if not view.prompt or not view.prompt:IsDescendantOf(view.model) then
			view.prompt = view.model:FindFirstChild("ErrandFindPrompt", true) :: ProximityPrompt?
		end
		local findId = view.model:GetAttribute("FindId")
		local find = if type(findId) == "string" then ErrandConfig.Finds[findId] else nil
		-- night-only finds (the moonpetal): by day the beam is faint and the prompt says so (audit #40)
		local closed = find ~= nil and find.NightOnly == true and not night
		if view.prompt then
			view.prompt.Enabled = on
			view.prompt.ActionText = if closed then "Opens at night" else "Pick up"
		end
		if view.beam then
			view.beam.Transparency = if closed then 0.85 else 0.55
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
			beam.Transparency = if closed then 0.85 else 0.55
			beam.Shape = Enum.PartType.Cylinder
			local h = ErrandConfig.BeamHeight
			beam.Size = Vector3.new(h, 1.2, 1.2)
			beam.CFrame = CFrame.new(view.model:GetPivot().Position + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			beam.Parent = beamParent()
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
	local view: FindView = {
		model = instance,
		prompt = instance:FindFirstChild("ErrandFindPrompt", true) :: ProximityPrompt?,
	}
	table.insert(finds, view)
	-- The beacon is ours now, so it no longer dies with the model: when the engine streams this find
	-- out, nothing else would notice until the model came back or an errand attribute changed, and a
	-- beam would stand over an empty spot in the meantime (QUINN found this by reading, 3.12).
	-- refreshFinds drops a view whose model has left and destroys its beacon, so one call is enough.
	instance.AncestryChanged:Connect(function()
		if not instance:IsDescendantOf(workspace) then
			refreshFinds()
		end
	end)
	refreshFinds()
	if not view.prompt then
		-- The model arrived before its descendants (streaming). Wait for the prompt itself instead of
		-- leaving this find unmanaged until the next time an errand attribute happens to change.
		local connection: RBXScriptConnection? = nil
		connection = instance.DescendantAdded:Connect(function(child: Instance)
			if child:IsA("ProximityPrompt") then
				if connection then
					connection:Disconnect()
				end
				refreshFinds()
			end
		end)
	end
end

---------------------------------------------------------------------------------------------------
-- 4. The compass GOAL (TownMap) for the active errand: the giver to return to once it's ready, the
-- find spot, the camp, the nearest camp with the creatures you need, or the grove / quarry.

local function activeErrand(): ErrandConfig.Errand?
	local raw = player:GetAttribute("Errand")
	if type(raw) ~= "string" then
		return nil
	end
	for _, errand in ErrandConfig.Errands do
		if string.find(raw, errand.Text, 1, true) then
			return errand
		end
	end
	return nil
end

local function nearest(points: { Vector3 }): Vector3?
	local character = player.Character
	local here = if character then character:GetPivot().Position else Vector3.zero
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, p in points do
		local d = (p - here).Magnitude
		if d < bestDistance then
			best, bestDistance = p, d
		end
	end
	return best
end

local function errandGoal(): Vector3?
	if type(player:GetAttribute("Errand")) ~= "string" then
		return nil
	end
	if player:GetAttribute("ErrandReady") == true then
		local turnIn = player:GetAttribute("ErrandTurnIn")
		for _, view in givers do
			if view.model:GetAttribute("GiverId") == turnIn and view.model.Parent then
				return view.model:GetPivot().Position
			end
		end
		return nil
	end
	local errand = activeErrand()
	if not errand then
		return nil
	end
	if errand.Kind == "Find" and errand.Find then
		local find = ErrandConfig.Finds[errand.Find]
		return if find then find.Position else nil
	elseif errand.Kind == "Camp" or errand.Kind == "Kill" then
		local points = {}
		for _, camp in WildConfig.Camps do
			local match = camp.Id == errand.Camp
			for _, group in camp.Groups do
				if errand.Kind == "Kill" and table.find(errand.Creatures or {}, group.Type) then
					match = true
				end
			end
			if match then
				table.insert(points, camp.Position)
			end
		end
		return nearest(points)
	elseif errand.Kind == "Gather" then
		local want = if errand.Gather == "Stone" then "Rock" else "Tree"
		local points = {}
		for _, cluster in GatherConfig.Clusters do
			if cluster.Type == want then
				table.insert(points, cluster.Center)
			end
		end
		return nearest(points)
	end
	return nil
end

local function refreshGoal()
	TownMap.setErrandTarget(errandGoal())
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
	-- day <-> night flips the night-only finds' prompt text and beam
	local wasNight = TownClock.isNight(Lighting.ClockTime)
	Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
		local night = TownClock.isNight(Lighting.ClockTime)
		if night ~= wasNight then
			wasNight = night
			refreshFinds()
		end
	end)
	for _, name in { "Errand", "ErrandReady", "ErrandTurnIn" } do
		player:GetAttributeChangedSignal(name):Connect(refreshGoal)
	end
	refreshGoal()
	-- "Nearest camp / grove" depends on where you are: re-pick it now and then.
	task.spawn(function()
		while true do
			task.wait(ErrandConfig.GoalRefreshSeconds)
			refreshGoal()
		end
	end)
end

return Errands

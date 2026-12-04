--!strict
-- Town compass + minimap (Gauche), out of runs only.
--   Compass: a strip at the top centre with N/E/S/W and every landmark's label where it lies
--            relative to where your camera looks.
--   Minimap: a round map bottom-left (not on phones), turned so "up" is where you look: landmarks,
--            other players, you in the middle. Range UiConfig.Map.MinimapRange studs.
-- Landmarks: parts/models tagged "Landmark" (attributes Label, Kind; Finral's town) plus the hub's
-- forge, trainer and portal from their configs. TownMap.setTarget marks the tutorial's goal.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local PerkConfig = require(ReplicatedStorage.Shared.Config.PerkConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

local Config = UiConfig.Map
local Theme = UiConfig.Theme

export type Landmark = { label: string, kind: string, position: Vector3 }
type Candidate = { text: string, color: Color3, x: number, distance: number }

-- Asta 3.12: the goal arrow skirts the other wild camps round the town (their whole leash box,
-- TownOutline.campCircles). The far zone camps stay out: fewer waypoints, and the story leads into them anyway.
local campCircles = TownOutline.campCircles(WildConfig.Camps, WildConfig.CampHalfSize)

local TownMap = {}

local target: Vector3? = nil
local errandTarget: Vector3? = nil

function TownMap.setTarget(position: Vector3?)
	target = position
end

-- Where your errand / bounty sends you (Errands). The tutorial's target wins while it has one.
function TownMap.setErrandTarget(position: Vector3?)
	errandTarget = position
end

-- The goal the compass points at now (tutorial first, then errand), for the world map.
function TownMap.goal(): Vector3?
	return target or errandTarget
end

-- Set by WorldMap: a tap on the compass strip opens the full map.
local openWorldMap: (() -> ())? = nil
function TownMap.onCompassTap(callback: () -> ())
	openWorldMap = callback
end

local function builtin(): { Landmark }
	return {
		{ label = "Forge", kind = "Forge", position = HubConfig.Forge.Position },
		{ label = "Trainer", kind = "Trainer", position = PerkConfig.Trainer.Position },
		{ label = "Portal", kind = "Portal", position = WaveConfig.Run.StartPadPosition },
	}
end

local function positionOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

-- Every landmark now: tagged ones, then built-ins whose Kind no tagged landmark covers.
function TownMap.landmarks(): { Landmark }
	local list: { Landmark } = {}
	local kinds: { [string]: boolean } = {}
	for _, instance in CollectionService:GetTagged(Config.Tag) do
		local position = positionOf(instance)
		local label = instance:GetAttribute("Label")
		if position and instance:IsDescendantOf(workspace) then
			local kind = instance:GetAttribute("Kind")
			local k = if type(kind) == "string" then kind else "Other"
			kinds[k] = true
			table.insert(list, {
				label = if type(label) == "string" then label else instance.Name,
				kind = k,
				position = position,
			})
		end
	end
	for _, landmark in builtin() do
		if not kinds[landmark.kind] then
			table.insert(list, landmark)
		end
	end
	return list
end

-- The first landmark of a kind (tutorial targets).
function TownMap.find(kind: string): Vector3?
	for _, landmark in TownMap.landmarks() do
		if landmark.kind == kind then
			return landmark.position
		end
	end
	return nil
end

local function inTown(): boolean
	local zone = Players.LocalPlayer:GetAttribute("Zone")
	if WorldZones.isOverworld(zone) then
		return true
	end
	local state = RunView.state()
	return state == nil or state == "Idle" or state == "Won"
end

-- Camera heading in radians (0 = looking towards -Z, "north"), and your position.
local function view(): (number, Vector3?)
	local camera = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local heading = math.atan2(look.X, -look.Z)
	return heading, if root and root:IsA("BasePart") then root.Position else nil
end

local function bearing(from: Vector3, to: Vector3): number
	local d = to - from
	return math.atan2(d.X, -d.Z)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function marker(parent: Instance, text: string, color: Color3, size: number): TextLabel
	local label = UiKit.label(parent, text, size)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(110, 20)
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	return label
end

function TownMap.start()
	local gui = UiKit.screen("TownMap")
	UiKit.topEdge(gui)
	local compact = UiKit.compact()

	-- Compass strip.
	local strip = UiKit.panel(
		gui,
		UDim2.fromOffset(Config.CompassWidth, 30),
		UDim2.new(0.5, 0, 0, Config.CompassTop),
		Vector2.new(0.5, 0)
	)
	strip.ClipsDescendants = true
	UiKit.scaler(strip)
	local notch = Instance.new("Frame")
	notch.AnchorPoint = Vector2.new(0.5, 0)
	notch.Position = UDim2.fromScale(0.5, 0)
	notch.Size = UDim2.fromOffset(2, 8)
	notch.BackgroundColor3 = Theme.Gold
	notch.BorderSizePixel = 0
	notch.Parent = strip
	local cardinals: { { label: TextLabel, angle: number } } = {}
	for index, name in { "N", "E", "S", "W" } do
		table.insert(cardinals, {
			label = marker(strip, name, if name == "N" then Theme.Red else Theme.TextColor, 18),
			angle = (index - 1) * math.pi / 2,
		})
	end
	local compassMarks: { TextLabel } = {}
	-- The whole strip is a button: tap it for the full world map.
	local tap = Instance.new("TextButton")
	tap.Name = "OpenWorldMap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 10
	tap.Parent = strip
	local function tapped()
		if openWorldMap then
			openWorldMap()
		end
	end
	tap.Activated:Connect(tapped)
	-- The strip is ~22 px high on phones: an easier hit area. The strip clips its children (compass
	-- marks slide off its ends), so the pad sits on an unclipped twin of it, sized the same way.
	local hit = Instance.new("Frame")
	hit.Name = "CompassHit"
	hit.BackgroundTransparency = 1
	hit.Size = strip.Size
	hit.Position = strip.Position
	hit.AnchorPoint = strip.AnchorPoint
	hit.Parent = gui
	UiKit.scaler(hit)
	UiKit.tapPad(hit, tapped, strip)

	-- Minimap (not on phones: the thumbstick lives bottom-left).
	local map: Frame? = nil
	local mapDots: { Frame } = {}
	if not compact then
		local m = Instance.new("Frame")
		m.AnchorPoint = Vector2.new(0, 1)
		m.Position = UDim2.new(0, 16, 1, -16)
		m.Size = UDim2.fromOffset(Config.MinimapSize, Config.MinimapSize)
		m.BackgroundColor3 = Color3.fromRGB(30, 40, 30)
		m.BackgroundTransparency = 0.25
		m.ClipsDescendants = true
		UiKit.corner(m, Config.MinimapSize // 2)
		UiKit.stroke(m, Theme.Gold, 0.4, 3)
		m.Parent = gui
		UiKit.scaler(m)
		local you = Instance.new("Frame") -- you: a small white diamond, always pointing up
		you.AnchorPoint = Vector2.new(0.5, 0.5)
		you.Position = UDim2.fromScale(0.5, 0.5)
		you.Size = UDim2.fromOffset(10, 10)
		you.Rotation = 45
		you.BackgroundColor3 = Color3.new(1, 1, 1)
		you.BorderSizePixel = 0
		you.ZIndex = 5
		you.Parent = m
		map = m
	end

	local function dot(parent: Frame, color: Color3, size: number): Frame
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Size = UDim2.fromOffset(size, size)
		d.BackgroundColor3 = color
		d.BorderSizePixel = 0
		UiKit.corner(d, size // 2)
		d.Parent = parent
		return d
	end

	local landmarks: { Landmark } = {}
	local refreshAt = 0
	local routed, routeAt, routeGoal = Vector3.zero, 0, nil :: Vector3?
	RunService.RenderStepped:Connect(function()
		local visible = inTown()
		strip.Visible = visible
		hit.Visible = visible
		if map then
			map.Visible = visible
		end
		if not visible then
			return
		end
		if os.clock() >= refreshAt then
			refreshAt = os.clock() + 2 -- landmarks rarely move
			landmarks = TownMap.landmarks()
		end
		local heading, here = view()
		local half = math.rad(Config.CompassFov) / 2

		local function place(label: TextLabel, angle: number)
			local rel = wrap(angle - heading)
			label.Visible = math.abs(rel) <= half
			label.Position = UDim2.fromScale(0.5 + 0.5 * rel / half, 0.5)
		end
		for _, c in cardinals do
			place(c.label, c.angle)
		end

		-- Compass labels: the GOAL first, then landmarks nearest first; a label that would overlap
		-- one already placed is skipped (labels are reused between frames).
		local candidates: { Candidate } = {}
		local function consider(text: string, color: Color3, position: Vector3, priority: number, pin: boolean?)
			if not here then
				return
			end
			local rel = wrap(bearing(here, position) - heading)
			if math.abs(rel) > half then
				if not pin then
					return
				end
				-- Asta 3.12: a goal behind you vanished from the compass (the tutorial's tree, 210 studs
				-- back). The GOAL stays, pinned to the edge you should turn toward.
				text = if rel < 0 then `< {text}` else `{text} >` -- plain ASCII: "♛" drew as a box on phones
				rel = math.sign(rel) * half
			end
			table.insert(candidates, {
				text = text,
				color = color,
				x = 0.5 + 0.5 * rel / half,
				distance = (position - here).Magnitude - priority,
			})
		end
		local goal = target or errandTarget
		if goal and here then
			-- Asta 3.12: the GOAL mark leads round the walls (through the gate), like the story arrow
			if os.clock() >= routeAt or routeGoal ~= goal then
				routeAt, routeGoal = os.clock() + 0.25, goal
				routed = TownOutline.route(here, goal, campCircles)
			end
			consider("GOAL", Theme.Gold, routed, math.huge, true)
		end
		-- Phones: the strip is small, so only N/E/S/W, the GOAL and an awake world boss (Kind "Boss",
		-- WildEliteService); the other landmarks are on the minimap/PC.
		for _, landmark in landmarks do
			if not compact or landmark.kind == "Boss" then
				local priority = if landmark.kind == "Boss" then 1e6 else 0
				consider(
					-- Asta 6: a long boss name ("Hoarfang, Queen of the Peaks") was cut to "Hoarfa..." on phones
					if compact and landmark.kind == "Boss" then "☠ BOSS" else landmark.label,
					Config.KindColors[landmark.kind] or Config.KindColors.Other,
					landmark.position,
					priority
				)
			end
		end
		table.sort(candidates, function(a: Candidate, b: Candidate): boolean
			return a.distance < b.distance
		end)
		local placed: { number } = {}
		local count = 0
		-- keep the whole label inside the strip at its edges (it was clipped in half); the gap check
		-- uses the clamped spot, so two edge labels can't land on each other
		local halfLabel = (Config.CompassLabelGap * 0.5) - 2 / Config.CompassWidth
		for _, candidate in candidates do
			local free = true
			candidate.x = math.clamp(candidate.x, halfLabel, 1 - halfLabel)
			for _, x in placed do
				if math.abs(x - candidate.x) < Config.CompassLabelGap then
					free = false
					break
				end
			end
			if free then
				table.insert(placed, candidate.x)
				count += 1
				local label = compassMarks[count]
				if not label then
					label = marker(strip, "", candidate.color, 13)
					table.insert(compassMarks, label)
				end
				label.Text = candidate.text
				label.TextColor3 = candidate.color
				label.TextTruncate = Enum.TextTruncate.AtEnd
				label.Size = UDim2.fromOffset(Config.CompassWidth * Config.CompassLabelGap - 4, 20)
				label.Visible = true
				label.Position = UDim2.fromScale(candidate.x, 0.5)
			end
		end
		for i = count + 1, #compassMarks do
			compassMarks[i].Visible = false
		end

		-- Minimap dots.
		local m = map
		if not m or not here then
			return
		end
		local used = 0
		local function mapDot(position: Vector3, color: Color3, size: number)
			local offset = position - here
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			local angle = wrap(math.atan2(offset.X, -offset.Z) - heading)
			local r = math.min(distance / Config.MinimapRange, 0.95) * 0.5
			used += 1
			local d = mapDots[used]
			if not d then
				d = dot(m, color, size)
				table.insert(mapDots, d)
			end
			d.Visible = true
			d.BackgroundColor3 = color
			d.Size = UDim2.fromOffset(size, size)
			d.Position = UDim2.fromScale(0.5 + r * math.sin(angle), 0.5 - r * math.cos(angle))
		end
		for _, landmark in landmarks do
			mapDot(
				landmark.position,
				Config.KindColors[landmark.kind] or Config.KindColors.Other,
				if landmark.kind == "Boss" then 16 else 10
			)
		end
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if player ~= Players.LocalPlayer and root and root:IsA("BasePart") then
				mapDot(root.Position, Color3.fromRGB(90, 170, 255), 8)
			end
		end
		local dot = target or errandTarget
		if dot then
			local pulse = 12 + 4 * math.sin(os.clock() * 6)
			mapDot(dot, Theme.Gold, pulse)
		end
		for i = used + 1, #mapDots do
			mapDots[i].Visible = false
		end
	end)
end

return TownMap

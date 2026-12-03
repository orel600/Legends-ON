--!strict
-- The main story on screen (server StoryService, all text and numbers in StoryConfig.Ui). Reads player
-- attributes StoryLine / StoryLocked / StoryTarget / StoryNpc / StoryObject and the StoryEvent remote.
-- 1. One slim line at the top centre (under the bounty and errand lines when they show): a gold
--    arrow that turns toward the goal, the step, its count and the distance. Open world only.
-- 2. A light column over the goal, seen from far away.
-- 3. A gold "!" over the story NPC when the story needs you there; its prompt reads "Story".
-- 4. Story objects (beacon, anvil, altar): their prompt only shows while it is your step.
-- 5. Cards in one queue, never blocking play: chapter title, dialogue lines (tap to skip),
--    "Chapter complete" with the rewards.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)
local TownOutline = require(ReplicatedStorage.Shared.TownOutline)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local HudVisibility = require(script.Parent.HudVisibility)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Ui = StoryConfig.Ui
local Theme = UiConfig.Theme
local GOLD = Theme.Gold
local DONE_COLOR = Color3.fromRGB(110, 220, 120)
local MUTED = UiConfig.Theme.MutedText

-- Asta 3.12: the goal arrow skirts the other wild camps round the town (their whole leash box,
-- TownOutline.campCircles). The far zone camps stay out: fewer waypoints, and the story leads into them anyway.
local campCircles = TownOutline.campCircles(WildConfig.Camps, WildConfig.CampHalfSize)

local Story = {}

local player = Players.LocalPlayer

local function inWorld(): boolean
	return WorldZones.isOverworld(player:GetAttribute("Zone"))
end

-- The first-time tutorial has the top of the screen to itself.
local function inTutorial(): boolean
	local step = player:GetAttribute("TutorialStep")
	return type(step) == "number" and step < UiConfig.Tutorial.DoneStep
end

local function target(): Vector3?
	local t = player:GetAttribute("StoryTarget")
	return if typeof(t) == "Vector3" then t else nil
end

local function here(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- Where each voiced speaker stands (story NPCs from StoryConfig, the hunter from WildConfig).
local speakerAt: { [string]: Vector3 } = {}
for _, npc in StoryConfig.Npcs do
	speakerAt[npc.Name] = npc.Position
end
speakerAt[StoryConfig.HunterSpeaker] = WildConfig.Hunter.Position

-- Another top line showing? (BountyLine / Errands: their panel is the ScreenGui's first Frame)
local function lineShown(gui: Instance, name: string): boolean
	local screen = gui:FindFirstChild(name)
	local frame = screen and screen:FindFirstChildWhichIsA("Frame")
	return frame ~= nil and frame.Visible and (screen :: ScreenGui).Enabled
end

---------------------------------------------------------------------------------------------------
-- 1. The line + arrow

local function startLine()
	local gui = UiKit.screen("StoryLine")
	UiKit.topEdge(gui)
	local playerGui = gui.Parent :: Instance
	local panel =
		UiKit.panel(gui, UDim2.fromOffset(0, Ui.LineHeight), UDim2.new(0.5, 0, 0, Ui.LineTop), Vector2.new(0.5, 0))
	panel.AutomaticSize = Enum.AutomaticSize.X
	panel.Visible = false
	local stroke = panel:FindFirstChildWhichIsA("UIStroke")
	if stroke then
		stroke.Color = GOLD
		stroke.Transparency = 0.1
	end
	local pop = UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local arrow = UiKit.label(panel, "▲", 14, Theme.Font)
	arrow.Size = UDim2.fromOffset(16, 16)
	arrow.TextColor3 = GOLD
	arrow.LayoutOrder = 1
	local label = UiKit.label(panel, "", 13, Theme.BodyFont)
	label.Size = UDim2.fromScale(0, 1)
	label.LayoutOrder = 2
	UiKit.fitWidth(label) -- Asta 6: measured width (AutomaticSize ran words together: "Bramoutside")
	local distance = UiKit.label(panel, "", 12, Theme.BodyFont)
	distance.AutomaticSize = Enum.AutomaticSize.X
	distance.Size = UDim2.fromScale(0, 1)
	distance.TextColor3 = GOLD
	distance.LayoutOrder = 3

	local lastStep = ""
	local function refresh()
		local raw = player:GetAttribute("StoryLine")
		local n, step, progress, goal
		if type(raw) == "string" then
			-- "chapter n|chapter title|step text|progress|goal" (the title is for the banner only)
			n, step, progress, goal = string.match(raw, "^(%d+)|[^|]*|(.*)|(%d+)|(%d+)$")
		end
		if not step or not inWorld() or inTutorial() or UiKit.guiShown("BossBar") then
			panel.Visible = false
			return
		end
		panel.Visible = true
		local locked = player:GetAttribute("StoryLocked") ~= nil
		local p, g = tonumber(progress) or 0, math.max(1, tonumber(goal) or 1)
		local text = `Ch {n} · {step}`
		if g > 1 then
			text ..= `  {p}/{g}`
		end
		label.Text = text
		-- Zora 2: a level gate with a camp to clear is a real goal (arrow + white); muted only with none
		local waiting = locked and player:GetAttribute("StoryTarget") == nil
		label.TextColor3 = if waiting then MUTED else Theme.TextColor
		-- a level-gate line changes with every XP gain / nearest camp: pop only when the gate starts
		local key = if locked then `locked{n}` else step
		if key ~= lastStep then
			if lastStep ~= "" then
				pop:pop(1.25, 0.3)
			end
			lastStep = key
		end
	end
	for _, name in { "StoryLine", "StoryLocked", "StoryTarget", "Zone", "TutorialStep" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
	-- Asta 6 (2.12): at a boss, the boss bar alone sits under the compass (the story waits)
	task.spawn(function()
		local bossUp = false
		while gui.Parent do
			local now = UiKit.guiShown("BossBar")
			if now ~= bossUp then
				bossUp = now
				refresh()
			end
			task.wait(0.5)
		end
	end)

	-- every frame: the slot under the other lines, the arrow's turn, the distance
	local routed, routeAt, routeGoal = Vector3.zero, 0, nil :: Vector3?
	RunService.RenderStepped:Connect(function()
		if not panel.Visible then
			return
		end
		local slot = 0
		for _, name in { "BountyLine", "ErrandLine" } do
			if lineShown(playerGui, name) then
				slot += 1
			end
		end
		panel.Position = UDim2.new(0.5, 0, 0, Ui.LineTop + slot * (Ui.LineHeight + Ui.LineGap))
		local goal = target()
		local at = here()
		local camera = workspace.CurrentCamera
		if not goal or not at or not camera then
			arrow.Visible = false
			distance.Visible = false
			return
		end
		local flat = Vector3.new(goal.X - at.X, 0, goal.Z - at.Z)
		local studs = flat.Magnitude
		if studs < Ui.ArrowNear then
			arrow.Visible = false
			distance.Visible = false
			return
		end
		local look = camera.CFrame.LookVector
		local right = camera.CFrame.RightVector
		local fwd = Vector3.new(look.X, 0, look.Z)
		local side = Vector3.new(right.X, 0, right.Z)
		if fwd.Magnitude < 1e-3 or side.Magnitude < 1e-3 then
			return
		end
		-- Asta 3.12: point round the walls (through the gate), not straight through them
		if os.clock() >= routeAt or routeGoal ~= goal then
			routeAt, routeGoal = os.clock() + 0.25, goal
			routed = TownOutline.route(at, goal, campCircles)
		end
		local way = Vector3.new(routed.X - at.X, 0, routed.Z - at.Z)
		local dir = if way.Magnitude > 1e-3 then way.Unit else flat.Unit
		arrow.Rotation = math.deg(math.atan2(dir:Dot(side.Unit), dir:Dot(fwd.Unit)))
		arrow.Visible = true
		distance.Text = `{math.floor(studs)}m`
		distance.Visible = true
	end)
end

---------------------------------------------------------------------------------------------------
-- 2. The light column over the goal

local function startBeam()
	local beam = Instance.new("Part")
	beam.Name = "StoryBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = GOLD
	beam.Transparency = 0.6
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(Ui.BeamHeight, 1.4, 1.4)
	local shown = false
	RunService.Heartbeat:Connect(function()
		local goal = target()
		local at = here()
		local want = goal ~= nil and at ~= nil and inWorld() and not inTutorial()
		if want and goal and at then
			local d = Vector3.new(goal.X - at.X, 0, goal.Z - at.Z).Magnitude
			want = d > Ui.BeamHideNear and d < Ui.BeamHideFar
		end
		if want and goal then
			beam.CFrame = CFrame.new(Vector3.new(goal.X, Ui.BeamHeight / 2, goal.Z)) * CFrame.Angles(0, 0, math.rad(90))
			if not shown then
				beam.Parent = workspace
				shown = true
			end
		elseif shown then
			beam.Parent = nil
			shown = false
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- 3. "!" over the story NPC + 4. story object prompts

type NpcView = { model: Model, board: BillboardGui, prompt: ProximityPrompt? }
local npcs: { NpcView } = {}

local function refreshNpcs()
	local wanted = player:GetAttribute("StoryNpc")
	for _, view in npcs do
		local on = wanted ~= nil and view.model:GetAttribute("StoryNpc") == wanted
		view.board.Enabled = on
		if view.prompt then
			view.prompt.ActionText = if on then "Story" else "Talk"
		end
	end
end

local function addNpc(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	-- streaming: the body can arrive after the model (Studio 30.11: no "!" and a plain "Talk")
	local root = instance.PrimaryPart or instance:WaitForChild("Body", 30)
	if not root or not root:IsA("BasePart") or root:FindFirstChild("StoryMark") then
		return
	end
	local board = Instance.new("BillboardGui")
	board.Name = "StoryMark"
	board.Size = UDim2.fromScale(2.6, 2.6)
	board.StudsOffsetWorldSpace = Vector3.new(0, Ui.MarkerOffset, 0)
	board.MaxDistance = 160
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.Enabled = false
	board.Adornee = root
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromScale(1, 1)
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.TextStrokeTransparency = 0.2
	mark.Text = "!"
	mark.TextColor3 = GOLD
	mark.Parent = board
	board.Parent = root
	table.insert(npcs, {
		model = instance,
		board = board,
		prompt = root:WaitForChild("StoryNpcPrompt", 10) :: ProximityPrompt?,
	})
	refreshNpcs()
end

type ObjectView = { model: Model, prompt: ProximityPrompt?, lit: boolean? }
local objects: { ObjectView } = {}

-- Asta's #160 run: the Beacon burned before the wood came. Its fire shows (for you) only once YOUR
-- Bring step is done (StoryService's StoryLit); lighting it is a moment: a tall flare that settles.
local Lit = Ui.BeaconLit
-- Asta's #165 run: on a phone the Beacon's own story card covered the flare. Cards wait for it.
local holdCardsUntil = 0
local function isLit(id: any): boolean
	local raw = player:GetAttribute("StoryLit")
	return type(raw) == "string" and type(id) == "string" and table.find(string.split(raw, ","), id) ~= nil
end

local function setFire(view: ObjectView, on: boolean, flare: boolean)
	local ember = view.model:FindFirstChild("Ember", true)
	if not ember or not ember:IsA("BasePart") then
		return -- not a beacon (or streamed out: set again when it streams in)
	end
	local fire = ember:FindFirstChildOfClass("Fire")
	local light = ember:FindFirstChildOfClass("PointLight")
	ember.LocalTransparencyModifier = if on then 0 else 1
	if fire then
		fire.Enabled = on
	end
	if light then
		light.Enabled = on
	end
	if not (on and flare and fire and light) then
		return
	end
	local size, range, brightness = fire.Size, light.Range, light.Brightness
	fire.Size, fire.Heat = Lit.FlareSize, Lit.FlareHeat
	light.Range, light.Brightness = Lit.FlareRange, Lit.FlareBrightness
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 110, 40))
	sparks.LightEmission = 1
	sparks.Speed = NumberRange.new(10, 22)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.Lifetime = NumberRange.new(0.8, 1.4)
	sparks.Size = NumberSequence.new(0.6, 0)
	sparks.Rate = 0
	sparks.Parent = ember
	sparks:Emit(Lit.Sparks)
	holdCardsUntil = os.clock() + Lit.HoldCardsSeconds
	MusicDirector.playUi("Unlock")
	local info = TweenInfo.new(Lit.SettleSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(fire, info, { Size = size, Heat = 6 }):Play()
	TweenService:Create(light, info, { Range = range, Brightness = brightness }):Play()
	task.delay(Lit.SettleSeconds + 1.5, sparks.Destroy, sparks)
end

local function refreshObjects()
	local wanted = player:GetAttribute("StoryObject")
	for _, view in objects do
		if view.prompt then
			view.prompt.Enabled = wanted ~= nil and view.model:GetAttribute("StoryObject") == wanted
		end
		local lit = isLit(view.model:GetAttribute("StoryObject"))
		if lit ~= view.lit then
			-- a flare only when it lights while you're here, not when you join with it already lit
			setFire(view, lit, view.lit == false and lit)
			view.lit = lit
		end
	end
end

local function addObject(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local prompt = instance:FindFirstChild("StoryObjectPrompt", true)
	if not prompt then
		-- streaming: wait for the part that carries it
		local deadline = os.clock() + 30
		repeat
			task.wait(0.5)
			prompt = instance:FindFirstChild("StoryObjectPrompt", true)
		until prompt or os.clock() > deadline or not instance.Parent
	end
	table.insert(objects, {
		model = instance,
		prompt = prompt :: ProximityPrompt?,
	})
	refreshObjects()
end

---------------------------------------------------------------------------------------------------
-- 5. Cards (one at a time, in the order the server sent them)

type Card = { kind: string, a: string, b: string, c: string?, anywhere: boolean? }

-- set once the cards run: Story.say() puts a townsfolk line on the same dialogue card
local pushCard: ((Card) -> ())? = nil

local function startCards()
	local gui = UiKit.screen("StoryCard") -- under the touch buttons: never eats a thumb's tap

	-- dialogue: speaker + line, tap to skip
	local card = Instance.new("TextButton")
	card.Name = "Line"
	card.AutoButtonColor = false
	card.Text = ""
	card.Size = UDim2.fromScale(0.9, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Position = UDim2.fromScale(0.5, Ui.CardY)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Theme.PanelColor
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Visible = false
	local cap = Instance.new("UISizeConstraint") -- narrow (portrait) screens: never wider than the screen
	cap.MaxSize = Vector2.new(Ui.CardWidth, math.huge)
	cap.Parent = card
	UiKit.corner(card)
	UiKit.shade(card)
	UiKit.sheen(UiKit.stroke(card, GOLD, 0.05, 2))
	card.Parent = gui
	local cardPop = UiKit.scaler(card)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Padding = UDim.new(0, 3)
	stack.Parent = card
	local who = UiKit.label(card, "", 13, Theme.Font)
	who.Size = UDim2.new(1, 0, 0, 16)
	who.TextXAlignment = Enum.TextXAlignment.Left
	who.TextColor3 = GOLD
	who.LayoutOrder = 1
	local line = UiKit.label(card, "", 15, Theme.BodyFont)
	line.Size = UDim2.fromScale(1, 0)
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.LayoutOrder = 2

	-- banners: chapter title / chapter complete
	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.BackgroundTransparency = 1
	banner.Size = UDim2.new(0.95, 0, 0, 120)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Visible = false
	banner.Parent = gui
	local bannerCap = Instance.new("UISizeConstraint")
	bannerCap.MaxSize = Vector2.new(560, 120)
	bannerCap.Parent = banner
	local bannerPop = UiKit.scaler(banner)
	local small = UiKit.label(banner, "", 18, Theme.Font)
	small.Size = UDim2.new(1, 0, 0, 24)
	small.TextColor3 = GOLD
	small.TextStrokeTransparency = 0.2
	local big = UiKit.label(banner, "", 34, Theme.Font)
	big.Size = UDim2.new(1, 0, 0, 42)
	big.Position = UDim2.fromOffset(0, 24)
	big.TextStrokeTransparency = 0.2
	local extra = UiKit.label(banner, "", 15, Theme.BodyFont)
	extra.Size = UDim2.new(1, 0, 0, 46)
	extra.Position = UDim2.fromOffset(0, 70)
	extra.TextColor3 = DONE_COLOR
	extra.TextWrapped = true
	extra.TextStrokeTransparency = 0.3

	local function fade(on: boolean)
		local t = if on then 0 else 1
		local info = TweenInfo.new(0.25)
		for _, l in { small, big, extra } do
			TweenService:Create(l, info, { TextTransparency = t, TextStrokeTransparency = if on then 0.2 else 1 })
				:Play()
		end
	end

	local queue: { Card } = {}
	local running = false
	local skip = false
	card.Activated:Connect(function()
		skip = true
	end)

	local function wait(seconds: number)
		local untilAt = os.clock() + seconds
		while os.clock() < untilAt and not skip do
			task.wait(0.05)
		end
		skip = false
	end

	local function show(item: Card)
		-- never under the title screen or a menu. Asta 6 (2.12): the story no longer waits for the daily
		-- card; the card waits for the story instead (StoryCard's Busy attribute, see DailyCard.busy)
		while HudVisibility.modalOpen() do
			task.wait(0.25)
		end
		-- the tutorial owns the top of the screen: a chapter banner then is dropped, never waited for
		-- (waiting held back the lines behind it: Studio 30.11), the story line still says the chapter
		if item.kind == "Chapter" and inTutorial() then
			return
		end
		if item.kind == "Say" then
			task.wait(0.1) -- the lit Beacon's attribute lands with its lines: let the flare start first
			while os.clock() < holdCardsUntil do
				task.wait(0.1)
			end
			who.Text = item.a
			line.Text = item.b
			local seconds = math.clamp(#item.b * Ui.CardSecondsPerChar, Ui.CardMinSeconds, Ui.CardMaxSeconds)
			card.Visible = true
			cardPop:pop(0.9, 0.2)
			-- a recorded line (Config.CustomAudioIds, 0 = none yet): the card waits for the voice; a tap stops both.
			-- The card shows first, so a slow download never holds it back.
			local shownAt = os.clock()
			-- spoken only when you stand near the speaker; a line that reaches you from afar stays a silent card
			local from = speakerAt[item.a]
			local me = here()
			local near = item.anywhere or not from or (me ~= nil and (me - from).Magnitude <= Ui.VoiceRange)
			local voiceId = if item.c and near then CustomAudioIds.get(item.c) else nil
			local voice = if voiceId then MusicDirector.playVoice(voiceId, Ui.VoiceVolume[item.a] or 1) else nil
			if voice and voice.TimeLength > 0 then
				seconds = math.max(seconds, os.clock() - shownAt + voice.TimeLength + Ui.VoiceTail)
			elseif voice then
				seconds = Ui.CardMaxSeconds
			end
			wait(math.max(seconds - (os.clock() - shownAt), 0))
			if voice and voice.Parent then
				voice:Stop()
				voice:Destroy()
			end
			card.Visible = false
			task.wait(0.12)
		else
			small.Text = item.a
			big.Text = item.b
			extra.Text = item.c or ""
			big.TextColor3 = if item.kind == "Chapter" then Theme.TextColor else GOLD
			banner.Visible = true
			fade(true)
			bannerPop:pop(1.3, 0.35)
			MusicDirector.playUi(if item.kind == "Chapter" then "Whoosh" else "LevelUp")
			task.wait(if item.kind == "Chapter" then Ui.BannerSeconds else Ui.DoneSeconds)
			fade(false)
			task.wait(0.3)
			banner.Visible = false
		end
	end

	local function push(item: Card)
		table.insert(queue, item)
		if running then
			return
		end
		running = true
		gui:SetAttribute("Busy", true)
		task.spawn(function()
			while #queue > 0 do
				show(table.remove(queue, 1) :: Card)
			end
			running = false
			gui:SetAttribute("Busy", false)
		end)
	end
	pushCard = push

	Net.getEvent("StoryEvent").OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
		if kind == "Say" then
			push({
				kind = "Say",
				a = tostring(a),
				b = tostring(b),
				c = if type(c) == "string" then c else nil,
				anywhere = d == true,
			})
		elseif kind == "Chapter" then
			push({ kind = "Chapter", a = `CHAPTER {a}`, b = tostring(b) })
		elseif kind == "Done" then
			push({ kind = "Done", a = `CHAPTER {a} COMPLETE`, b = tostring(b), c = tostring(c) })
		elseif kind == "End" then
			push({ kind = "Done", a = "THE LAST WARDEN", b = "The End", c = tostring(a) })
		end
	end)
end

---------------------------------------------------------------------------------------------------

-- Fetch the recorded story lines early, so a voiced card never waits for its download.
local function preloadVoices()
	local content: { Sound } = {}
	for _, chapter in StoryConfig.Chapters do
		local lines = table.clone(chapter.Intro or {})
		for _, step in chapter.Steps do
			for _, l in step.Say or {} do
				table.insert(lines, l)
			end
		end
		for _, l in lines do
			local id = if l.Voice then CustomAudioIds.get(l.Voice) else nil
			if id then
				-- a Sound, not a bare "rbxassetid://" string: a string is fetched as an image and fails
				-- with "Asset type does not match requested type" (playtest 2.12)
				local sound = Instance.new("Sound")
				sound.SoundId = `rbxassetid://{id}`
				table.insert(content, sound)
			end
		end
	end
	if #content > 0 then
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(content)
		end)
	end
	for _, sound in content do
		sound:Destroy()
	end
end

-- Zora 2 (Asta Part B 2.12): stall keepers' small talk was a bubble over their head, hidden by the
-- awning and the quest lines at the top of a phone screen. It now uses the dialogue card.
function Story.say(who: string, text: string): boolean
	local push = pushCard
	if not push then
		return false
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local cards = playerGui and playerGui:FindFirstChild("StoryCard")
	if cards and cards:GetAttribute("Busy") == true then
		return true -- a card is up: a tap doesn't queue small talk behind it
	end
	push({ kind = "Say", a = who, b = text, anywhere = true })
	return true
end

function Story.start()
	task.spawn(preloadVoices)
	startLine()
	startBeam()
	startCards()
	for _, m in CollectionService:GetTagged("StoryNpc") do
		task.spawn(addNpc, m)
	end
	CollectionService:GetInstanceAddedSignal("StoryNpc"):Connect(function(m: Instance)
		task.spawn(addNpc, m)
	end)
	for _, m in CollectionService:GetTagged("StoryObject") do
		task.spawn(addObject, m)
	end
	CollectionService:GetInstanceAddedSignal("StoryObject"):Connect(function(m: Instance)
		task.spawn(addObject, m)
	end)
	player:GetAttributeChangedSignal("StoryNpc"):Connect(refreshNpcs)
	player:GetAttributeChangedSignal("StoryObject"):Connect(refreshObjects)
	player:GetAttributeChangedSignal("StoryLit"):Connect(refreshObjects)

	-- Nir 3.12: "how do you chop trees?" Gathering is automatic (stand close, the hero swings by himself),
	-- but nothing said so on the Beacon step. While a Bring-wood step wants more wood, the nearest tree
	-- in range carries a hint.
	local Hint = Ui.GatherHint
	local woodGoal: { [string]: number } = {} -- story object id -> wood it wants
	for _, chapter in StoryConfig.Chapters do
		for _, step in chapter.Steps do
			if step.Kind == "Bring" and step.Item == "Wood" and step.Object then
				woodGoal[step.Object] = step.Goal or 1
			end
		end
	end
	local hint = Instance.new("BillboardGui")
	hint.Name = "GatherHint"
	hint.Size = UDim2.fromOffset(230, 44)
	hint.StudsOffsetWorldSpace = Vector3.new(0, Hint.Height, 0)
	hint.AlwaysOnTop = true
	hint.LightInfluence = 0
	hint.Enabled = false
	local hintText = Instance.new("TextLabel")
	hintText.BackgroundColor3 = Theme.PanelColor
	hintText.BackgroundTransparency = 0.2
	hintText.Size = UDim2.fromScale(1, 1)
	hintText.Font = Theme.Font
	hintText.TextScaled = true
	hintText.TextColor3 = GOLD
	hintText.Text = Hint.Text
	hintText.Parent = hint
	UiKit.corner(hintText, 8)
	hint.Parent = player:WaitForChild("PlayerGui")
	task.spawn(function()
		while true do
			task.wait(Hint.CheckSeconds)
			local object = player:GetAttribute("StoryObject")
			local goal = if type(object) == "string" then woodGoal[object] else nil
			local wood = player:GetAttribute("Wood")
			local at = here()
			local best: Model? = nil
			if goal and at and (type(wood) ~= "number" or wood < goal) then
				local folder = workspace:FindFirstChild(GatherConfig.FolderName)
				local bestDistance = Hint.Range
				for _, node in if folder then folder:GetDescendants() else {} do
					if node:IsA("Model") and string.match(node.Name, "^Tree%d+$") then
						local distance = (node:GetPivot().Position - at).Magnitude
						if distance < bestDistance then
							best, bestDistance = node, distance
						end
					end
				end
				-- close enough to be chopping already: the swing says it all
				if best and bestDistance < Hint.HideWithin then
					best = nil
				end
			end
			hint.Adornee = best
			hint.Enabled = best ~= nil
		end
	end)
end

return Story

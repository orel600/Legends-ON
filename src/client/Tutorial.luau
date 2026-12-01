--!strict
-- First-time tutorial (Gauche; Asta 4 30.11: now leads into the open world): gate -> first wild
-- kill -> first gather. Starts once the title screen
-- and the class select are closed, for a player whose saved TutorialStep (PrefsService) is below
-- Tutorial.DoneStep. Each step: an objective card at the top, a floating marker over the goal, and
-- the goal on the compass/minimap (TownMap.setTarget). Progress is sent to the server, so a player
-- who leaves halfway resumes there. "Skip" ends it for good.
--   0 welcome card  ->  1 walk out of the gate  ->  2 defeat a creature outside (server attribute
--   WildKills, GameAnalytics)  ->  3 gather wood / stone (Wood / Stone attributes)  ->  4 done.
-- The done card points at the Forge and the arena Portal, so the arena path stays one tap away.
-- "Skip" saves UiConfig.Tutorial.SkipStep (counts as done) so analytics can tell skips apart.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local TownMap = require(script.Parent.TownMap)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Tutorial
local Theme = UiConfig.Theme

-- done: "reach" (walk within ReachStuds of the goal) | "kill" (a wild kill) | "gather" (any item).
-- nightText: shown instead of text while the drawbridge is up (TownClock night).
type Step = { title: string, text: string, nightText: string?, kind: string, done: string }

-- Index = the step number being worked on (1..3). Player-facing English.
-- Goals are the nearest landmark of that Kind (Camp / Gather are many; nearest to you wins).
local STEPS: { Step } = {
	{
		title = "Head Outside",
		text = "Monsters roam beyond the walls. Follow the GOAL to the gate.",
		nightText = "It's night: the bridge is up. At the gate, pull the lever to lower it.",
		kind = "Gate",
		done = "reach",
	},
	{
		title = "Defeat a Creature",
		text = "Find the beast camp and defeat one creature for coins!",
		kind = "Camp",
		done = "kill",
	},
	{
		title = "Gather Loot",
		text = "Walk up to a tree or rock. You chop and mine by yourself.",
		kind = "Gather",
		done = "gather",
	},
}

local Tutorial = {}

local function blocked(): boolean
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return true
	end
	if gui:FindFirstChild("TitleScreen") then
		return true
	end
	local selectGui = gui:FindFirstChild("CharacterSelect")
	local panel = if selectGui then selectGui:FindFirstChild("Panel") else nil
	return panel ~= nil and panel:IsA("GuiObject") and panel.Visible
end

local function rootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- The nearest landmark of a kind (TownMap.find returns the first one).
local function nearest(kind: string, from: Vector3?): Vector3?
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, landmark in TownMap.landmarks() do
		if landmark.kind == kind then
			local d = if from then (landmark.position - from).Magnitude else 0
			if d < bestDistance then
				best, bestDistance = landmark.position, d
			end
		end
	end
	return best
end

local started = false

function Tutorial.start()
	-- Once per session: a second start (e.g. a doubled line after a merge) would stack two welcome
	-- cards, so one Skip tap would only close the top one.
	local player = Players.LocalPlayer
	local existing = player:FindFirstChildOfClass("PlayerGui")
	if started or (existing and existing:FindFirstChild("Tutorial")) then
		return
	end
	started = true
	local stepRemote = Net.getEvent("TutorialStep")
	local gui = UiKit.screen("Tutorial", 8)

	-- Objective card, top centre below the stage status / banner / hint lines (y 50-214).
	-- Phones: higher up, so it never covers the HP bar at the bottom (Asta 4 phone test 30.11).
	local top = if UiKit.compact() then Config.CompactTop else Config.Top
	local card = UiKit.panel(gui, UDim2.fromOffset(420, 78), UDim2.new(0.5, 0, 0, top), Vector2.new(0.5, 0))
	card.Visible = false
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = Theme.Gold
		stroke.Transparency = 0.2
	end
	local pop = UiKit.scaler(card)
	local title = UiKit.label(card, "", 20)
	title.Size = UDim2.new(1, -90, 0, 26)
	title.Position = UDim2.fromOffset(14, 8)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Theme.Gold
	local body = UiKit.label(card, "", 15, Theme.BodyFont)
	body.Size = UDim2.new(1, -28, 0, 38)
	body.Position = UDim2.fromOffset(14, 34)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -8, 0, 8)
	skip.Size = UDim2.fromOffset(70, 26)
	skip.BackgroundColor3 = Color3.fromRGB(60, 60, 72)
	skip.Font = Theme.BodyFont
	skip.TextSize = 14
	skip.TextColor3 = Theme.TextColor
	skip.Text = "Skip"
	UiKit.corner(skip, 6)
	skip.Parent = card

	-- Welcome card, centre.
	local welcome = UiKit.panel(gui, UDim2.fromOffset(440, 220), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))
	welcome.Visible = false
	welcome.BackgroundTransparency = 0.05
	local welcomePop = UiKit.scaler(welcome)
	local wTitle = UiKit.label(welcome, "Welcome, hero!", 30)
	wTitle.Size = UDim2.new(1, 0, 0, 44)
	wTitle.Position = UDim2.fromOffset(0, 16)
	wTitle.TextColor3 = Theme.Gold
	local wBody = UiKit.label(
		welcome,
		"Beasts roam outside the town walls. Head out, defeat one and grab some loot!",
		17,
		Theme.BodyFont
	)
	wBody.Size = UDim2.new(1, -40, 0, 70)
	wBody.Position = UDim2.fromOffset(20, 66)
	wBody.TextWrapped = true
	local go = Instance.new("TextButton")
	go.AnchorPoint = Vector2.new(0.5, 1)
	go.Position = UDim2.new(0.5, -70, 1, -18)
	go.Size = UDim2.fromOffset(150, 46)
	go.BackgroundColor3 = Color3.fromRGB(200, 140, 30)
	go.Font = Theme.Font
	go.TextSize = 20
	go.TextColor3 = Theme.TextColor
	go.Text = "Let's go!"
	UiKit.corner(go, 10)
	go.Parent = welcome
	local later = go:Clone()
	later.Position = UDim2.new(0.5, 90, 1, -18)
	later.Size = UDim2.fromOffset(110, 46)
	later.BackgroundColor3 = Color3.fromRGB(60, 60, 72)
	later.Text = "Skip"
	later.Parent = welcome

	-- A floating marker over the current goal (a local, invisible anchor part).
	local anchor = Instance.new("Part")
	anchor.Name = "TutorialMarker"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(120, 60)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = anchor
	local arrow = UiKit.label(billboard, "GOAL\nv", 22)
	arrow.TextColor3 = Theme.Gold
	arrow.TextStrokeTransparency = 0

	local step = -1 -- not known yet

	-- Kill / gather counters (only real increases count, not the first value arriving on load).
	local kills, gathered = 0, 0
	local stepKills, stepGathered = 0, 0
	local function counter(attribute: string, bump: () -> ())
		local last = player:GetAttribute(attribute)
		player:GetAttributeChangedSignal(attribute):Connect(function()
			local now = player:GetAttribute(attribute)
			if type(now) == "number" and type(last) == "number" and now > last then
				bump()
			end
			last = now
		end)
	end
	counter("WildKills", function()
		kills += 1
	end)
	for _, item in GatherConfig.ItemOrder do
		counter(item, function()
			gathered += 1
		end)
	end
	local function send(value: number)
		pcall(function()
			stepRemote:FireServer(value)
		end)
		-- If the save did not land (rate limit, a dropped request), try once more.
		task.delay(3, function()
			local saved = player:GetAttribute("TutorialStep")
			if step == value and (type(saved) ~= "number" or saved < value) then
				pcall(function()
					stepRemote:FireServer(value)
				end)
			end
		end)
	end

	local function show(value: number)
		step = value
		welcome.Visible = false
		card.Visible = false
		anchor.Parent = nil
		TownMap.setTarget(nil)
		if value >= Config.DoneStep then
			return
		end
		if value == 0 then
			return -- the welcome card waits for blocked() to clear (see Heartbeat)
		end
		local def = STEPS[value]
		stepKills, stepGathered = kills, gathered
		title.Text = `{value}/{#STEPS}  {def.title}`
		body.Text = def.text
		card.Visible = true
		pop:pop(1.15, 0.3)
		MusicDirector.playUi("Whoosh")
	end

	local function advance(value: number)
		if value <= step then
			return
		end
		send(value)
		if value >= Config.DoneStep then
			show(value)
			MusicDirector.playUi("LevelUp")
			-- A short "ready" note in the card's place.
			card.Visible = true
			title.Text = "You're ready, hero!"
			body.Text = "Coins, wood and stone upgrade your gear at the Forge. Team battles: the Portal."
			skip.Visible = false
			task.delay(7, function()
				if step >= Config.DoneStep then
					card.Visible = false
				end
			end)
			return
		end
		MusicDirector.playUi("Coins")
		show(value)
	end

	go.Activated:Connect(function()
		advance(1)
	end)
	later.Activated:Connect(function()
		send(Config.SkipStep)
		show(Config.SkipStep)
	end)
	skip.Activated:Connect(function()
		send(Config.SkipStep)
		show(Config.SkipStep)
	end)

	-- The saved step arrives with the player's data.
	local function fromServer()
		local saved = player:GetAttribute("TutorialStep")
		-- First value, or the server moved it ahead (a finished / skipped tutorial on another device,
		-- a Studio test hook): never leave an old card up.
		if type(saved) == "number" and (step < 0 or saved > step) then
			show(saved)
		end
	end
	player:GetAttributeChangedSignal("TutorialStep"):Connect(fromServer)
	fromServer()

	RunService.Heartbeat:Connect(function()
		if step < 0 or step >= Config.DoneStep then
			return
		end
		local stageState = ReplicatedStorage:GetAttribute("Stage_State")
		local inRun = stageState ~= nil and stageState ~= "Idle"
		-- Only in the lobby / open world: nothing shows or advances during a run (it waits for the next Idle).
		if inRun or blocked() then
			welcome.Visible = false
			card.Visible = false
			anchor.Parent = nil
			TownMap.setTarget(nil)
			return
		end
		if step == 0 then
			if not welcome.Visible then
				welcome.Visible = true
				welcomePop:pop(0.7, 0.35)
			end
			return
		end
		card.Visible = true
		local def = STEPS[step]
		local night = TownClock.isNight(TownClock.clockTime(workspace:GetServerTimeNow()))
		local text = if night and def.nightText then def.nightText else def.text
		if body.Text ~= text then
			body.Text = text
		end
		local here = rootPosition()
		local goal = nearest(def.kind, here)
		TownMap.setTarget(goal)
		if goal then
			anchor.Position = goal
			anchor.Parent = workspace
		end
		local reached = false
		if def.done == "reach" and goal and here then
			reached = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z).Magnitude <= Config.ReachStuds
		end
		if
			reached
			or (def.done == "kill" and kills > stepKills)
			or (def.done == "gather" and gathered > stepGathered)
		then
			advance(step + 1)
		end
	end)

	-- The marker bobs a little.
	RunService.RenderStepped:Connect(function()
		if anchor.Parent then
			billboard.StudsOffsetWorldSpace = Vector3.new(0, 9 + math.sin(os.clock() * 3) * 0.6, 0)
		end
	end)
end

return Tutorial

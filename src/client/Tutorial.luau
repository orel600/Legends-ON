--!strict
-- First-time tutorial (Gauche): town -> trainer -> forge -> portal. Starts once the title screen
-- and the class select are closed, for a player whose saved TutorialStep (PrefsService) is below
-- Tutorial.DoneStep. Each step: an objective card at the top, a floating marker over the goal, and
-- the goal on the compass/minimap (TownMap.setTarget). Progress is sent to the server, so a player
-- who leaves halfway resumes there. "Skip" ends it for good.
--   0 welcome card  ->  1 visit the trainer  ->  2 visit the forge  ->  3 step on the portal  ->  4 done

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local TownMap = require(script.Parent.TownMap)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Tutorial
local Theme = UiConfig.Theme

type Step = { title: string, text: string, kind: string? }

-- Index = the step number being worked on (1..3). Player-facing English.
local STEPS: { Step } = {
	{
		title = "Meet the Trainer",
		text = "Each class can learn perks. Follow the GOAL marker to the Trainer.",
		kind = "Trainer",
	},
	{
		title = "Visit the Forge",
		text = "Coins from fights buy weapon and armor levels here.",
		kind = "Forge",
	},
	{
		title = "Enter the Portal",
		text = "Stand on the portal pad with your friends to start Stage 1!",
		kind = "Portal",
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
	local card = UiKit.panel(gui, UDim2.fromOffset(420, 78), UDim2.new(0.5, 0, 0, 220), Vector2.new(0.5, 0))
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
		"Monsters are coming. Let's get you ready: a quick walk to the Trainer, the Forge and the Portal.",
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
			title.Text = "You're ready!"
			body.Text = "Good luck, hero. Press Menu (top-left) for settings any time."
			skip.Visible = false
			task.delay(5, function()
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
		send(Config.DoneStep)
		show(Config.DoneStep)
	end)
	skip.Activated:Connect(function()
		send(Config.DoneStep)
		show(Config.DoneStep)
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
		-- Portal step: done once a run starts (you stood on the pad with the others).
		local stageState = ReplicatedStorage:GetAttribute("Stage_State")
		local inRun = stageState ~= nil and stageState ~= "Idle"
		if step == #STEPS and inRun then
			advance(Config.DoneStep)
			return
		end
		-- Only in the lobby: nothing shows or advances during a run (it waits for the next Idle).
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
		local goal = if def.kind then TownMap.find(def.kind) else nil
		TownMap.setTarget(goal)
		if goal then
			anchor.Position = goal
			anchor.Parent = workspace
		end
		local here = rootPosition()
		if goal and here and def.kind ~= "Portal" then
			local flat = Vector3.new(goal.X - here.X, 0, goal.Z - here.Z)
			if flat.Magnitude <= Config.ReachStuds then
				advance(step + 1)
			end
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

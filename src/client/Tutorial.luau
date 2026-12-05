--!strict
-- First-time tutorial (Gauche; Asta 4 30.11: now leads into the open world; Asta 5 1.12: no welcome
-- card, step 1 starts by itself): gate -> first wild kill -> first gather. Starts once the title screen
-- and the class select are closed, for a player whose saved TutorialStep (PrefsService) is below
-- Tutorial.DoneStep. Each step: an objective card at the top, a floating marker over the goal, and
-- the goal on the compass/minimap (TownMap.setTarget). Progress is sent to the server, so a player
-- who leaves halfway resumes there. "Skip" ends it for good.
--   0 not started  ->  1 walk out of the gate  ->  2 defeat a creature outside (server attribute
--   WildKills, GameAnalytics)  ->  3 gather wood / stone (Wood / Stone attributes)  ->  4 done.
-- The done card points at the Forge and the arena Portal, so the arena path stays one tap away.
-- "Skip" saves UiConfig.Tutorial.SkipStep (counts as done) so analytics can tell skips apart.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local Net = require(ReplicatedStorage.Shared.Net)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local TownMap = require(script.Parent.TownMap)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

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
		nightText = "It's night, but the guards lower the bridge for new heroes. Follow the GOAL to the gate.",
		kind = "Gate",
		done = "reach",
	},
	{
		title = "Defeat a Creature",
		text = "Defeat a creature at the beast camp. {attack}",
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

-- Zora 2 (Studio 2.12: a new phone player was never told how to fight): the fight step names the
-- real buttons, and two one-time tips take over the card text for TIP_SECONDS: guard (or dash) on the
-- first hit taken, then the special a little later.
local TIP_SECONDS = 6
local SPECIAL_AFTER = 14 -- s into the fight step (or right after the guard tip) the special tip shows
local touch = UserInputService.TouchEnabled
local keys = CombatConfig.Client.KitKeys
local TIPS = {
	attack = if touch
		then "Tap or hold ⚔️ to attack, hold 💥 for a heavy hit."
		else `Click to attack, hold {keys.Charge.Name} for a heavy hit.`,
	guard = if touch
		then "It hits back! Hold 🛡️ to guard and take less damage."
		else `It hits back! Hold {CombatConfig.Client.GuardKey.Name} to guard and take less damage.`,
	dash = if touch
		then "It hits back! Tap 💨 to dash away."
		else `It hits back! Press {keys.Escape.Name} to dash away.`,
	special = if touch
		then "Tap ✨ for your special attack. It recharges after each use."
		else `Press {keys.Special.Name} for your special attack. It recharges after each use.`,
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
	-- Asta 3.12: night fell ~2:40 in, before the tutorial was done, so a new hero's first walks were in
	-- the dark. On this screen only, it stays day until the tutorial ends (the server's clock runs on
	-- underneath; the moment the tutorial is done this screen takes the real time again).
	local holdingDay = false
	RunService:BindToRenderStep("TutorialDaylight", Enum.RenderPriority.First.Value, function()
		local step = player:GetAttribute("TutorialStep")
		local inTutorial = type(step) == "number" and step < UiConfig.Tutorial.DoneStep
		if RunView.inRun() then
			-- an arena run owns the sky (ArenaLook draws its night at the same render priority): the
			-- day hold clamped that night back to 8+ for a tutorial hero (QUINN 12-05: bright arena)
			holdingDay = false
		elseif inTutorial then
			local clock = Lighting.ClockTime
			if holdingDay or clock < UiConfig.Tutorial.DayFrom or clock > UiConfig.Tutorial.DayUntil then
				holdingDay = true
				Lighting.ClockTime = math.clamp(
					TownClock.clockTime(workspace:GetServerTimeNow()),
					UiConfig.Tutorial.DayFrom,
					UiConfig.Tutorial.DayUntil
				)
			end
		elseif holdingDay then
			holdingDay = false
			Lighting.ClockTime = TownClock.clockTime(workspace:GetServerTimeNow())
		end
	end)
	local stepRemote = Net.getEvent("TutorialStep")
	local gui = UiKit.screen("Tutorial", 8)

	-- Objective card, top centre below the stage status / banner / hint lines (y 50-214).
	-- Phones (Asta 6 phone test 2.12): top centre hid the monsters' names, health bars and hit numbers,
	-- and the LEVEL UP card and loot labels piled on it. It now sits at the left edge under the Menu
	-- button, a narrower card clear of the fight in the middle and of the joystick below.
	local compact = UiKit.compact()
	local card = if compact
		then UiKit.panel(
			gui,
			UDim2.fromOffset(Config.CompactWidth, 84),
			UDim2.fromOffset(Config.CompactLeft, Config.CompactTop),
			Vector2.new(0, 0)
		)
		else UiKit.panel(gui, UDim2.fromOffset(420, 78), UDim2.new(0.5, 0, 0, Config.Top), Vector2.new(0.5, 0))
	card.Visible = false
	local stroke = card:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = Theme.Gold
		stroke.Transparency = 0.2
	end
	local pop = UiKit.scaler(card)
	local title = UiKit.label(card, "", if compact then 15 else 20)
	title.Size = UDim2.new(1, if compact then -74 else -90, 0, 26)
	title.Position = UDim2.fromOffset(if compact then 10 else 14, 8)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Theme.Gold
	local body = UiKit.label(card, "", if compact then 13 else 15, Theme.BodyFont)
	body.Size = if compact then UDim2.new(1, -20, 0, 46) else UDim2.new(1, -28, 0, 38)
	body.Position = UDim2.fromOffset(if compact then 10 else 14, 34)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -8, 0, 8)
	skip.Size = UDim2.fromOffset(if compact then 56 else 70, 26)
	skip.BackgroundColor3 = Theme.Buttons.Plain
	skip.Font = Theme.BodyFont
	skip.TextSize = 14
	skip.TextColor3 = Theme.TextColor
	skip.Text = "Skip"
	UiKit.corner(skip, 6)
	UiKit.sheen(UiKit.stroke(skip, Theme.StrokeColor, 0.2, 1.5))
	skip.Parent = card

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

	-- One-time fight tips (see TIPS).
	local tipText: string? = nil
	local tipUntil = 0
	local guardTold, specialTold = false, false
	local fightSince: number? = nil
	local function tip(text: string)
		tipText = text
		tipUntil = os.clock() + TIP_SECONDS
		pop:pop(1.1, 0.25)
		MusicDirector.playUi("Whoosh")
	end
	local function watchHits(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		local last = humanoid.Health
		humanoid.HealthChanged:Connect(function(health: number)
			if health < last and not guardTold and step == 2 and card.Visible then
				guardTold = true
				local kit = character:GetAttribute("Kit")
				local def = if type(kit) == "string" then Kits.get(kit) :: any else nil
				local canGuard = def == nil or def.CanGuard ~= false
				tip(if canGuard then TIPS.guard else TIPS.dash)
				fightSince = os.clock() - SPECIAL_AFTER + TIP_SECONDS + 2 -- the special right after
			end
			last = health
		end)
	end
	if player.Character then
		task.spawn(watchHits, player.Character)
	end
	player.CharacterAdded:Connect(watchHits)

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
		card.Visible = false
		anchor.Parent = nil
		TownMap.setTarget(nil)
		if value >= Config.DoneStep then
			return
		end
		if value == 0 then
			return -- step 1 starts as soon as blocked() clears (see Heartbeat)
		end
		local def = STEPS[value]
		stepKills, stepGathered = kills, gathered
		title.Text = `{value}/{#STEPS}  {def.title}`
		body.Text = (string.gsub(def.text, "{attack}", TIPS.attack)) -- never show the raw "{attack}"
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
			-- phones: shorter, the quest chip / party / bounty lines come back to that corner now
			task.delay(if compact then 6 else 7, function() -- new-player audit 5.12: 4 s on a phone went unseen
				if step >= Config.DoneStep then
					card.Visible = false
				end
			end)
			return
		end
		MusicDirector.playUi("Coins")
		show(value)
	end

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
		local inRun = RunView.inRun()
		-- Only in the lobby / open world: nothing shows or advances during a run (it waits for the next Idle).
		if inRun or blocked() then
			card.Visible = false
			anchor.Parent = nil
			TownMap.setTarget(nil)
			return
		end
		if step == 0 then
			-- Asta 5: no welcome card to tap through. The first goal appears the moment the title and
			-- the class pick are gone, so a new player is moving within seconds (Skip is on the card).
			send(1)
			show(1)
			return
		end
		card.Visible = true
		local def = STEPS[step]
		local night = TownClock.isNight(TownClock.clockTime(workspace:GetServerTimeNow()))
		local text = if night and def.nightText then def.nightText else def.text
		text = string.gsub(text, "{attack}", TIPS.attack)
		local now = os.clock()
		if step == 2 then
			fightSince = fightSince or now
			if not specialTold and now - (fightSince :: number) >= SPECIAL_AFTER and now >= tipUntil then
				specialTold = true
				tip(TIPS.special)
			end
		elseif step == 3 and not specialTold then
			specialTold = true -- the first kill came fast: tell it now
			tip(TIPS.special)
		end
		if tipText and now < tipUntil then
			text = tipText :: string
		end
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

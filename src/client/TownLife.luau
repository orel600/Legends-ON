--!strict
-- Town life on THIS client only (cosmetic, no network, no server cost):
--   chickens that wander, peck, and run flapping from any player who comes close;
--   lamps and house windows that follow the town's time of day (Shared.TownClock);
--   speech bubbles when a player talks to a townsperson ("TalkPrompt" on "TownTalker" models);
--   ambient sounds (TownConfig.Sounds; empty id lists stay silent).
-- Numbers in TownConfig.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)
local Story = require(script.Parent.Story)

local localPlayer = Players.LocalPlayer
local Pal = TownConfig.Palette
local ChickenCfg = TownConfig.Chickens

local TownLife = {}

---------------------------------------------------------------------------------------------------
-- Chickens

type Piece = { part: BasePart, offset: CFrame, role: string }
type Chicken = {
	pieces: { Piece },
	pos: Vector3,
	heading: number,
	target: Vector3,
	state: string, -- "Idle" | "Walk" | "Flee"
	timer: number,
	home: Vector3,
	wander: number,
	maxRadius: number,
	phase: number,
	peck: number,
}

local chickens: { Chicken } = {}
local rng = Random.new()

local function chickenPart(parent: Instance, size: Vector3, color: Color3, wedge: boolean?): BasePart
	local p: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function newChicken(parent: Instance, home: Vector3, wander: number, maxRadius: number, brown: boolean): Chicken
	local model = Instance.new("Model")
	model.Name = "Chicken"
	model.Parent = parent
	CollectionService:AddTag(model, "Critter") -- a blob shadow under it (GroundShadows)
	local feathers = if brown then Color3.fromRGB(168, 104, 60) else Color3.fromRGB(245, 242, 232)
	local red = Color3.fromRGB(206, 40, 40)
	local beak = Color3.fromRGB(240, 186, 60)
	local legs = Color3.fromRGB(232, 150, 50)
	local defs: { { Vector3 | Color3 | CFrame | string | boolean } } = {
		{ Vector3.new(1.1, 0.9, 1.4), feathers, CFrame.new(0, 1.25, 0), "Body", false },
		{ Vector3.new(0.8, 0.8, 0.5), feathers, CFrame.new(0, 1.65, 0.85), "Tail", true },
		{ Vector3.new(0.6, 0.7, 0.6), feathers, CFrame.new(0, 1.95, -0.65), "Head", false },
		{ Vector3.new(0.15, 0.3, 0.4), red, CFrame.new(0, 2.42, -0.65), "Head", false },
		{ Vector3.new(0.25, 0.2, 0.3), beak, CFrame.new(0, 1.95, -1.05), "Head", false },
		{ Vector3.new(0.15, 0.25, 0.12), red, CFrame.new(0, 1.66, -0.97), "Head", false },
		{ Vector3.new(0.15, 0.6, 0.9), feathers, CFrame.new(-0.6, 1.3, 0.05), "WingL", false },
		{ Vector3.new(0.15, 0.6, 0.9), feathers, CFrame.new(0.6, 1.3, 0.05), "WingR", false },
		{ Vector3.new(0.15, 0.8, 0.15), legs, CFrame.new(-0.25, 0.4, 0), "LegL", false },
		{ Vector3.new(0.15, 0.8, 0.15), legs, CFrame.new(0.25, 0.4, 0), "LegR", false },
	}
	local pieces: { Piece } = {}
	for _, d in defs do
		local p = chickenPart(model, d[1] :: Vector3, d[2] :: Color3, d[5] :: boolean)
		table.insert(pieces, { part = p, offset = d[3] :: CFrame, role = d[4] :: string })
	end
	local start = home + Vector3.new(rng:NextNumber(-wander, wander), 0, rng:NextNumber(-wander, wander))
	return {
		pieces = pieces,
		pos = start,
		heading = rng:NextNumber(0, math.pi * 2),
		target = start,
		state = "Idle",
		timer = rng:NextNumber(0.5, 3),
		home = home,
		wander = wander,
		maxRadius = maxRadius,
		phase = rng:NextNumber(0, 10),
		peck = 0,
	}
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function headingTo(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z) -- the chicken looks along its local -Z
end

local function turnTowards(current: number, goal: number, maxStep: number): number
	local diff = (goal - current + math.pi) % (math.pi * 2) - math.pi
	return current + math.clamp(diff, -maxStep, maxStep)
end

local function nearestThreat(pos: Vector3, threats: { Vector3 }): (Vector3?, number)
	local best: Vector3? = nil
	local bestDist = math.huge
	for _, t in threats do
		local d = (flat(t) - flat(pos)).Magnitude
		if d < bestDist then
			best, bestDist = t, d
		end
	end
	return best, bestDist
end

local function stepChicken(c: Chicken, dt: number, threats: { Vector3 })
	local threat, dist = nearestThreat(c.pos, threats)
	local speed = 0
	if threat and dist < ChickenCfg.FleeRadius then
		c.state = "Flee"
	elseif c.state == "Flee" and (not threat or dist > ChickenCfg.FleeRadius * 1.6) then
		c.state = "Idle"
		c.timer = rng:NextNumber(1, 3)
	end

	if c.state == "Flee" and threat then
		local away = flat(c.pos - threat)
		if away.Magnitude < 0.01 then
			away = Vector3.new(1, 0, 0)
		end
		local dir = away.Unit
		local fromHome = flat(c.pos - c.home)
		if fromHome.Magnitude > c.maxRadius * 0.7 then
			-- near the edge of its area: bend the run back round towards home
			dir = (dir - fromHome.Unit * 1.2).Unit
		end
		c.heading = turnTowards(c.heading, headingTo(dir), dt * 10)
		speed = ChickenCfg.RunSpeed
	elseif c.state == "Walk" then
		local to = flat(c.target - c.pos)
		if to.Magnitude < 0.5 then
			c.state = "Idle"
			c.timer = rng:NextNumber(1, 4)
		else
			c.heading = turnTowards(c.heading, headingTo(to), dt * 5)
			speed = ChickenCfg.WalkSpeed
		end
	else
		c.timer -= dt
		if c.peck <= 0 and rng:NextNumber() < dt * 0.8 then
			c.peck = 0.35
		end
		if c.timer <= 0 then
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(0, c.wander)
			c.target = c.home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			c.state = "Walk"
		end
	end

	if speed > 0 then
		local forward = Vector3.new(-math.sin(c.heading), 0, -math.cos(c.heading))
		c.pos += forward * speed * dt
		-- never further than maxRadius from home
		local fromHome = flat(c.pos - c.home)
		if fromHome.Magnitude > c.maxRadius then
			c.pos = c.home + fromHome.Unit * c.maxRadius
		end
		c.phase += dt * speed * 2.2
	end
	c.peck = math.max(0, c.peck - dt)
end

local function poseChicken(c: Chicken, ground: number, parts: { BasePart }, cframes: { CFrame })
	local moving = c.state ~= "Idle"
	local fleeing = c.state == "Flee"
	local hop = if fleeing
		then math.abs(math.sin(c.phase)) * 0.45
		elseif moving then math.abs(math.sin(c.phase)) * 0.1
		else 0
	local root = CFrame.new(c.pos.X, ground + hop, c.pos.Z) * CFrame.Angles(0, c.heading, 0)
	local swing = if moving then math.sin(c.phase) * 0.7 else 0
	local flap = if fleeing then math.sin(c.phase * 3) * 0.9 else 0
	local peckDip = if c.peck > 0 then math.sin((c.peck / 0.35) * math.pi) else 0
	for _, piece in c.pieces do
		local cf = root * piece.offset
		if piece.role == "Head" then
			cf = root * CFrame.new(0, -0.55 * peckDip, -0.3 * peckDip) * piece.offset
		elseif piece.role == "WingL" then
			cf = cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(0, -0.3, 0)
		elseif piece.role == "WingR" then
			cf = cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(0, -0.3, 0)
		elseif piece.role == "LegL" then
			cf = cf * CFrame.new(0, 0.4, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -0.4, 0)
		elseif piece.role == "LegR" then
			cf = cf * CFrame.new(0, 0.4, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -0.4, 0)
		end
		table.insert(parts, piece.part)
		table.insert(cframes, cf)
	end
end

local function startChickens()
	local folder = Instance.new("Folder")
	folder.Name = "TownChickens"
	folder.Parent = workspace
	for i = 1, ChickenCfg.Count do
		table.insert(
			chickens,
			newChicken(folder, ChickenCfg.Center, ChickenCfg.WanderRadius, ChickenCfg.MaxRadius, i % 4 == 0)
		)
	end
	for i, home in ChickenCfg.Extra do
		table.insert(
			chickens,
			newChicken(folder, home, ChickenCfg.ExtraWanderRadius, ChickenCfg.ExtraMaxRadius, i % 2 == 0)
		)
	end
	local ground = TownConfig.Ground.GrassTop
	local threats: { Vector3 } = {}
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	-- Phones animate only the chickens near the camera (Grey 2, PerfConfig.Phone).
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local updateRange = if touchOnly
		then math.min(ChickenCfg.UpdateRange, PerfConfig.Phone.ChickenUpdateRange)
		else ChickenCfg.UpdateRange
	RunService.Heartbeat:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		table.clear(threats)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				table.insert(threats, root.Position)
			end
		end
		table.clear(parts)
		table.clear(cframes)
		local step = math.min(dt, 0.1)
		for _, c in chickens do
			if (c.pos - eye).Magnitude < updateRange then
				stepChicken(c, step, threats)
				poseChicken(c, ground, parts, cframes)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- Lamps + windows follow the time of day

local windowsLit: boolean? = nil

-- Market lanterns, lantern strings, moonpetals (tag "TownNightGlow"): Neon NightColor after dusk, their
-- own colour and material by day.
local function setGlow(g: Instance, lit: boolean)
	if not g:IsA("BasePart") then
		return
	end
	if g:GetAttribute("DayColor") == nil then
		g:SetAttribute("DayColor", g.Color)
		g:SetAttribute("DayMaterial", g.Material.Name)
	end
	local nightColor = g:GetAttribute("NightColor")
	local dayColor = g:GetAttribute("DayColor")
	local dayMaterial = g:GetAttribute("DayMaterial")
	if lit and typeof(nightColor) == "Color3" then
		g.Color = nightColor
		g.Material = Enum.Material.Neon
	elseif typeof(dayColor) == "Color3" and type(dayMaterial) == "string" then
		g.Color = dayColor
		g.Material = (Enum.Material :: any)[dayMaterial]
	end
end

-- (parts that stream in later pick up the current look)
CollectionService:GetInstanceAddedSignal("TownNightGlow"):Connect(function(g)
	setGlow(g, windowsLit == true)
end)

local function updateLights()
	local night = TownClock.nightAmount(Lighting.ClockTime)
	local scale = TownConfig.Lamp.DayScale + (1 - TownConfig.Lamp.DayScale) * night
	for _, light in CollectionService:GetTagged("TownLamp") do
		if light:IsA("PointLight") then
			local base = light:GetAttribute("BaseBrightness")
			if type(base) == "number" then
				light.Brightness = base * scale
			end
		end
	end
	local lit = night > 0.5
	if lit ~= windowsLit then
		windowsLit = lit
		for _, w in CollectionService:GetTagged("TownWindow") do
			if w:IsA("BasePart") then
				w.Color = if lit then Pal.WindowNight else Pal.WindowDay
				w.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
		for _, g in CollectionService:GetTagged("TownNightGlow") do
			setGlow(g, lit)
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Talk bubbles

local lineIndex: { [Instance]: number } = {}

local function showBubble(model: Model)
	local raw = model:GetAttribute("TalkLines")
	local head = model:FindFirstChild("Head")
	if type(raw) ~= "string" or not head or not head:IsA("BasePart") then
		return
	end
	local lines = string.split(raw, "|")
	local index = (lineIndex[model] or 0) % #lines + 1
	lineIndex[model] = index
	local prompt = model:FindFirstChild("TalkPrompt", true)
	local who = if prompt and prompt:IsA("ProximityPrompt") then prompt.ObjectText else model.Name
	if Story.say(who, lines[index]) then
		return
	end

	local old = head:FindFirstChild("TalkBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TalkBubble"
	gui.Size = UDim2.fromOffset(300, 90)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = true -- stall awnings, roofs and helmets must not hide it
	gui.Adornee = head
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(250, 244, 228)
	frame.BackgroundTransparency = 0.05
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = frame
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = Color3.fromRGB(50, 38, 30)
	label.TextWrapped = true
	label.TextScaled = true
	label.Text = lines[index]
	label.Parent = frame
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 24
	limit.Parent = label
	gui.Parent = head
	task.delay(TownConfig.Talk.BubbleSeconds, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

---------------------------------------------------------------------------------------------------
-- Ambient sounds

-- Every loop plays as two copies: a few seconds before the playing copy ends, the other one starts
-- at a random point in the first part of the file and the two crossfade (equal power). No file is
-- heard wrapping on its own seam, and a stand-out moment (a clang in the market) never repeats on
-- a fixed beat. Loops shorter than 3 x the overlap just loop.
type Ambient = {
	sound: Sound, -- the copy playing now
	twin: Sound?, -- the copy that takes over (nil until the file has loaded)
	def: TownConfig.AmbientSound,
	level: number, -- zone / day-night volume, smoothed
	fade: number, -- seconds into a crossfade, -1 = none
}
local ambients: { Ambient } = {}

local function loadFirst(a: Ambient, ids: { number })
	task.spawn(function()
		local sound = a.sound
		for _, id in ids do
			sound.SoundId = `rbxassetid://{id}`
			local t0 = os.clock()
			while not sound.IsLoaded and os.clock() - t0 < 4 do
				task.wait(0.2)
			end
			if sound.IsLoaded then
				local twin = sound:Clone()
				twin.Volume = 0
				twin.Parent = sound.Parent
				a.twin = twin
				sound:Play()
				return
			end
		end
	end)
end

local function startSounds()
	local holder = Instance.new("Folder")
	holder.Name = "TownAmbience"
	holder.Parent = workspace
	for name, def in TownConfig.Sounds do
		if #def.Ids > 0 then
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.Looped = true
			sound.Volume = 0
			if def.Position then
				local anchor = Instance.new("Part")
				anchor.Name = name
				anchor.Anchored = true
				anchor.CanCollide = false
				anchor.CanQuery = false
				anchor.CanTouch = false
				anchor.Transparency = 1
				anchor.Size = Vector3.one
				anchor.Position = def.Position
				anchor.Parent = holder
				sound.RollOffMaxDistance = def.RollOff or 60
				sound.RollOffMinDistance = 8
				sound.Parent = anchor
			else
				sound.Parent = SoundService
			end
			if def.Compress then
				-- tame loud moments in a busy file so it can play louder overall (the twin copy clones it)
				local comp = Instance.new("CompressorSoundEffect")
				comp.Threshold = def.Compress
				comp.Ratio = 10
				comp.Attack = 0.005
				comp.Release = 0.15
				comp.Parent = sound
			end
			local a: Ambient = { sound = sound, twin = nil, def = def, level = 0, fade = -1 }
			loadFirst(a, def.Ids)
			table.insert(ambients, a)
		end
	end
end

local function updateSounds()
	local zone = localPlayer:GetAttribute("Zone")
	local inLobby = zone == "Town" or zone == "Meadow"
	local night = TownClock.isNight(Lighting.ClockTime)
	for _, a in ambients do
		local when = a.def.When
		local here = if a.def.TownOnly then zone == "Town" else inLobby
		local on = here and (when == "Always" or (when == "Night") == night)
		local goal = if on then a.def.Volume else 0
		a.level += (goal - a.level) * 0.25
	end
end

-- Every frame: crossfade gains times the smoothed level.
local function mixSounds(dt: number)
	local overlap = TownConfig.AmbientLoopOverlap
	for _, a in ambients do
		local sound, twin = a.sound, a.twin
		local len = sound.TimeLength
		if twin and len >= overlap * 3 then
			if a.fade < 0 and sound.Playing and sound.TimePosition >= len - overlap then
				twin.TimePosition = math.random() * len * TownConfig.AmbientStartSpread
				twin:Play()
				a.fade = 0
			end
			if a.fade >= 0 then
				a.fade += dt
				local t = math.min(1, a.fade / overlap)
				sound.Volume = a.level * math.cos(t * math.pi / 2)
				twin.Volume = a.level * math.sin(t * math.pi / 2)
				if t >= 1 then
					sound:Stop()
					a.sound, a.twin = twin, sound
					a.fade = -1
				end
				continue
			end
		end
		sound.Volume = a.level
	end
end

---------------------------------------------------------------------------------------------------

function TownLife.start()
	startChickens()
	startSounds()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer or prompt.Name ~= "TalkPrompt" then
			return
		end
		local model = prompt:FindFirstAncestorOfClass("Model")
		if model and CollectionService:HasTag(model, "TownTalker") then
			showBubble(model)
		end
	end)
	RunService.Heartbeat:Connect(mixSounds)
	task.spawn(function()
		while true do
			updateLights()
			updateSounds()
			task.wait(0.5)
		end
	end)
end

return TownLife

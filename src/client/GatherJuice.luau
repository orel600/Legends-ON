--!strict
-- The extra fun around gathering (GatherFunConfig, server GatherFun), drawn only on the screen:
--  * sounds for every chop, mine, lucky hit, tree crash, rock burst, rare find, Frenzy and upgrade
--  * golden trees / crystal rocks glow, sparkle and chime
--  * a streak meter over your head ("12 in a row = Frenzy"), then a fire aura during the Frenzy
--  * a rare find: a pillar of light where it broke and a big banner for the finder
--  * a tool upgrade: a burst of light around the player
--  * the trader's Upgrade button shows YOUR next tool and its price
-- GatherFx still draws the swing, the pieces and the hit text. This file never sends anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local GatherFunConfig = require(ReplicatedStorage.Shared.Config.GatherFunConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local localPlayer = Players.LocalPlayer
local SHOW_DISTANCE = GatherConfig.ShowDistance

local GatherJuice = {}

-- ===== Sounds =====

local group: SoundGroup = nil :: any
local templates: { [string]: { Sound } } = {} -- our own sounds: all that loaded; else one fallback
local customLoaded: { [string]: boolean } = {}

local function makeSound(name: string, content: string, volume: number, range: number): Sound?
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = content
	sound.Volume = volume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 10
	sound.RollOffMaxDistance = range
	sound.SoundGroup = group
	local loaded = false
	pcall(function()
		ContentProvider:PreloadAsync({ sound }, function(_, status: Enum.AssetFetchStatus)
			loaded = status == Enum.AssetFetchStatus.Success
		end)
	end)
	if loaded then
		sound.Parent = group
		return sound
	end
	sound:Destroy()
	return nil
end

local function loadSounds()
	group = Instance.new("SoundGroup")
	group.Name = "GatherSFX"
	group.Volume = GatherFunConfig.SoundsVolume
	group.Parent = SoundService
	for name, def in GatherFunConfig.Sounds do
		task.spawn(function()
			local mine: { Sound } = {}
			for _, custom in def.Custom or {} do
				local id = CustomAudioIds.get(custom.Name)
				local sound = if id then makeSound(name, `rbxassetid://{id}`, custom.Volume, def.Range) else nil
				if sound then
					table.insert(mine, sound)
				end
			end
			if #mine > 0 then
				templates[name] = mine
				customLoaded[name] = true
				return
			end
			for _, content in def.Ids do
				local sound = makeSound(name, content, def.Volume, def.Range)
				if sound then
					templates[name] = { sound }
					return
				end
			end
		end)
	end
end

local function anchorAt(position: Vector3, lifetime: number): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position
	anchor.Parent = workspace
	Debris:AddItem(anchor, lifetime)
	return anchor
end

local function near(position: Vector3, who: Player?): boolean
	if who == localPlayer then
		return true
	end
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude <= SHOW_DISTANCE
end

local function play(name: string, at: Vector3, delaySeconds: number?)
	local list = templates[name]
	local def = GatherFunConfig.Sounds[name]
	if not list or not def then
		return
	end
	local pitch = if customLoaded[name] then def.CustomPitch or GatherFunConfig.CustomPitch else def.Pitch
	local function go()
		local anchor = anchorAt(at, 4)
		local sound = list[math.random(#list)]:Clone()
		sound.PlaybackSpeed = pitch[1] + math.random() * (pitch[2] - pitch[1])
		sound.Parent = anchor
		sound:Play()
	end
	if delaySeconds and delaySeconds > 0 then
		task.delay(delaySeconds, go)
	else
		go()
	end
end

local function rootOf(player: Player?): BasePart?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function emitter(parent: Instance, color: Color3, rate: number, speed: number, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 4, 0)
	e.Rate = rate
	e.Parent = parent
	return e
end

-- ===== Golden nodes =====

type Glow = { highlight: Highlight, light: PointLight, sparkles: ParticleEmitter }
local glows: { [Model]: Glow } = {}

local function kindOf(model: Model): string
	local top = model:FindFirstChild("Top")
	return if top and top:FindFirstChild("Trunk") then "Tree" else "Rock"
end

local function setGlow(model: Model)
	local golden = model:GetAttribute(GatherFunConfig.GoldenAttribute) == true
	local glow = glows[model]
	if not golden then
		if glow then
			glow.highlight:Destroy()
			glow.light:Destroy()
			glow.sparkles:Destroy()
			glows[model] = nil
		end
		return
	end
	if glow then
		return
	end
	local crown = model:FindFirstChild("Crown", true) or model:FindFirstChildWhichIsA("BasePart", true)
	if not (crown and crown:IsA("BasePart")) then
		return
	end
	local colors = GatherFunConfig.GoldenColor :: { [string]: Color3 }
	local color = colors[kindOf(model)] or Color3.fromRGB(255, 200, 60)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.55
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.OutlineTransparency = 0.3
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = model
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 18
	light.Brightness = 2
	light.Parent = crown
	local sparkles = emitter(crown, color, 8, 3, 0.5)
	glows[model] = { highlight = highlight, light = light, sparkles = sparkles }
	if near(crown.Position, nil) then
		play("Golden", crown.Position)
	end
end

-- Nir 3.12: "does it work with every tree?" Only the gathering trees and rocks do, and they looked
-- like the forest's. A small chip over each one says which (and what to do), seen from up close.
local Chip = GatherConfig.NodeChip
local function addChip(model: Model)
	local stump = model:FindFirstChild("Stump")
	if not (stump and stump:IsA("BasePart")) or model:FindFirstChild("GatherChip") then
		return
	end
	local board = Instance.new("BillboardGui")
	board.Name = "GatherChip"
	board.Size = UDim2.fromOffset(Chip.Width, Chip.Height)
	board.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + Chip.Above, 0)
	board.MaxDistance = Chip.MaxDistance
	board.LightInfluence = 0
	board.Adornee = stump
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(30, 24, 18)
	label.BackgroundTransparency = 0.25
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Chip.Color
	label.Text = if kindOf(model) == "Tree" then Chip.TreeText else Chip.RockText
	label.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	board.Parent = model
end

local function watchNode(model: Model)
	addChip(model)
	setGlow(model)
	model:GetAttributeChangedSignal(GatherFunConfig.GoldenAttribute):Connect(function()
		setGlow(model)
	end)
	model.Destroying:Connect(function()
		glows[model] = nil
	end)
end

-- ===== Streak meter and Frenzy =====

local meter: BillboardGui = nil :: any
local meterFill: Frame = nil :: any
local meterText: TextLabel = nil :: any
local lastStreak = 0
local streakAt = 0
local frenzyUntil = 0

local function buildMeter()
	meter = Instance.new("BillboardGui")
	meter.Name = "GatherStreak"
	meter.Size = UDim2.fromOffset(120, 34)
	meter.StudsOffset = Vector3.new(0, 4.2, 0)
	meter.AlwaysOnTop = true
	meter.Enabled = false
	meter.ResetOnSpawn = false
	meter.Parent = localPlayer:WaitForChild("PlayerGui")
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, 10)
	back.Position = UDim2.new(0, 0, 1, -10)
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 14)
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Parent = meter
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = back
	meterFill = Instance.new("Frame")
	meterFill.Size = UDim2.fromScale(0, 1)
	meterFill.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
	meterFill.BorderSizePixel = 0
	meterFill.Parent = back
	corner:Clone().Parent = meterFill
	meterText = Instance.new("TextLabel")
	meterText.Size = UDim2.new(1, 0, 1, -12)
	meterText.BackgroundTransparency = 1
	meterText.Font = Enum.Font.FredokaOne
	meterText.TextScaled = true
	meterText.TextColor3 = Color3.fromRGB(255, 220, 140)
	meterText.TextStrokeTransparency = 0.2
	meterText.Parent = meter
end

local function refreshMeter()
	local root = rootOf(localPlayer)
	meter.Adornee = root
	local now = os.clock()
	if now < frenzyUntil then
		meter.Enabled = root ~= nil
		local left = frenzyUntil - now
		meterText.Text = `🔥 FRENZY! {math.ceil(left)}`
		meterText.TextColor3 = Color3.fromRGB(255, 120, 40)
		meterFill.Size = UDim2.fromScale(left / GatherFunConfig.FrenzySeconds, 1)
		meterFill.BackgroundColor3 = Color3.fromRGB(255, 80, 30)
		return
	end
	local fresh = now - streakAt < GatherFunConfig.StreakWindow
	meter.Enabled = root ~= nil and fresh and lastStreak > 1
	meterText.Text = `🔥 {lastStreak}/{GatherFunConfig.FrenzyAt}`
	meterText.TextColor3 = Color3.fromRGB(255, 220, 140)
	meterFill.Size = UDim2.fromScale(lastStreak / GatherFunConfig.FrenzyAt, 1)
	meterFill.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
end

local function onFrenzy(data: { [string]: any })
	local player: Player? = data.player
	local root = rootOf(player)
	if not root or not near(root.Position, player) then
		return
	end
	local seconds: number = data.seconds
	play("Frenzy", root.Position)
	-- A fire aura on the player for the whole Frenzy (everyone nearby sees it).
	local fire = emitter(root, Color3.fromRGB(255, 120, 30), 30, 5, 1.1)
	fire.EmissionDirection = Enum.NormalId.Top
	task.delay(seconds, function()
		fire.Enabled = false
		Debris:AddItem(fire, 1.5)
	end)
	if player == localPlayer then
		frenzyUntil = os.clock() + seconds
		local banner = Instance.new("BillboardGui")
		banner.Size = UDim2.fromOffset(260, 60)
		banner.StudsOffset = Vector3.new(0, 6, 0)
		banner.AlwaysOnTop = true
		banner.Adornee = root
		banner.Parent = meter.Parent
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = "FRENZY!"
		label.TextColor3 = Color3.fromRGB(255, 110, 30)
		label.TextStrokeTransparency = 0
		label.Parent = banner
		local scale = Instance.new("UIScale")
		scale.Scale = 1.8
		scale.Parent = label
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local fade = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.9)
		TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Debris:AddItem(banner, 1.6)
	end
end

-- ===== Rare finds and upgrades =====

-- A pillar of light where the rare find came from; the finder also gets a big banner.
local function onRare(data: { [string]: any })
	local position: Vector3 = data.position
	local chopper: Player? = data.chopper
	if not near(position, chopper) then
		return
	end
	local info = GatherConfig.Items[data.item]
	local color = if info then info.Color else Color3.fromRGB(255, 220, 120)
	play("Rare", position)
	local pillar = Instance.new("Part")
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.CastShadow = false
	pillar.Material = Enum.Material.Neon
	pillar.Color = color
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(60, 2.5, 2.5)
	pillar.CFrame = CFrame.new(position + Vector3.new(0, 26, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	pillar.Transparency = 0.2
	pillar.Parent = workspace
	TweenService:Create(pillar, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Size = Vector3.new(60, 0.2, 0.2),
	}):Play()
	Debris:AddItem(pillar, 1.8)
	local sparkle = emitter(anchorAt(position, 2.5), color, 0, 14, 0.8)
	sparkle:Emit(40)

	local root = rootOf(chopper)
	if chopper == localPlayer and root then
		local banner = Instance.new("BillboardGui")
		banner.Size = UDim2.fromOffset(320, 70)
		banner.StudsOffset = Vector3.new(0, 7, 0)
		banner.AlwaysOnTop = true
		banner.Adornee = root
		banner.Parent = meter.Parent
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = `{if info then info.Icon else "✨"} RARE! +1 {data.item}`
		label.TextColor3 = color
		label.TextStrokeTransparency = 0
		label.Parent = banner
		local scale = Instance.new("UIScale")
		scale.Scale = 2
		scale.Parent = label
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local info2 = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4)
		TweenService:Create(label, info2, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(banner, info2, { StudsOffset = Vector3.new(0, 10, 0) }):Play()
		Debris:AddItem(banner, 2.4)
	end
end

local function onUpgrade(data: { [string]: any })
	local player: Player? = data.player
	local root = rootOf(player)
	if not root or not near(root.Position, player) then
		return
	end
	local tier = GatherFunConfig.Tools[data.level]
	local color = if tier then tier.Head else Color3.fromRGB(255, 220, 120)
	play("Upgrade", root.Position)
	play("Rare", root.Position, 0.25)
	local burst = emitter(anchorAt(root.Position, 2.5), color, 0, 20, 1)
	burst:Emit(60)
end

-- ===== Sounds for the existing show =====

local function onHit(data: { [string]: any })
	local position: Vector3 = data.piece and data.piece.cframe.Position
	if not position or not near(position, data.chopper) or data.quiet then
		return
	end
	play(if data.item == "Stone" then "Mine" else "Chop", position)
	if data.crit then
		play("Crit", position)
	end
	if data.chopper == localPlayer and type(localPlayer:GetAttribute("GatherStreak")) == "number" then
		lastStreak = localPlayer:GetAttribute("GatherStreak") :: number
		streakAt = os.clock()
	end
end

local function where(data: { [string]: any }): Vector3?
	local model: Model? = data.model
	local stump = model and model:FindFirstChild("Stump")
	return if stump and stump:IsA("BasePart") then stump.Position else nil
end

local function onFall(data: { [string]: any })
	local position = where(data)
	if position and near(position, data.chopper) then
		play("TreeCrash", position, (data.creakSeconds or 0) + (data.fallSeconds or 0))
	end
end

local function onCrumble(data: { [string]: any })
	local position = where(data)
	if position and near(position, data.chopper) then
		play("RockBurst", position, data.rumbleSeconds or 0)
	end
end

-- ===== The trader's Upgrade button =====

local function costText(tier: GatherFunConfig.ToolTier): string
	local parts: { string } = {}
	for _, item in GatherConfig.ItemOrder do
		local amount = tier.Cost[item]
		if amount and amount > 0 then
			table.insert(parts, `{amount}{GatherConfig.Items[item].Icon}`)
		end
	end
	if tier.Coins > 0 then
		table.insert(parts, `{tier.Coins}💰`) -- not the coin U+1FA99: Roblox has no font for that block
	end
	return table.concat(parts, " ")
end

local prompts: { ProximityPrompt } = {}

local function refreshPrompts()
	local level = localPlayer:GetAttribute(GatherFunConfig.ToolAttribute)
	local current = if type(level) == "number" then level else 1
	local nextTier = GatherFunConfig.Tools[current + 1]
	for _, prompt in prompts do
		if nextTier then
			prompt.ActionText = `{nextTier.Name}: {costText(nextTier)}`
			prompt.Enabled = true
		else
			prompt.Enabled = false -- nothing left to buy
		end
	end
end

local function watchDescendant(item: Instance)
	if item:IsA("ProximityPrompt") and item.Name == GatherFunConfig.Upgrade.PromptName then
		table.insert(prompts, item)
		refreshPrompts()
	elseif item:IsA("Model") and item:FindFirstChild("Stump") then
		watchNode(item)
	end
end

function GatherJuice.start()
	loadSounds()
	buildMeter()

	task.spawn(function()
		local folder = workspace:WaitForChild(GatherConfig.FolderName, 60)
		if not folder then
			return
		end
		folder.DescendantAdded:Connect(function(item: Instance)
			-- a model's children may stream in after it: check once it is filled in
			task.defer(watchDescendant, item)
		end)
		for _, item in folder:GetDescendants() do
			watchDescendant(item)
		end
	end)
	localPlayer:GetAttributeChangedSignal(GatherFunConfig.ToolAttribute):Connect(refreshPrompts)

	Net.getEvent("GatherFx").OnClientEvent:Connect(function(kind: string, data: { [string]: any })
		if kind == "hit" then
			onHit(data)
		elseif kind == "fall" then
			onFall(data)
		elseif kind == "crumble" then
			onCrumble(data)
		elseif kind == "rare" then
			onRare(data)
		elseif kind == "frenzy" then
			onFrenzy(data)
		elseif kind == "upgrade" then
			onUpgrade(data)
		end
	end)

	task.spawn(function()
		while true do
			refreshMeter()
			task.wait(0.2)
		end
	end)
end

return GatherJuice

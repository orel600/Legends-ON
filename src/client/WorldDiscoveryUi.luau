--!strict
-- World discovery, client side (WorldDiscoveryConfig). Cosmetic + intents only: the server decides
-- every reward and every travel.
--   * "DISCOVERED" banner when a landmark is found (player attribute DiscPlaces grows).
--   * Light pillars over waystones you have not found yet, so you can see where to go from afar.
--   * Your own chest states: opened secrets stay open for you (and the ice stays broken), supply caches
--     show open until they refill, the Fairy Ring chest only appears at night.
--   * Lore card when you read a lore stone; waystone card (travel list + secrets/lore count + a hint
--     for the next secret) when you use a waystone.
--   * Near an unopened treasure: thicker sparkles, a faint gold glow and a soft shimmer (Cfg.Near).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local TreasureJuice = require(script.Parent.TreasureJuice)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer

local WorldDiscoveryUi = {}

local REGION_NAMES = { Meadow = "Meadow", Frostfang = "Frostfang Peaks", Ember = "Ember Wastes" }

local function set(attr: string): { [string]: boolean }
	local out = {}
	local value = localPlayer:GetAttribute(attr)
	if type(value) == "string" then
		for id in string.gmatch(value, "[^,]+") do
			out[id] = true
		end
	end
	return out
end

local function count(s: { [string]: boolean }): number
	local n = 0
	for _ in s do
		n += 1
	end
	return n
end

local function isNight(): boolean
	return TownClock.isNight(TownClock.clockTime(workspace:GetServerTimeNow()))
end

-- ── banner ─────────────────────────────────────────────────────────────

local bannerGui: { small: TextLabel, title: TextLabel, sub: TextLabel }? = nil
local bannerToken = 0

local function showDiscovered(name: string)
	if not bannerGui then
		local gui = UiKit.screen("DiscoveryBanner")
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.fromScale(0.5, 0.3)
		frame.Size = UDim2.new(0.8, 0, 0, 100)
		frame.Parent = gui
		UiKit.scaler(frame)
		local small = UiKit.label(frame, "", 20)
		small.Size = UDim2.new(1, 0, 0, 24)
		small.TextColor3 = Theme.Gold
		local title = UiKit.label(frame, "", 42)
		title.Position = UDim2.fromOffset(0, 26)
		title.Size = UDim2.new(1, 0, 0, 48)
		title.TextScaled = true
		local sub = UiKit.label(frame, "", 18, Theme.BodyFont)
		sub.Position = UDim2.fromOffset(0, 76)
		sub.Size = UDim2.new(1, 0, 0, 22)
		sub.TextColor3 = Cfg.Waystone.RuneColor
		bannerGui = { small = small, title = title, sub = sub }
	end
	local b = bannerGui :: { small: TextLabel, title: TextLabel, sub: TextLabel }
	b.small.Text = "DISCOVERED"
	b.title.Text = string.upper(name)
	local coins = Cfg.DiscoverReward.Coins
	b.sub.Text = if type(coins) == "number" and coins > 0
		then `{Cfg.Text.Attuned}   +{coins} coins`
		else Cfg.Text.Attuned
	bannerToken += 1
	local token = bannerToken
	for _, label in { b.small, b.title, b.sub } do
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
		task.delay(4, function()
			if token ~= bannerToken then
				return -- a newer discovery owns the banner now
			end
			TweenService:Create(label, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
	end
end

-- ── light pillars over undiscovered waystones ──────────────────────────

local pillars: { [string]: BasePart } = {}

local function refreshPillars()
	local found = set("DiscPlaces")
	for _, place in Cfg.Places do
		local want = place.DiscoverRadius > 0 and not found[place.Id]
		if want and not pillars[place.Id] then
			local p = Instance.new("Part")
			p.Name = "DiscoveryPillar"
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = Cfg.Waystone.RuneColor
			p.Transparency = 0.55
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(170, 1.6, 1.6)
			p.CFrame = CFrame.new(place.Waystone + Vector3.new(0, 85 + 12, 0)) * CFrame.Angles(0, 0, math.rad(90))
			p.Parent = workspace
			pillars[place.Id] = p
		elseif not want and pillars[place.Id] then
			pillars[place.Id]:Destroy()
			pillars[place.Id] = nil
		end
	end
end

-- ── chest states (local only) ──────────────────────────────────────────

local function setOpen(chest: Model, open: boolean)
	local lid = chest:FindFirstChild("Lid")
	if not (lid and lid:IsA("BasePart")) then
		return
	end
	if lid:GetAttribute("ClosedCFrame") == nil then
		lid:SetAttribute("ClosedCFrame", lid.CFrame)
	end
	local closed = lid:GetAttribute("ClosedCFrame") :: CFrame
	local isOpen = lid:GetAttribute("IsOpen") == true
	if open == isOpen then
		return
	end
	lid:SetAttribute("IsOpen", open)
	local hinge = (lid:GetAttribute("HingeZ") :: number?) or 1
	local target = if open
		then closed * CFrame.new(0, -0.3, hinge) * CFrame.Angles(math.rad(100), 0, 0) * CFrame.new(0, 0.3, -hinge)
		else closed
	TweenService:Create(lid, TweenInfo.new(0.45, Enum.EasingStyle.Back), { CFrame = target }):Play()
	local sparkle = lid:FindFirstChild("Sparkle")
	if sparkle and sparkle:IsA("ParticleEmitter") then
		sparkle.Enabled = not open
	end
end

local function setVisible(chest: Model, visible: boolean)
	if chest:GetAttribute("LocalVisible") == visible then
		return
	end
	chest:SetAttribute("LocalVisible", visible)
	for _, d in chest:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("BaseTransparency") == nil then
				d:SetAttribute("BaseTransparency", d.Transparency)
			end
			d.Transparency = if visible then d:GetAttribute("BaseTransparency") :: number else 1
			d.CanCollide = visible and d.Name ~= "Lid"
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = visible
		end
	end
end

local function promptOf(chest: Model): ProximityPrompt?
	local body = chest.PrimaryPart
	local p = body and body:FindFirstChildOfClass("ProximityPrompt")
	return p
end

local function refreshChests()
	local folder = workspace:FindFirstChild(Cfg.FolderName)
	if not folder then
		return
	end
	local secrets = set("DiscSecrets")
	local now = workspace:GetServerTimeNow()
	local night = isNight()
	for _, chest in folder:GetChildren() do
		if chest:IsA("Model") then
			local secretId = chest:GetAttribute("SecretId")
			local cacheId = chest:GetAttribute("CacheId")
			local p = promptOf(chest)
			if type(secretId) == "string" then
				local found = secrets[secretId] == true
				local shown = found or chest:GetAttribute("NightOnly") ~= true or night
				setVisible(chest, shown)
				setOpen(chest, found)
				local ice = chest:FindFirstChild("IceBlock")
				if ice and ice:IsA("BasePart") then
					ice.Transparency = if found then 1 else 0.45
					ice.CanCollide = not found
				end
				if p then
					p.Enabled = shown and not found
				end
			elseif type(cacheId) == "string" then
				local readyAt = localPlayer:GetAttribute(`Cache_{cacheId}`)
				local empty = type(readyAt) == "number" and readyAt > now
				setOpen(chest, empty)
				if p then
					p.Enabled = not empty
				end
			end
		end
	end
end

-- ── near an unopened treasure (Rill 4) ─────────────────────────────────

local Near = Cfg.Near
local nearInside: { [Model]: boolean } = {}
local nearChimedAt: { [Model]: number } = {}

local function setNearLook(lid: BasePart, on: boolean)
	local sparkle = lid:FindFirstChild("Sparkle")
	if sparkle and sparkle:IsA("ParticleEmitter") then
		sparkle.Rate = if on then Near.SparkleRate else Near.FarRate
	end
	local glow = lid:FindFirstChild("NearGlow")
	if not glow and on then
		local light = Instance.new("PointLight")
		light.Name = "NearGlow"
		light.Color = Cfg.Juice.Gold
		light.Range = Near.GlowRange
		light.Brightness = 0
		light.Shadows = false
		light.Parent = lid
		glow = light
	end
	if glow and glow:IsA("PointLight") then
		TweenService:Create(glow, TweenInfo.new(0.6), { Brightness = if on then Near.GlowBrightness else 0 }):Play()
	end
end

-- Thicker sparkles + glow while you're within Near.Range of an unopened, visible secret chest; one soft
-- shimmer when you walk into range (again only after walking Near.Leave away and the cooldown).
local function refreshNear()
	local folder = workspace:FindFirstChild(Cfg.FolderName)
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (folder and root and root:IsA("BasePart")) then
		return
	end
	local secrets = set("DiscSecrets")
	local now = os.clock()
	for _, chest in folder:GetChildren() do
		local secretId = chest:GetAttribute("SecretId")
		if chest:IsA("Model") and type(secretId) == "string" then
			local body = chest.PrimaryPart
			local lid = chest:FindFirstChild("Lid")
			if body and lid and lid:IsA("BasePart") then
				local d = (body.Position - root.Position).Magnitude
				local live = secrets[secretId] ~= true and chest:GetAttribute("LocalVisible") ~= false
				local wasIn = nearInside[chest] == true
				local isIn = live and (d <= Near.Range or (wasIn and d <= Near.Leave))
				if isIn ~= wasIn then
					nearInside[chest] = isIn or nil
					setNearLook(lid, isIn)
					local last = nearChimedAt[chest]
					if isIn and (last == nil or now - last >= Near.SoundCooldown) then
						nearChimedAt[chest] = now
						MusicDirector.playAt("TreasureNear", lid)
					end
				end
			end
		end
	end
end

-- ── cards ──────────────────────────────────────────────────────────────

local cardGui: ScreenGui? = nil
local cardFrame: Frame? = nil
local cardAnchor: Vector3? = nil

local function closeCard()
	if cardFrame then
		cardFrame:Destroy()
		cardFrame = nil
	end
	cardAnchor = nil
end

local function newCard(title: string, height: number, anchor: Vector3): Frame
	closeCard()
	if not cardGui then
		cardGui = UiKit.screen("DiscoveryCard", Theme.DisplayOrder + 2)
	end
	local frame, scaler = UiKit.window(
		cardGui :: ScreenGui,
		UDim2.fromOffset(420, height),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		{ title = title, onClose = closeCard, gem = Theme.Sapphire, name = "Card" }
	)
	scaler:pop(Theme.Window.OpenFrom, Theme.Window.OpenSeconds)
	cardFrame = frame
	cardAnchor = anchor
	return frame
end

local function showLore(loreId: string, anchor: Vector3)
	local lore: Cfg.Lore? = nil
	for _, l in Cfg.Lore do
		if l.Id == loreId then
			lore = l
		end
	end
	if not lore then
		return
	end
	local frame = newCard(lore.Title, 250, anchor)
	local body = UiKit.label(frame, lore.Text, 17, Theme.BodyFont)
	body.Position = UDim2.fromOffset(18, 52)
	body.Size = UDim2.new(1, -36, 1, -96)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextColor3 = Color3.fromRGB(240, 230, 210)
	local read = set("DiscLore")
	read[loreId] = true -- this read counts (the server agrees a moment later)
	local foot = UiKit.label(
		frame,
		`Lore {count(read)}/{#Cfg.Lore}  ·  read every stone for a Warden Heart`,
		14,
		Theme.BodyFont
	)
	foot.Position = UDim2.new(0, 18, 1, -36)
	foot.Size = UDim2.new(1, -36, 0, 24)
	foot.TextXAlignment = Enum.TextXAlignment.Left
	foot.TextColor3 = Cfg.Waystone.RuneColor
end

local travelEvent: RemoteEvent? = nil

local function fadeTravel()
	local gui = UiKit.screen("TravelFade", 50)
	gui.IgnoreGuiInset = true
	local black = Instance.new("Frame")
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundColor3 = Color3.fromRGB(10, 20, 30)
	black.BackgroundTransparency = 1
	black.Parent = gui
	TweenService:Create(black, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
	task.delay(0.55, function()
		TweenService:Create(black, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		task.delay(0.7, function()
			gui:Destroy()
		end)
	end)
end

local function showWaystones(hereId: string, anchor: Vector3)
	local found = set("DiscPlaces")
	local secrets = set("DiscSecrets")
	local rows = #Cfg.Places
	local frame = newCard("Waystones", 120 + rows * 54, anchor)
	for i, place in Cfg.Places do
		local unlocked = found[place.Id] == true
		local here = place.Id == hereId
		local row = Instance.new("TextButton")
		row.AutoButtonColor = unlocked and not here
		row.Size = UDim2.new(1, -32, 0, 46)
		row.Position = UDim2.fromOffset(16, 50 + (i - 1) * 54)
		row.BackgroundColor3 = if here
			then Color3.fromRGB(40, 70, 90)
			elseif unlocked then Color3.fromRGB(70, 50, 32)
			else Theme.RowColor
		row.Text = ""
		UiKit.corner(row, 8)
		row.Parent = frame
		local name = UiKit.label(row, if unlocked then place.Name else "???", 19)
		name.Size = UDim2.new(0.6, -8, 1, 0)
		name.Position = UDim2.fromOffset(12, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = if unlocked then Theme.TextColor else Theme.MutedText
		local tag = UiKit.label(
			row,
			if here then "You are here" elseif unlocked then REGION_NAMES[place.Region] else "Not found yet",
			14,
			Theme.BodyFont
		)
		tag.Size = UDim2.new(0.4, -12, 1, 0)
		tag.Position = UDim2.fromScale(0.6, 0)
		tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.TextColor3 = if here then Cfg.Waystone.RuneColor else Theme.MutedText
		if unlocked and not here then
			row.Activated:Connect(function()
				closeCard()
				if not travelEvent then
					travelEvent = Net.getEvent("WaystoneTravel")
				end
				fadeTravel()
				task.delay(0.25, function()
					(travelEvent :: RemoteEvent):FireServer(place.Id)
				end)
			end)
		end
	end
	-- progress + a hint for the next secret: a reason to keep exploring
	local nextHint = "Every secret found. Legend!"
	for _, secret in Cfg.Secrets do
		if not secrets[secret.Id] then
			nextHint = `Rumour: {secret.Hint}`
			break
		end
	end
	local stats = UiKit.label(
		frame,
		`Secrets {count(secrets)}/{#Cfg.Secrets}   ·   Lore {count(set("DiscLore"))}/{#Cfg.Lore}`,
		15,
		Theme.BodyFont
	)
	stats.Position = UDim2.new(0, 16, 1, -64)
	stats.Size = UDim2.new(1, -32, 0, 20)
	stats.TextXAlignment = Enum.TextXAlignment.Left
	stats.TextColor3 = Theme.Gold
	local hint = UiKit.label(frame, nextHint, 14, Theme.BodyFont)
	hint.Position = UDim2.new(0, 16, 1, -42)
	hint.Size = UDim2.new(1, -32, 0, 34)
	hint.TextWrapped = true
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextColor3 = Theme.Parchment
end

-- ── start ──────────────────────────────────────────────────────────────

function WorldDiscoveryUi.start()
	local known: { [string]: boolean }? = nil
	local function onPlaces()
		local now = set("DiscPlaces")
		if known then
			for _, place in Cfg.Places do
				if now[place.Id] and not (known :: { [string]: boolean })[place.Id] then
					showDiscovered(place.Name)
				end
			end
		end
		if localPlayer:GetAttribute("DiscPlaces") ~= nil then
			known = now -- the first value is the saved state: no banner for old finds
		end
		refreshPillars()
	end
	localPlayer:GetAttributeChangedSignal("DiscPlaces"):Connect(onPlaces)
	onPlaces()
	-- a newly opened secret: the treasure juice (old finds from the save get none)
	local opened: { [string]: boolean }? = if localPlayer:GetAttribute("DiscSecrets") ~= nil
		then set("DiscSecrets")
		else nil
	localPlayer:GetAttributeChangedSignal("DiscSecrets"):Connect(function()
		local now = set("DiscSecrets")
		local before = opened
		opened = now
		refreshChests()
		if not before then
			return -- the first value is the saved state
		end
		local folder = workspace:FindFirstChild(Cfg.FolderName)
		if not folder then
			return
		end
		for _, secret in Cfg.Secrets do
			if now[secret.Id] and not before[secret.Id] then
				for _, chest in folder:GetChildren() do
					if chest:IsA("Model") and chest:GetAttribute("SecretId") == secret.Id then
						TreasureJuice.play(chest, secret.Name)
					end
				end
			end
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= localPlayer then
			return
		end
		local parent = prompt.Parent
		local anchor = if parent and parent:IsA("BasePart") then parent.Position else nil
		if not anchor then
			return
		end
		if prompt.Name == "LorePrompt" then
			local id = prompt:GetAttribute("LoreId")
			if type(id) == "string" then
				showLore(id, anchor)
			end
		elseif prompt.Name == "WaystonePrompt" then
			local id = prompt:GetAttribute("PlaceId")
			if type(id) == "string" then
				-- walking up to the stone attunes it on the server; give it a moment before listing
				task.delay(0.2, function()
					showWaystones(id, anchor)
				end)
			end
		end
	end)

	task.spawn(function()
		while true do
			refreshNear()
			task.wait(Near.Tick)
		end
	end)

	-- slow loop: chest states (night chest, caches refilling) and closing a card you walked away from
	task.spawn(function()
		while true do
			refreshChests()
			if cardAnchor then
				local character = localPlayer.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if not (root and root:IsA("BasePart")) or (root.Position - cardAnchor).Magnitude > 24 then
					closeCard()
				end
			end
			task.wait(1)
		end
	end)
end

return WorldDiscoveryUi

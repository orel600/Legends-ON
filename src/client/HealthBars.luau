--!strict
-- Placeholder health bars: an overhead bar on every combatant except yourself, and your own bar
-- at the bottom of the screen. Reads the server's Health / MaxHealth attributes only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local RunView = require(script.Parent.RunView)
local UiKit = require(script.Parent.UiKit)

local ClientConfig = CombatConfig.Client
local OwnLook = UiConfig.HealthBar -- your own bar: smooth fill, chip trail, colour by health left
local OverheadLook = UiConfig.OverheadHealthBar -- monsters / NPCs / other players: the same chip drain
local localPlayer = Players.LocalPlayer

local HealthBars = {}

-- Gauche 3 (Asta pass 4): bars adorned straight to a server monster part never showed in Studio
-- captures, while the "miss" text (a client Attachment in Terrain) always did. So each bar now hangs
-- on its own Terrain attachment that follows the anchor part every Heartbeat.
type OverheadEntry = {
	billboard: BillboardGui,
	holder: Attachment,
	anchor: BasePart?,
	reach: number, -- studs: past this from the camera the bar and tag are hidden anyway (no follow)
	connections: { RBXScriptConnection },
}

local overheadBars: { [Model]: OverheadEntry } = {}
local REACH_MARGIN = 40 -- studs past a bar's show distance where it still follows its model

-- How far from the camera a bar (and its tier tag) can show. MaxDistance 0 means "no limit".
local function reachOf(tagDistance: number): number
	local bar = ClientConfig.BarMaxDistance
	if bar <= 0 or tagDistance <= 0 then
		return math.huge
	end
	return math.max(bar, tagDistance) + REACH_MARGIN
end

-- The part a bar sits on: the character root, else the model's PrimaryPart, else any part.
local function titleShown(): boolean
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("TitleScreen") ~= nil
end

local function findAnchor(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
end

local function ratio(model: Model): (number, number, number)
	local health = model:GetAttribute(CombatConfig.HealthAttribute)
	local maxHealth = model:GetAttribute(CombatConfig.MaxHealthAttribute)
	local h = if type(health) == "number" then health else 0
	local m = if type(maxHealth) == "number" and maxHealth > 0 then maxHealth else 1
	return math.clamp(h / m, 0, 1), h, m
end

-- Builds a bar frame with a fill inside; returns (back, fill).
local function makeBar(parent: Instance): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = ClientConfig.BarBackColor
	back.BorderSizePixel = 0
	back.Parent = parent

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = ClientConfig.BarFillColor
	fill.BorderSizePixel = 0
	fill.Parent = back
	return back, fill
end

local function isOwnCharacter(model: Model): boolean
	return model == localPlayer.Character or Players:GetPlayerFromCharacter(model) == localPlayer
end

local function attachOverhead(instance: Instance)
	if not instance:IsA("Model") or overheadBars[instance] or isOwnCharacter(instance) then
		return
	end
	local model = instance :: Model
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	-- The bar exists even while the model's parts have not streamed in yet;
	-- it shows as soon as an anchor part arrives, and follows it if it streams out and back.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthBar"
	billboard.Size = UDim2.fromOffset(ClientConfig.BarWidth, ClientConfig.BarHeight + ClientConfig.StateLabelHeight)
	billboard.StudsOffset = Vector3.new(0, ClientConfig.BarOffsetY, 0)
	-- A model taller than its hit box (zone monsters, world boss) may carry its own bar height.
	local function placeBar()
		local ownOffset = model:GetAttribute("BarOffsetY")
		local y = if type(ownOffset) == "number" then ownOffset else ClientConfig.BarOffsetY
		billboard.StudsOffset = Vector3.new(0, y, 0)
	end
	placeBar()
	billboard.MaxDistance = ClientConfig.BarMaxDistance
	billboard.AlwaysOnTop = ClientConfig.OverheadAlwaysOnTop
	billboard.LightInfluence = 0
	local back, fill = makeBar(billboard)
	back.Size = UDim2.new(1, 0, 0, ClientConfig.BarHeight)
	-- Feel pass 5.12: the same delayed "chip" drain as your own bar. A hit snaps the fill down a
	-- little smoothly, the light chip behind it waits, then slides after (top RPG health bars).
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.Size = fill.Size
	chip.BackgroundColor3 = OverheadLook.ChipColor
	chip.BorderSizePixel = 0
	chip.ZIndex = fill.ZIndex
	chip.Parent = back
	fill.ZIndex += 1

	-- ActionState under the bar, only the player-facing ones (ClientConfig.StateLabelText): Guarding, Stunned, Downed...
	local stateLabel = Instance.new("TextLabel")
	stateLabel.Name = "State"
	stateLabel.BackgroundTransparency = 1
	stateLabel.Position = UDim2.fromOffset(0, ClientConfig.BarHeight)
	stateLabel.Size = UDim2.new(1, 0, 0, ClientConfig.StateLabelHeight)
	stateLabel.Font = Enum.Font.GothamBold
	stateLabel.TextScaled = true
	stateLabel.TextColor3 = Color3.new(1, 1, 1)
	stateLabel.TextStrokeTransparency = 0.4
	stateLabel.Parent = billboard
	local holder = Instance.new("Attachment")
	holder.Name = "HealthBarAnchor"
	holder.Parent = workspace.Terrain
	billboard.Adornee = holder
	billboard.Parent = holder

	-- Rarity tag (WildPackService, RarityConfig): "Rare Biter" / "♛ Epic Biter Leader" in the tier's
	-- colour, just above the bar. Shares the bar's attachment, so it costs no extra per-frame work.
	local tierTag: BillboardGui? = nil
	local function placeTier()
		local text = model:GetAttribute("TierName")
		if type(text) ~= "string" or text == "" then
			if tierTag then
				tierTag.Enabled = false
			end
			return
		end
		local tag = tierTag
		if not tag then
			local created = Instance.new("BillboardGui")
			created.Name = "TierTag"
			created.Size = UDim2.fromOffset(ClientConfig.TierTagWidth, ClientConfig.TierTagHeight)
			created.LightInfluence = 0
			created.AlwaysOnTop = ClientConfig.OverheadAlwaysOnTop
			local label = Instance.new("TextLabel")
			label.Name = "Text"
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBlack
			label.TextScaled = true
			label.TextStrokeTransparency = 0.15
			label.Parent = created
			created.Adornee = holder
			created.Parent = holder
			tierTag = created
			tag = created
		end
		local t = tag :: BillboardGui
		local label = t:FindFirstChild("Text") :: TextLabel
		label.Text = text
		local color = model:GetAttribute("TierColor")
		label.TextColor3 = if typeof(color) == "Color3" then color else Color3.new(1, 1, 1)
		local distance = model:GetAttribute("TierTagDistance")
		t.MaxDistance = if type(distance) == "number" then distance else ClientConfig.BarMaxDistance
		local entry = overheadBars[model]
		if entry then
			entry.reach = reachOf(t.MaxDistance)
		end
		local ownOffset = model:GetAttribute("BarOffsetY")
		local y = if type(ownOffset) == "number" then ownOffset else ClientConfig.BarOffsetY
		t.StudsOffset = Vector3.new(0, y + ClientConfig.TierTagGap, 0)
		t.Enabled = billboard.Enabled
	end
	placeTier()

	local entry: OverheadEntry = {
		billboard = billboard,
		holder = holder,
		anchor = nil,
		reach = reachOf(ClientConfig.BarMaxDistance),
		connections = {},
	}
	overheadBars[model] = entry
	if tierTag then
		entry.reach = reachOf(tierTag.MaxDistance)
	end

	local function refreshAnchor()
		-- no anchor (not streamed in yet) hides the bar
		local anchor = findAnchor(model)
		entry.anchor = anchor
		billboard.Enabled = anchor ~= nil and not titleShown()
		if tierTag then
			tierTag.Enabled = anchor ~= nil and type(model:GetAttribute("TierName")) == "string"
		end
		if anchor then
			holder.WorldPosition = anchor.Position
		end
	end
	local lastRatio = (ratio(model))
	fill.Size = UDim2.fromScale(lastRatio, 1)
	chip.Size = fill.Size
	local chipTween: Tween? = nil
	local function update()
		local r = (ratio(model))
		if r ~= lastRatio then
			if chipTween then
				chipTween:Cancel()
				chipTween = nil
			end
			-- Only a bar someone can see tweens (dozens of camp monsters stay cheap on phones).
			if billboard.Enabled and r < lastRatio then
				TweenService
					:Create(fill, TweenInfo.new(OverheadLook.FillTweenSeconds), { Size = UDim2.fromScale(r, 1) })
					:Play()
				local info = TweenInfo.new(
					OverheadLook.ChipTweenSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					0,
					false,
					OverheadLook.ChipDelaySeconds
				)
				local tween = TweenService:Create(chip, info, { Size = UDim2.fromScale(r, 1) })
				tween:Play()
				chipTween = tween
			else
				fill.Size = UDim2.fromScale(r, 1)
				chip.Size = fill.Size
			end
			lastRatio = r
		end
		local state = model:GetAttribute(CombatConfig.ActionStateAttribute)
		stateLabel.Text = if type(state) == "string" then ClientConfig.StateLabelText[state] or "" else ""
	end
	refreshAnchor()
	update()
	local connections = entry.connections
	table.insert(connections, model.ChildAdded:Connect(refreshAnchor))
	table.insert(connections, model.ChildRemoved:Connect(refreshAnchor))
	table.insert(connections, model:GetPropertyChangedSignal("PrimaryPart"):Connect(refreshAnchor))
	table.insert(connections, model:GetAttributeChangedSignal(CombatConfig.HealthAttribute):Connect(update))
	table.insert(connections, model:GetAttributeChangedSignal(CombatConfig.MaxHealthAttribute):Connect(update))
	table.insert(connections, model:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(update))
	table.insert(connections, model:GetAttributeChangedSignal("BarOffsetY"):Connect(placeBar))
	table.insert(connections, model:GetAttributeChangedSignal("BarOffsetY"):Connect(placeTier))
	table.insert(connections, model:GetAttributeChangedSignal("TierName"):Connect(placeTier))
	table.insert(connections, model:GetAttributeChangedSignal("TierColor"):Connect(placeTier))
end

local function detachOverhead(instance: Instance)
	if instance:IsA("Model") then
		local entry = overheadBars[instance]
		if entry then
			for _, connection in entry.connections do
				connection:Disconnect()
			end
			entry.holder:Destroy() -- the bar is inside it
			overheadBars[instance] = nil
		end
	end
end

-- Green above MidRatio, yellow down to LowRatio, red below.
local function healthColor(r: number): Color3
	if r > OwnLook.MidRatio then
		return OwnLook.HighColor
	elseif r > OwnLook.LowRatio then
		return OwnLook.MidColor
	end
	return OwnLook.LowColor
end

local function buildScreenBar(): (Frame, TextLabel, Frame)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "OwnHealth"
	screenGui.ResetOnSpawn = false
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	local bottom = if UiKit.compact()
		then ClientConfig.CompactScreenBarBottomOffset
		else ClientConfig.ScreenBarBottomOffset
	holder.Position = UDim2.new(0.5, 0, 1, -bottom)
	local width = if UiKit.compact() then ClientConfig.CompactScreenBarWidth else ClientConfig.ScreenBarWidth
	holder.Size = UDim2.fromOffset(width, ClientConfig.ScreenBarHeight)
	holder.BackgroundTransparency = 1
	holder.Parent = screenGui
	local back, fill = makeBar(holder)
	back.ClipsDescendants = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = back
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.6
	stroke.Thickness = 2
	stroke.Parent = back
	-- The chip trail sits behind the fill and slides down after a hit.
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.Size = UDim2.fromScale(1, 1)
	chip.BackgroundColor3 = OwnLook.ChipColor
	chip.BorderSizePixel = 0
	chip.Parent = back
	fill.ZIndex = 2

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.ZIndex = 3
	label.Parent = holder

	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	return fill, label, chip
end

function HealthBars.start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	-- Asta 6 (phone test 2.12): town NPCs' green bars showed through the title screen next to PLAY.
	-- While the title is up, overhead bars are off; they come back with it gone.
	local titleHidden = false
	RunService.Heartbeat:Connect(function()
		local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		local title = playerGui ~= nil and playerGui:FindFirstChild("TitleScreen") ~= nil
		if title ~= titleHidden then
			titleHidden = title
			for _, entry in overheadBars do
				entry.billboard.Enabled = not title and entry.anchor ~= nil
			end
		end
		-- Lucky 3: bars far past their show distance are hidden by Roblox anyway, so they don't follow
		-- (the margin lets a bar catch up before it can show again).
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else nil
		for _, entry in overheadBars do
			local anchor = entry.anchor
			if anchor and anchor.Parent then
				local at = anchor.Position
				-- (the parked spot counts too: a bar must never show where its model no longer is)
				local holder = entry.holder
				if
					not eye
					or (at - eye).Magnitude < entry.reach
					or (holder.WorldPosition - eye).Magnitude < entry.reach
				then
					holder.WorldPosition = at
				end
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(attachOverhead)
	CollectionService:GetInstanceRemovedSignal(CombatConfig.Tag):Connect(detachOverhead)
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		attachOverhead(instance)
	end

	-- Asta 3.12: "DOWNED", then "HP 0 / 125" for 9 s with nothing said. Now it counts down: the
	-- bleedout (DownedService's DownedEndsAt), then, out in the world, the wake-up at the waystone.
	local diedAt: number? = nil
	local function downText(character: Model, health: number): string?
		if type(character:GetAttribute(CombatConfig.MaxHealthAttribute)) ~= "number" then
			return nil -- no health given yet (a fresh character), not a death
		end
		local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
		if state == "Downed" then
			local ends = character:GetAttribute("DownedEndsAt")
			local left = if type(ends) == "number" then math.ceil(ends - workspace:GetServerTimeNow()) else 0
			return if left > 0 and not RunView.inRun() then `DOWNED  {left}` else "DOWNED"
		end
		if health > 0 or RunView.inRun() then -- in a run the waves decide when you're back
			diedAt = nil
			return nil
		end
		diedAt = diedAt or os.clock()
		local left =
			math.ceil(Players.RespawnTime + CombatConfig.RespawnLoadSeconds - (os.clock() - (diedAt :: number)))
		return if left > 0 then `You fell. Waking at the waystone in {left}` else "Waking at the waystone..."
	end
	local fill, label, chip = buildScreenBar()
	local connections: { RBXScriptConnection } = {}
	local chipTween: Tween? = nil
	local function bind(character: Model)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		detachOverhead(character) -- in case the tag arrived before Character was set
		local lastRatio = (ratio(character))
		fill.Size = UDim2.fromScale(lastRatio, 1)
		chip.Size = fill.Size
		local function update()
			local r, h, m = ratio(character)
			-- Gauche: no bar ("HP 0 / 1") until the server gave this character its health.
			local barHolder = label.Parent :: Frame
			barHolder.Visible = type(character:GetAttribute(CombatConfig.MaxHealthAttribute)) == "number"
			fill.BackgroundColor3 = healthColor(r)
			TweenService:Create(fill, TweenInfo.new(OwnLook.FillTweenSeconds), { Size = UDim2.fromScale(r, 1) }):Play()
			if chipTween then
				chipTween:Cancel()
			end
			if r < lastRatio then
				local info = TweenInfo.new(
					OwnLook.ChipTweenSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					0,
					false,
					OwnLook.ChipDelaySeconds
				)
				local tween = TweenService:Create(chip, info, { Size = UDim2.fromScale(r, 1) })
				tween:Play()
				chipTween = tween
			else
				chip.Size = UDim2.fromScale(r, 1)
			end
			lastRatio = r
			local arrows = localPlayer:GetAttribute("Arrows")
			local down = downText(character, h)
			if down then
				label.Text = down
				return
			end
			label.Text = if type(arrows) == "number"
				then `HP {math.ceil(h)} / {math.ceil(m)}   Arrows {arrows}`
				else `HP {math.ceil(h)} / {math.ceil(m)}`
		end
		update()
		diedAt = nil
		local nextTick = 0
		table.insert(
			connections,
			RunService.Heartbeat:Connect(function()
				if
					os.clock() >= nextTick
					and (diedAt or character:GetAttribute(CombatConfig.ActionStateAttribute) == "Downed")
				then
					nextTick = os.clock() + 0.25
					update()
				end
			end)
		)
		table.insert(connections, character:GetAttributeChangedSignal(CombatConfig.HealthAttribute):Connect(update))
		table.insert(connections, character:GetAttributeChangedSignal(CombatConfig.MaxHealthAttribute):Connect(update))
		table.insert(connections, localPlayer:GetAttributeChangedSignal("Arrows"):Connect(update))
		table.insert(
			connections,
			character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(update)
		)
	end
	localPlayer.CharacterAdded:Connect(bind)
	if localPlayer.Character then
		bind(localPlayer.Character)
	end
end

return HealthBars

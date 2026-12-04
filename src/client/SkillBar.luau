--!strict
-- The two skill buttons' cooldowns (Gauche 4; replaces Gauche 3's single weapon-skill card).
--   * Phone: a dark fill + seconds on the TouchCombat Skill1 / Skill2 buttons.
--   * PC / gamepad: two small cards bottom-right: key, icon + name, cooldown.
--   * A Death Mark reset ("ClassReset") flashes the button gold.
-- What sits on each button: player attributes SkillSlot1/2 (server) via SkillSlots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local Net = require(ReplicatedStorage.Shared.Net)

local localPlayer = Players.LocalPlayer

local SkillBar = {}

local function slotInfo(slot: number): SkillSlots.SlotInfo?
	local info = SkillSlots.info(
		localPlayer:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. slot),
		localPlayer:GetAttribute("Gear_Weapon")
	)
	if not info then
		return nil
	end
	if not info.IsWeapon then
		local character = localPlayer.Character
		if not character or not SkillSlots.classSkillsHere(character:GetPivot().Position) then
			return nil -- class skills rest inside the arena
		end
	end
	return info
end

local function remaining(info: SkillSlots.SlotInfo): number
	local character = localPlayer.Character
	local readyAt = if character
		then character:GetAttribute(CombatConfig.CooldownAttributePrefix .. info.ActionId)
		else nil
	return if type(readyAt) == "number" then math.max(0, readyAt - workspace:GetServerTimeNow()) else 0
end

local function makeCooldownOverlay(parent: GuiObject): (Frame, TextLabel)
	local shade = Instance.new("Frame")
	shade.Name = "SkillCooldown"
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.ZIndex = parent.ZIndex + 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shade
	shade.Parent = parent
	local seconds = Instance.new("TextLabel")
	seconds.Name = "SkillSeconds"
	seconds.BackgroundTransparency = 1
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.Font = Enum.Font.GothamBlack
	seconds.TextScaled = true
	seconds.TextColor3 = Color3.new(1, 1, 1)
	seconds.TextStrokeTransparency = 0.4
	seconds.ZIndex = shade.ZIndex + 1
	seconds.Text = ""
	seconds.Parent = parent
	return shade, seconds
end

type Card = { frame: Frame, key: TextLabel, name: TextLabel, stroke: UIStroke, shade: Frame, seconds: TextLabel }

local function makeCard(gui: ScreenGui, slot: number): Card
	local c = Instance.new("Frame")
	c.Name = `Slot{slot}`
	c.AnchorPoint = Vector2.new(1, 1)
	c.Position = UDim2.new(1, -16, 1, -16 - (ClassSkillConfig.Slots - slot) * 50)
	c.Size = UDim2.fromOffset(200, 44)
	c.BackgroundColor3 = Color3.fromRGB(26, 22, 30)
	c.BackgroundTransparency = 0.2
	c.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = c
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = c
	local key = Instance.new("TextLabel")
	key.Name = "SkillKey"
	key.Position = UDim2.fromOffset(6, 6)
	key.Size = UDim2.fromOffset(32, 32)
	key.Font = Enum.Font.GothamBlack
	key.TextScaled = true
	key.TextColor3 = Color3.new(1, 1, 1)
	local keyCode = ClassSkillConfig.Keys[slot]
	key.Text = if keyCode then keyCode.Name else tostring(slot)
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 8)
	keyCorner.Parent = key
	key.Parent = c
	local name = Instance.new("TextLabel")
	name.Name = "SkillName"
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(46, 0)
	name.Size = UDim2.new(1, -52, 1, 0)
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Parent = c
	c.Parent = gui
	local shade, seconds = makeCooldownOverlay(key)
	return { frame = c, key = key, name = name, stroke = stroke, shade = shade, seconds = seconds }
end

local function flash(target: GuiObject)
	local glow = Instance.new("Frame")
	glow.BackgroundColor3 = Color3.fromRGB(255, 225, 120)
	glow.BackgroundTransparency = 0.2
	glow.Size = UDim2.fromScale(1, 1)
	glow.ZIndex = target.ZIndex + 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = glow
	glow.Parent = target
	TweenService:Create(glow, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	task.delay(0.55, function()
		glow:Destroy()
	end)
end

function SkillBar.start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local cards: { Card } = {}
	-- Everyone except phone-only players (they see the cooldown on the buttons themselves).
	-- Zora 2: touch screens never (Asta Part B: the card lay across the Attack button when a phone or
	-- the Studio phone view also reported a keyboard)
	if not UserInputService.TouchEnabled then
		local gui = Instance.new("ScreenGui")
		gui.Name = "SkillBarHud" -- UiConfig.Hud.HideWhileModal
		gui.ResetOnSpawn = false
		gui.Parent = playerGui
		for slot = 1, ClassSkillConfig.Slots do
			cards[slot] = makeCard(gui, slot)
		end
	end

	type TouchSlot = { button: TextButton, shade: Frame, seconds: TextLabel }
	local touch: { [number]: TouchSlot } = {}
	local function touchSlot(slot: number): TouchSlot?
		local found = playerGui:FindFirstChild("TouchCombat")
		local button = if found then found:FindFirstChild(`Skill{slot}`, true) else nil
		-- A painted button: the shade covers the whole medallion (its Face), not the padded centre
		-- (Asta 3 on #229: a 34 px shade on a 53 px medallion left a bright ring).
		local face = if button and button:GetAttribute("Painted") then button:FindFirstChild("Face") else nil
		local host: Instance? = face or button
		local entry = touch[slot]
		if entry and entry.button.Parent and entry.shade.Parent == host then
			return entry
		end
		if entry then
			entry.shade:Destroy()
			entry.seconds:Destroy()
			touch[slot] = nil
		end
		if button and button:IsA("TextButton") and host and host:IsA("GuiObject") then
			local shade, seconds = makeCooldownOverlay(host)
			local made = { button = button, shade = shade, seconds = seconds }
			touch[slot] = made
			return made
		end
		return nil
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		for slot = 1, ClassSkillConfig.Slots do
			local info = slotInfo(slot)
			local card = cards[slot]
			if card then
				card.frame.Visible = info ~= nil
				if info then
					card.name.Text = `{info.Icon} {info.DisplayName}`
					card.name.TextColor3 = info.Color:Lerp(Color3.new(1, 1, 1), 0.45)
					card.stroke.Color = info.Color
					card.key.BackgroundColor3 = info.Color
				end
			end
			local entry = touchSlot(slot)
			if info then
				local left = remaining(info)
				local fraction = math.clamp(left / math.max(info.Cooldown, 0.01), 0, 1)
				local text = if left > 0 then tostring(math.ceil(left)) else ""
				if card then
					card.shade.Size = UDim2.fromScale(1, fraction)
					card.seconds.Text = text
				end
				if entry then
					entry.shade.Size = UDim2.fromScale(1, fraction)
					entry.seconds.Text = text
				end
			end
		end
	end)

	-- Death Mark kill: the button flashes (its cooldown just reset).
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "SkillFx" or type(payload) ~= "table" or payload.kind ~= "ClassReset" then
			return
		end
		if payload.player ~= localPlayer then
			return
		end
		for slot = 1, ClassSkillConfig.Slots do
			if localPlayer:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. slot) == "ClassAssassinReaper" then
				local card = cards[slot]
				if card then
					flash(card.key)
				end
				local entry = touchSlot(slot)
				if entry then
					flash(entry.button)
				end
			end
		end
	end)
end

return SkillBar

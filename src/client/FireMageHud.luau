--!strict
-- Fire Mage HUD (Orel 12-11; ui-designer UI sheet "Embers in gold", creative-work/fire-mage/ui/UI_SHEET.md).
-- Local player only, only while the Fire kit is the Mage kit and the hero is the Mage:
--   * The heat seam: a charge meter for the held casts (Volcanic Eruption, Solar Cataclysm), centred 18 % below
--     the middle of the screen. A tick marks Eruption's minimum hold; Solar is ready when the seam is full. At full
--     the seam squashes once (1.08) and flashes gold.
--   * PC / gamepad: a row of four painted medallions (Basic, Charge, Special, Escape) with their key, left of the
--     skill cards; each drains dark while cooling down, shows the seconds, and flashes gold when ready.
--   * Phone: the same drain, seconds and ready flash on the TouchCombat Charge / Special / Escape buttons.
-- Presentation only: reads attributes the server already sets (cooldowns, ActionState, ChargeAction).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local IconConfig = require(ReplicatedStorage.Shared.Config.IconConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)

local localPlayer = Players.LocalPlayer

local FireMageHud = {}

-- ---------------------------------------------------------------- numbers (design px; the theme's colours)
local GOLD = Color3.fromRGB(230, 184, 92) -- the medallion rim: ready, a key
local EMBER = Color3.fromRGB(255, 132, 46) -- heat building
local WHITE_HOT = Color3.fromRGB(255, 240, 214) -- full heat
local SLAB = Color3.fromRGB(28, 22, 20) -- basalt behind everything
local SEAM = Vector2.new(220, 12)
local SEAM_Y = 0.68 -- 18 % below the middle
local MEDALLION = 56
local ROW_GAP = 8
local READY_FLASH = 0.35
local FULL_SQUASH = 1.08

local SLOTS: { { intent: string, key: Enum.KeyCode } } = {
	{ intent = "Basic", key = CombatConfig.Client.KitKeys.Basic },
	{ intent = "Charge", key = CombatConfig.Client.KitKeys.Charge },
	{ intent = "Special", key = CombatConfig.Client.KitKeys.Special },
	{ intent = "Escape", key = CombatConfig.Client.KitKeys.Escape },
}
-- the held casts: their charge's minimum hold as a fraction of the full hold (the tick), and the name
local HELD: { [string]: { name: string } } = {
	MageEruption = { name = "Volcanic Eruption" },
	MageSolar = { name = "Solar Cataclysm" },
}

local function reducedMotion(): boolean
	local ok, on = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and on == true
end

local function kit(): any
	local character = localPlayer.Character
	if not character or character:GetAttribute("Kit") ~= "Mage" then
		return nil
	end
	local k: any = Kits.get("Mage")
	if k == nil or k.Icons == nil then
		return nil -- the Classic kit: nothing of this HUD
	end
	return k
end

local function cooldownLeft(actionId: string): (number, number)
	local character = localPlayer.Character
	local action = Actions.get(actionId)
	local readyAt = if character then character:GetAttribute(CombatConfig.CooldownAttributePrefix .. actionId) else nil
	local total = if action and action.Cooldown then action.Cooldown else 0
	local left = if type(readyAt) == "number" then math.max(0, readyAt - workspace:GetServerTimeNow()) else 0
	return left, total
end

local function corner(parent: Instance, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if scale then UDim.new(scale, 0) else UDim.new(0.5, 0)
	c.Parent = parent
end

local function flash(target: GuiObject)
	local glow = Instance.new("Frame")
	glow.Name = "ReadyFlash"
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = 0.15
	glow.Size = UDim2.fromScale(1, 1)
	glow.ZIndex = target.ZIndex + 4
	corner(glow)
	glow.Parent = target
	TweenService:Create(glow, TweenInfo.new(READY_FLASH), { BackgroundTransparency = 1 }):Play()
	task.delay(READY_FLASH + 0.05, function()
		glow:Destroy()
	end)
end

-- a dark drain from the top (fraction = time left), the seconds over it
type Drain = { shade: Frame, seconds: TextLabel, wasCooling: boolean }
local function makeDrain(host: GuiObject): Drain
	local shade = Instance.new("Frame")
	shade.Name = "FireCooldown"
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.38
	shade.BorderSizePixel = 0
	shade.ZIndex = host.ZIndex + 1
	corner(shade)
	shade.Parent = host
	local seconds = Instance.new("TextLabel")
	seconds.Name = "FireSeconds"
	seconds.BackgroundTransparency = 1
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.Font = Enum.Font.GothamBlack
	seconds.TextScaled = true
	seconds.TextColor3 = WHITE_HOT
	seconds.TextStrokeTransparency = 0.35
	seconds.ZIndex = shade.ZIndex + 1
	seconds.Text = ""
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.24, 0), UDim.new(0.24, 0)
	pad.Parent = seconds
	seconds.Parent = host
	return { shade = shade, seconds = seconds, wasCooling = false }
end

local function setDrain(d: Drain, left: number, total: number, flashOn: GuiObject)
	local cooling = left > 0.05
	d.shade.Size = UDim2.fromScale(1, if cooling then math.clamp(left / math.max(total, 0.01), 0, 1) else 0)
	d.seconds.Text = if cooling then tostring(math.ceil(left)) else ""
	if d.wasCooling and not cooling then
		flash(flashOn)
	end
	d.wasCooling = cooling
end

-- ---------------------------------------------------------------- PC: the medallion row
type Medallion = { frame: Frame, icon: ImageLabel, glyph: TextLabel, drain: Drain, face: string? }
local function makeMedallion(parent: Frame, index: number, key: Enum.KeyCode): Medallion
	local m = Instance.new("Frame")
	m.Name = `Fire{index}`
	m.LayoutOrder = index
	m.Size = UDim2.fromOffset(MEDALLION, MEDALLION)
	m.BackgroundTransparency = 1
	m.Parent = parent
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(1, 1)
	icon.ZIndex = 2
	icon.Parent = m
	local glyph = Instance.new("TextLabel") -- the emoji, while the sheet is loading or refused
	glyph.Name = "Glyph"
	glyph.BackgroundColor3 = SLAB
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.TextScaled = true
	glyph.ZIndex = 2
	corner(glyph)
	glyph.Parent = m
	local chip = Instance.new("TextLabel")
	chip.Name = "Key"
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.new(0.5, 0, 1, -2)
	chip.Size = UDim2.fromOffset(22, 18)
	chip.BackgroundColor3 = SLAB
	chip.Font = Enum.Font.GothamBlack
	chip.TextScaled = true
	chip.TextColor3 = GOLD
	chip.Text = key.Name
	chip.ZIndex = 8
	corner(chip, 0.3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 1
	stroke.Parent = chip
	chip.Parent = m
	return { frame = m, icon = icon, glyph = glyph, drain = makeDrain(icon) }
end

local function showFace(m: Medallion, key: string)
	if m.face == key then
		return
	end
	m.face = key
	local painted = IconConfig.apply(m.icon, key)
	m.icon.Visible = painted
	m.glyph.Visible = not painted
	m.glyph.Text = key
end

-- ---------------------------------------------------------------- the heat seam (charge meter)
type Seam = { gui: ScreenGui, frame: Frame, fill: Frame, tick: Frame, name: TextLabel, scale: UIScale }
local function makeSeam(playerGui: Instance): Seam
	local gui = Instance.new("ScreenGui")
	gui.Name = "FireMageSeam"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = playerGui
	local f = Instance.new("Frame")
	f.Name = "Seam"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, SEAM_Y)
	f.Size = UDim2.fromOffset(SEAM.X, SEAM.Y)
	f.BackgroundColor3 = SLAB
	f.BackgroundTransparency = 0.1
	corner(f)
	local rim = Instance.new("UIStroke")
	rim.Color = GOLD
	rim.Thickness = 1.5
	rim.Parent = f
	local scale = Instance.new("UIScale")
	scale.Parent = f
	f.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Heat"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	corner(fill)
	local grad = Instance.new("UIGradient") -- the seam glows hotter toward its leading edge
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 40, 18)),
		ColorSequenceKeypoint.new(0.7, EMBER),
		ColorSequenceKeypoint.new(1, WHITE_HOT),
	})
	grad.Parent = fill
	fill.Parent = f
	local tick = Instance.new("Frame")
	tick.Name = "MinTick"
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Position = UDim2.fromScale(0.33, 0.5)
	tick.Size = UDim2.new(0, 2, 1, 6)
	tick.BackgroundColor3 = GOLD
	tick.BorderSizePixel = 0
	tick.ZIndex = 3
	tick.Parent = f
	local name = Instance.new("TextLabel")
	name.Name = "Spell"
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.new(0.5, 0, 0, -4)
	name.Size = UDim2.fromOffset(SEAM.X, 18)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextColor3 = GOLD
	name.TextStrokeTransparency = 0.5
	name.Parent = f
	return { gui = gui, frame = f, fill = fill, tick = tick, name = name, scale = scale }
end

function FireMageHud.start()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local seam = makeSeam(playerGui)

	local row: Frame? = nil
	local medallions: { Medallion } = {}
	if not UserInputService.TouchEnabled then
		local gui = Instance.new("ScreenGui")
		gui.Name = "FireMageRow" -- sits left of SkillBarHud's cards (200 px wide, 16 px in)
		gui.ResetOnSpawn = false
		gui.Parent = playerGui
		local r = Instance.new("Frame")
		r.Name = "Row"
		r.AnchorPoint = Vector2.new(1, 1)
		r.Position = UDim2.new(1, -232, 1, -16)
		r.Size = UDim2.fromOffset(4 * MEDALLION + 3 * ROW_GAP, MEDALLION + 10)
		r.BackgroundTransparency = 1
		r.Visible = false
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, ROW_GAP)
		layout.Parent = r
		r.Parent = gui
		row = r
		for i, s in SLOTS do
			medallions[i] = makeMedallion(r, i, s.key)
		end
	end

	-- phone: the drain on the touch buttons themselves
	local touch: { [string]: { host: GuiObject, drain: Drain } } = {}
	local function touchDrain(intent: string): Drain?
		local found = playerGui:FindFirstChild("TouchCombat")
		local button = if found then found:FindFirstChild(intent, true) else nil
		local face = if button and button:GetAttribute("Painted") then button:FindFirstChild("Face") else nil
		local host = face or button
		local entry = touch[intent]
		if entry and entry.host == host and entry.drain.shade.Parent == host then
			return entry.drain
		end
		if entry then
			entry.drain.shade:Destroy()
			entry.drain.seconds:Destroy()
			touch[intent] = nil
		end
		if host and host:IsA("GuiObject") then
			local d = makeDrain(host)
			touch[intent] = { host = host, drain = d }
			return d
		end
		return nil
	end

	-- the charge: from the server's own attributes, timed here from the moment Charging starts
	local chargeStart = 0
	local chargeId: string? = nil
	local wasFull = false
	local function onState()
		local character = localPlayer.Character
		local state = if character then character:GetAttribute(CombatConfig.ActionStateAttribute) else nil
		local actionId = if character then character:GetAttribute(CombatConfig.ChargeActionAttribute) else nil
		if state == "Charging" and type(actionId) == "string" and HELD[actionId] and kit() then
			if chargeId ~= actionId then
				chargeId = actionId
				chargeStart = os.clock()
				wasFull = false
			end
		else
			chargeId = nil
		end
	end
	local stateConn: RBXScriptConnection? = nil
	local function watch(character: Model)
		if stateConn then
			stateConn:Disconnect()
		end
		stateConn = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(onState)
		onState()
	end
	if localPlayer.Character then
		watch(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watch)

	RunService.RenderStepped:Connect(function()
		local k = kit()
		-- the seam
		local action = if chargeId then Actions.get(chargeId) else nil
		local charge = if action then action.Charge else nil
		seam.gui.Enabled = k ~= nil and charge ~= nil
		if k and charge and chargeId then
			local x = math.clamp((os.clock() - chargeStart) / math.max(charge.MaxSeconds, 0.01), 0, 1)
			seam.fill.Size = UDim2.fromScale(x, 1)
			seam.name.Text = HELD[chargeId].name
			local min = charge.MinSeconds / math.max(charge.MaxSeconds, 0.01)
			seam.tick.Visible = min > 0.02 and min < 0.98
			seam.tick.Position = UDim2.fromScale(min, 0.5)
			if x >= 1 and not wasFull then
				wasFull = true
				flash(seam.frame)
				if not reducedMotion() then
					seam.scale.Scale = FULL_SQUASH
					TweenService:Create(seam.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				end
			end
		end
		-- the medallions and the touch buttons
		if row then
			row.Visible = k ~= nil
		end
		if not k then
			return
		end
		local holdingSolar = chargeId == "MageSolar"
		for i, s in SLOTS do
			local intent = s.intent
			local actionId = k.Bindings[intent]
			local faceKey = k.Icons[intent]
			if intent == "Special" and holdingSolar then
				actionId, faceKey = k.Bindings.SpecialHold, k.Icons.SpecialHold
			end
			local left, total = 0, 0
			if actionId then
				left, total = cooldownLeft(actionId)
			end
			-- the Special medallion also shows Solar's cooldown when Solar is the longer one left
			if intent == "Special" and not holdingSolar and k.Bindings.SpecialHold then
				local sl, st = cooldownLeft(k.Bindings.SpecialHold)
				if sl > left then
					left, total = sl, st
				end
			end
			local m = medallions[i]
			if m then
				m.frame.Visible = actionId ~= nil
				if faceKey then
					showFace(m, faceKey)
				end
				setDrain(m.drain, left, total, m.frame)
			end
			if intent ~= "Basic" and UserInputService.TouchEnabled then
				local d = touchDrain(intent)
				if d then
					setDrain(d, left, total, d.shade.Parent :: GuiObject)
				end
			end
		end
	end)
end

return FireMageHud

--!strict
-- "Not ready" feedback for specials and skills (Nir 2.12: pressing the special on cooldown just raised
-- the staff, with no sign it was on cooldown). Client only, purely visual:
--   * the phone Special button gets the same dark sweep + seconds the skill buttons have
--   * a press while on cooldown: the button shakes red and "<Name> ready in Ns" shows above the hero
-- Cooldowns are the server's replicated attributes (CombatConfig.CooldownAttributePrefix .. actionId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)

local ReadyFeedback = {}

local LEEWAY_SECONDS = 0.3 -- a press this close to ready still goes through (the input buffer)
local SHOW_SECONDS = 0.9
local THROTTLE_SECONDS = 0.35
local RED = Color3.fromRGB(255, 90, 80)

local localPlayer = Players.LocalPlayer

-- Seconds until `actionId` is ready again (0 = ready).
function ReadyFeedback.remaining(actionId: string): number
	local character = localPlayer.Character
	local readyAt = if character then character:GetAttribute(CombatConfig.CooldownAttributePrefix .. actionId) else nil
	return if type(readyAt) == "number" then math.max(0, readyAt - workspace:GetServerTimeNow()) else 0
end

-- True when a press of `actionId` should be refused here (on cooldown beyond the buffer leeway).
function ReadyFeedback.blocked(actionId: string): boolean
	return ReadyFeedback.remaining(actionId) > LEEWAY_SECONDS
end

local function touchButton(intent: string): GuiObject?
	local gui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local touch = if gui then gui:FindFirstChild("TouchCombat") else nil
	local button = if touch then touch:FindFirstChild(intent, true) else nil
	return if button and button:IsA("GuiObject") then button else nil
end

local label: TextLabel? = nil
local lastShown = 0

local function textLabel(): TextLabel?
	if label and label.Parent then
		return label
	end
	local gui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "ReadyFeedback"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 5
	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.36) -- above the hero (third person camera)
	text.Size = UDim2.fromScale(0.5, 0.05)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = RED
	text.TextStrokeTransparency = 0.3
	text.TextTransparency = 1
	text.TextStrokeColor3 = Color3.new(0, 0, 0)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 28
	cap.Parent = text
	text.Parent = screen
	screen.Parent = gui
	label = text
	return text
end

-- A refused press: shake the button and say how long is left.
function ReadyFeedback.notReady(actionId: string, intent: string?)
	local now = os.clock()
	if now - lastShown < THROTTLE_SECONDS then
		return
	end
	lastShown = now
	local action = Actions.get(actionId)
	local name = if action then action.DisplayName else "Skill"
	local left = math.ceil(ReadyFeedback.remaining(actionId))
	local text = textLabel()
	if text then
		text.Text = `{name} ready in {left}s`
		text.TextTransparency = 0
		text.TextStrokeTransparency = 0.3
		text.Position = UDim2.fromScale(0.5, 0.38)
		TweenService:Create(text, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.36),
		}):Play()
		task.delay(SHOW_SECONDS, function()
			if lastShown == now and text.Parent then
				TweenService:Create(text, TweenInfo.new(0.3), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
	local button = if intent then touchButton(intent) else nil
	if button then
		local stroke = button:FindFirstChildOfClass("UIStroke")
		local strokeColor = if stroke then stroke.Color else nil
		if stroke then
			stroke.Color = RED
		end
		task.spawn(function()
			for _, angle in { -10, 10, -7, 7, -3, 0 } do
				button.Rotation = angle
				task.wait(0.035)
			end
			if stroke and strokeColor then
				stroke.Color = strokeColor
			end
		end)
	end
end

-- The phone Special and 💥 heavy buttons' cooldown sweeps (the skill buttons have theirs in SkillBar).
type Overlay = { button: GuiObject, shade: Frame, seconds: TextLabel }
local overlays: { [string]: Overlay } = {}

local function overlayFor(intent: string): Overlay?
	local existing = overlays[intent]
	if existing and existing.button.Parent then
		return existing
	end
	local button = touchButton(intent)
	if not button then
		return nil
	end
	local shade = Instance.new("Frame")
	shade.Name = `{intent}Cooldown`
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.ZIndex = button.ZIndex + 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = shade
	shade.Parent = button
	local seconds = Instance.new("TextLabel")
	seconds.Name = `{intent}Seconds`
	seconds.BackgroundTransparency = 1
	seconds.Size = UDim2.fromScale(1, 1)
	seconds.Font = Enum.Font.GothamBlack
	seconds.TextScaled = true
	seconds.TextColor3 = Color3.new(1, 1, 1)
	seconds.TextStrokeTransparency = 0.4
	seconds.ZIndex = shade.ZIndex + 1
	seconds.Text = ""
	seconds.Parent = button
	local made = { button = button, shade = shade, seconds = seconds }
	overlays[intent] = made
	return made
end

local SWEPT = { "Special", "Charge" } -- touch intents with a sweep (each is a kit binding)

function ReadyFeedback.start()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		local character = localPlayer.Character
		local kitName = if character then character:GetAttribute("Kit") else nil
		local kit = if type(kitName) == "string" then Kits.get(kitName) else nil
		for _, intent in SWEPT do
			local ui = overlayFor(intent)
			if ui then
				local actionId = if kit then (kit.Bindings :: any)[intent] else nil
				local action = if actionId then Actions.get(actionId) else nil
				local left = if actionId then ReadyFeedback.remaining(actionId) else 0
				local fraction = if action then math.clamp(left / math.max(action.Cooldown, 0.01), 0, 1) else 0
				ui.shade.Size = UDim2.fromScale(1, fraction)
				ui.seconds.Text = if left > 0 then tostring(math.ceil(left)) else ""
			end
		end
	end)
end

return ReadyFeedback

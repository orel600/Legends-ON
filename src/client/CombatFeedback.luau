--!strict
-- Placeholder hit feedback: a short red flash on the target and a rising damage number.
-- Driven only by the server's "Hit" events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local ClientConfig = CombatConfig.Client

local CombatFeedback = {}

local function anchorOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

local function flash(model: Model)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = ClientConfig.FlashColor
	highlight.FillTransparency = 0.3
	highlight.OutlineTransparency = 1
	highlight.Adornee = model
	highlight.Parent = model
	task.delay(ClientConfig.FlashSeconds, function()
		highlight:Destroy()
	end)
end

local function damageNumber(model: Model, amount: number)
	local anchor = anchorOf(model)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not anchor or not playerGui then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DamageNumber"
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(80, 40)
	billboard.StudsOffset = Vector3.new((math.random() - 0.5) * 2, 2, 0)

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = ClientConfig.DamageNumberColor
	label.TextStrokeTransparency = 0.3
	label.Text = tostring(math.round(amount))
	label.Parent = billboard
	billboard.Parent = playerGui

	local info = TweenInfo.new(ClientConfig.DamageNumberSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, info, {
		StudsOffset = billboard.StudsOffset + Vector3.new(0, ClientConfig.DamageNumberRise, 0),
	}):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(ClientConfig.DamageNumberSeconds, function()
		billboard:Destroy()
	end)
end

-- Visual only: a chain line from the attacker to the hooked target (the server already decided).
local function chainLine(attacker: Model, target: Model)
	local from = anchorOf(attacker)
	local to = anchorOf(target)
	if not from or not to then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Parent = from
	local a1 = Instance.new("Attachment")
	a1.Parent = to
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = TankKitConfig.Visuals.ChainThickness * 2
	beam.Width1 = TankKitConfig.Visuals.ChainThickness * 2
	beam.Color = ColorSequence.new(TankKitConfig.Visuals.ChainColor)
	beam.FaceCamera = true
	beam.Parent = from
	task.delay(TankKitConfig.Visuals.HookChainSeconds, function()
		beam:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
end

-- A creature's attack windup: its outline fills with the tell colour for exactly the windup, so the
-- warning is readable in the dark before animations exist. Reuses the CreatureRim highlight when
-- there is one (no extra highlights), else a short-lived one.
local function windupTell(attacker: Model, seconds: number)
	local tell = ArenaConfig.Readability.WindupTell
	local highlight = attacker:FindFirstChild("CreatureRim")
	local temporary = false
	if not highlight or not highlight:IsA("Highlight") then
		local created = Instance.new("Highlight")
		created.OutlineTransparency = 1
		created.Adornee = attacker
		created.Parent = attacker
		highlight = created
		temporary = true
	end
	local h = highlight :: Highlight
	local oldColor, oldFill = h.FillColor, h.FillTransparency
	h.FillColor = tell.Color
	h.FillTransparency = tell.FillTransparency
	task.delay(seconds, function()
		if temporary then
			h:Destroy()
		elseif h.Parent then
			h.FillColor = oldColor
			h.FillTransparency = oldFill
		end
	end)
end

function CombatFeedback.start()
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			local action = if type(payload.actionId) == "string" then Actions.get(payload.actionId) else nil
			local attacker, target = payload.attacker, payload.target
			if
				action
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and attacker:GetAttribute("Creature") ~= nil
				and action.Windup > 0
			then
				windupTell(attacker, action.Windup)
			end
			if
				action
				and action.Hook
				and typeof(attacker) == "Instance"
				and attacker:IsA("Model")
				and typeof(target) == "Instance"
				and target:IsA("Model")
			then
				chainLine(attacker, target)
			end
			return
		end
		if kind ~= "Hit" then
			return
		end
		local target = payload.target
		local amount = payload.amount
		if typeof(target) == "Instance" and target:IsA("Model") and type(amount) == "number" then
			flash(target)
			damageNumber(target, amount)
		end
	end)
end

return CombatFeedback

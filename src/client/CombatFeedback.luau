--!strict
-- Placeholder hit feedback: a short red flash on the target and a rising damage number.
-- Driven only by the server's "Hit" events.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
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

function CombatFeedback.start()
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" then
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

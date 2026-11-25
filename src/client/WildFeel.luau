--!strict
-- Wild creature hit feel (client only, cosmetic). Adds to the shared combat feel (flash, damage
-- numbers, hit sounds, telegraphs, charged-hit shake and hit-stop), and only for creatures of the
-- wild camps (attribute Room >= WildConfig.FirstRoomId), so arena fights feel exactly as before:
--   * a small camera nod when YOUR hit lands (a bigger one on the kill)
--   * the creature bursts into low-poly chunks of its own colour when it dies
--   * a floating gold "+N" over a creature YOU finished (the coins the server pays)
-- Driven by the server's CombatEvent "Hit" (target, health, attacker). Numbers in WildConfig.Feel.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)

local Feel = WildConfig.Feel
local localPlayer = Players.LocalPlayer

local WildFeel = {}

local kickUntil = 0
local kickDegrees = 0

local function kick(degrees: number)
	if degrees >= kickDegrees or os.clock() >= kickUntil then
		kickDegrees = degrees
		kickUntil = os.clock() + Feel.KickSeconds
	end
end

local function isWild(model: Instance): boolean
	local room = model:GetAttribute("Room")
	return type(room) == "number" and room >= WildConfig.FirstRoomId
end

local function bodyOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

local function colourOf(model: Model): Color3
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and child.Transparency < 1 and child.Name ~= "HumanoidRootPart" then
			return child.Color
		end
	end
	return Color3.fromRGB(150, 60, 50)
end

local function burst(model: Model, at: Vector3)
	local colour = colourOf(model)
	local rng = Random.new()
	for _ = 1, Feel.Shards do
		local shard = Instance.new("Part")
		shard.Name = "WildShard"
		shard.Size = Vector3.one * Feel.ShardSize * rng:NextNumber(0.6, 1.3)
		shard.Color = colour
		shard.Material = Enum.Material.SmoothPlastic
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shard.Anchored = true
		shard.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6.3), rng:NextNumber(0, 6.3), 0)
		shard.Parent = workspace
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.4, 1.2), rng:NextNumber(-1, 1)).Unit
		local goal = shard.CFrame * CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), 0)
		goal = goal + dir * Feel.ShardSpeed * Feel.ShardSeconds * 0.6
		TweenService:Create(
			shard,
			TweenInfo.new(Feel.ShardSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = goal, Transparency = 1, Size = shard.Size * 0.3 }
		):Play()
		Debris:AddItem(shard, Feel.ShardSeconds + 0.1)
	end
end

local function coinPop(at: Vector3, coins: number)
	local anchor = Instance.new("Part")
	anchor.Name = "WildCoinPop"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(at + Vector3.new(0, 2, 0))
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 34)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = `+{coins}`
	label.TextColor3 = Color3.fromRGB(255, 214, 80)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	local info = TweenInfo.new(Feel.CoinPopSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, Feel.CoinPopSeconds + 0.1)
end

function WildFeel.start()
	-- The nod: a short pitch on top of whatever the camera does this frame.
	RunService:BindToRenderStep("WildFeelKick", Enum.RenderPriority.Camera.Value + 2, function()
		local left = kickUntil - os.clock()
		if left <= 0 then
			return
		end
		local camera = workspace.CurrentCamera
		if camera then
			local amount = math.rad(kickDegrees) * (left / Feel.KickSeconds)
			camera.CFrame = camera.CFrame * CFrame.Angles(amount, 0, 0)
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" then
			return
		end
		local target = payload.target
		if typeof(target) ~= "Instance" or not target:IsA("Model") or not isWild(target) then
			return
		end
		local mine = localPlayer.Character ~= nil and payload.attacker == localPlayer.Character
		local dead = type(payload.health) == "number" and payload.health <= 0
		if mine and not payload.lingering then
			kick(if dead then Feel.KillKickDegrees else Feel.KickDegrees)
		end
		if dead then
			local body = bodyOf(target)
			if body then
				burst(target, body.Position)
				if mine then
					local night = TownClock.isNight(Lighting.ClockTime)
					coinPop(body.Position, WildConfig.KillCoins * (if night then WildConfig.NightCoinScale else 1))
				end
			end
		end
	end)
end

return WildFeel

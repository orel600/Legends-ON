--!strict
-- The Warrior's bold hit text (Warrior AAA Phase 5, ui-designer): a number stamped on a dark forged-steel tag with
-- a cyan storm edge; finisher and ability hits are bigger, tilted and carry a stamped word. Only a Warrior's own
-- action hits come here (WarriorHitText.owns); every other class, and damage you take, keeps CombatFeedback's number.
-- Look, sizes and timings: Shared.Config.WarriorHitTextConfig. No gameplay value is read or changed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local Cfg = require(ReplicatedStorage.Shared.Config.WarriorHitTextConfig)
local WarriorFX = require(script.Parent.WarriorFX)

local WarriorHitText = {}

local FRAME = 1 / 60
local pool: { BillboardGui } = {}
local lastWord: string? = nil
local lastWordAt = 0

local function reduceMotion(): boolean
	local ok, on = pcall(function()
		return game:GetService("GuiService").ReducedMotionEnabled
	end)
	return ok and on == true
end

-- True when this Hit is a Warrior action WarriorFX plays, landing on someone other than the local player.
function WarriorHitText.owns(payload: { [string]: any }): boolean
	local target = payload.target
	if target == Players.LocalPlayer.Character then
		return false -- damage you take stays the game's red number
	end
	return payload.lingering ~= true and WarriorFX.owns(payload.attacker, payload.actionId)
end

local function wordFor(actionId: unknown): string?
	if type(actionId) ~= "string" then
		return nil
	end
	for _, rule in Cfg.Words do
		if string.match(actionId, rule.Pattern) then
			return rule.Word
		end
	end
	local action = Actions.get(actionId)
	if action and action.ComboNext == nil and string.match(actionId, "^WarriorCombo%d+$") then
		return Cfg.FinisherWord
	end
	return nil
end

local function make(): BillboardGui
	local board = Instance.new("BillboardGui")
	board.Name = "WarriorHitText"
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = Cfg.MaxDistance
	board.ResetOnSpawn = false

	local tag = Instance.new("Frame") -- the forged steel tag
	tag.Name = "Tag"
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.62)
	tag.Size = UDim2.fromScale(0.92, 0.6)
	tag.BackgroundColor3 = Cfg.Steel
	tag.BackgroundTransparency = 0.15
	tag.BorderSizePixel = 0
	tag.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 2) -- one clean bevel: a blade, not a pill
	corner.Parent = tag
	local edge = Instance.new("UIStroke") -- the storm arc along the edge
	edge.Name = "Edge"
	edge.Thickness = 2
	edge.Color = Cfg.Cyan
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = tag
	local trim = Instance.new("Frame") -- the silver trim line, inset inside the cyan edge
	trim.Name = "Trim"
	trim.AnchorPoint = Vector2.new(0.5, 0.5)
	trim.Position = UDim2.fromScale(0.5, 0.5)
	trim.Size = UDim2.new(1, -6, 1, -6)
	trim.BackgroundTransparency = 1
	trim.Parent = tag
	local trimLine = Instance.new("UIStroke")
	trimLine.Thickness = 1
	trimLine.Color = Cfg.Silver
	trimLine.Transparency = 0.35
	trimLine.Parent = trim
	local rune = Instance.new("Frame") -- the blade's rune diamond, only on a heavy hit
	rune.Name = "Rune"
	rune.AnchorPoint = Vector2.new(0.5, 0.5)
	rune.Position = UDim2.fromScale(0, 0.5)
	rune.Size = UDim2.fromScale(Cfg.RuneSize, Cfg.RuneSize)
	rune.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rune.Rotation = 45
	rune.BackgroundColor3 = Cfg.Cyan
	rune.BorderSizePixel = 0
	rune.ZIndex = 3
	rune.Parent = tag
	local runeEdge = Instance.new("UIStroke")
	runeEdge.Thickness = 2
	runeEdge.Color = Cfg.Silver
	runeEdge.Parent = rune
	local grad = Instance.new("UIGradient") -- forged steel: darker at the foot, a hard bevel line at 45 %
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Cfg.SteelEdge),
		ColorSequenceKeypoint.new(0.45, Cfg.SteelEdge),
		ColorSequenceKeypoint.new(0.46, Cfg.Steel),
		ColorSequenceKeypoint.new(1, Cfg.Steel),
	})
	grad.Parent = tag

	local number = Instance.new("TextLabel")
	number.Name = "Number"
	number.BackgroundTransparency = 1
	number.Size = UDim2.fromScale(1, 1)
	number.FontFace = Cfg.Font
	number.TextScaled = true
	number.TextColor3 = Cfg.Cyan
	number.Parent = tag
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Cfg.Steel
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = number

	local word = Instance.new("TextLabel") -- the stamped word over a heavy hit
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 1)
	word.Position = UDim2.fromScale(0.5, 0.3)
	word.Size = UDim2.fromScale(1.1, 0.3)
	word.FontFace = Cfg.TagFont
	word.TextScaled = true
	word.TextColor3 = Cfg.Ice
	word.Parent = board
	local wstroke = Instance.new("UIStroke")
	wstroke.Thickness = 2
	wstroke.Color = Cfg.Steel
	wstroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	wstroke.Parent = word
	return board
end

local function take(): BillboardGui
	return table.remove(pool) or make()
end

local function give(board: BillboardGui)
	board.Parent = nil
	board.Adornee = nil
	if #pool < Cfg.PoolSize then
		table.insert(pool, board)
	else
		board:Destroy()
	end
end

-- Show the Warrior's number on `anchor` (the target's anchor part). crit / killing keep the game's gold meaning.
function WarriorHitText.show(
	anchor: BasePart,
	amount: number,
	payload: { [string]: any },
	killing: boolean?,
	crit: boolean?
)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local word = wordFor(payload.actionId)
	local heavy = word ~= nil
	if word then
		-- a multi-hit move (Whirlwind's waves) stamps its word once, then numbers only
		local now = os.clock()
		if lastWord == word and now - lastWordAt < Cfg.WordRepeatSeconds then
			word = nil
		else
			lastWord, lastWordAt = word, now
		end
	end
	local weight = math.clamp(amount / Cfg.BigHit, 0, 1)
	local scale = (1 + (Cfg.MaxScale - 1) * weight) * (if heavy or crit then Cfg.HeavyScale else 1)
	local size = UDim2.fromOffset(Cfg.BaseSize.X * scale, Cfg.BaseSize.Y * scale * (if heavy then 1.35 else 1))

	local board = take()
	local tag = board:FindFirstChild("Tag") :: Frame
	local number = tag:FindFirstChild("Number") :: TextLabel
	local edge = tag:FindFirstChild("Edge") :: UIStroke
	local rune = tag:FindFirstChild("Rune") :: Frame
	local trimLine = (tag:FindFirstChild("Trim") :: Frame):FindFirstChildOfClass("UIStroke") :: UIStroke
	local wordLabel = board:FindFirstChild("Word") :: TextLabel
	local gold = crit == true or killing == true
	number.Text = if killing then `{math.round(amount)}!` else tostring(math.round(amount))
	number.TextColor3 = if gold then Cfg.Gold elseif heavy then Cfg.Ice else Cfg.Cyan
	number.TextTransparency = 0
	edge.Color = if gold then Cfg.Gold else Cfg.Cyan
	edge.Transparency = 0
	trimLine.Transparency = 0.35
	rune.Visible = heavy
	rune.BackgroundColor3 = if gold then Cfg.Gold else Cfg.Cyan
	rune.BackgroundTransparency = 0
	tag.BackgroundTransparency = 0.15
	tag.Rotation = if heavy and not reduceMotion() then (if math.random() < 0.5 then -1 else 1) * Cfg.TiltDegrees else 0
	wordLabel.Visible = word ~= nil
	wordLabel.Text = word or ""
	wordLabel.TextTransparency = 0
	board.Adornee = anchor
	board.StudsOffset = Vector3.new((math.random() - 0.5) * 1.6, 2.2, 0)
	board.Parent = playerGui

	if reduceMotion() then
		board.Size = size
	else
		-- 0 -> 1.4 in 2 frames, hold 3 frames, settle to 1.0 by 120 ms
		local big = UDim2.fromOffset(size.X.Offset * Cfg.Overshoot, size.Y.Offset * Cfg.Overshoot)
		board.Size = UDim2.fromOffset(1, 1)
		TweenService:Create(board, TweenInfo.new(Cfg.PopFrames * FRAME, Enum.EasingStyle.Linear), { Size = big }):Play()
		task.delay((Cfg.PopFrames + Cfg.HoldFrames) * FRAME, function()
			TweenService:Create(board, TweenInfo.new(Cfg.SettleSeconds, Enum.EasingStyle.Back), { Size = size }):Play()
			TweenService:Create(tag, TweenInfo.new(Cfg.SettleSeconds * 1.5, Enum.EasingStyle.Back), { Rotation = 0 })
				:Play()
		end)
		if heavy then
			-- the signature moment: the arc edge flashes ice white for 2 frames
			edge.Color = Cfg.Ice
			rune.BackgroundColor3 = Cfg.Ice
			task.delay(2 * FRAME, function()
				edge.Color = if gold then Cfg.Gold else Cfg.Cyan
				rune.BackgroundColor3 = if gold then Cfg.Gold else Cfg.Cyan
			end)
		end
	end
	local rise = TweenInfo.new(Cfg.LifeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(board, rise, { StudsOffset = board.StudsOffset + Vector3.new(0, Cfg.RiseStuds, 0) }):Play()
	task.delay(Cfg.LifeSeconds - Cfg.FadeSeconds, function()
		local fade = TweenInfo.new(Cfg.FadeSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(number, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(wordLabel, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(edge, fade, { Transparency = 1 }):Play()
		TweenService:Create(trimLine, fade, { Transparency = 1 }):Play()
		TweenService:Create(rune, fade, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(tag, fade, { BackgroundTransparency = 1 }):Play()
	end)
	task.delay(Cfg.LifeSeconds + FRAME, function()
		give(board)
	end)
end

if RunService:IsStudio() then
	-- Studio preview hook for the ui-designer sweep: workspace attribute "WarriorHitTextDemo" = actionId shows one
	-- number on the TrainingDummy (or the first Humanoid model) without a fight.
	workspace:GetAttributeChangedSignal("WarriorHitTextDemo"):Connect(function()
		local id = workspace:GetAttribute("WarriorHitTextDemo")
		local dummy = workspace:FindFirstChild("TrainingDummy")
		local anchor = if dummy
			then dummy:FindFirstChild("HumanoidRootPart") or dummy:FindFirstChildWhichIsA("BasePart")
			else nil
		if type(id) == "string" and anchor and anchor:IsA("BasePart") then
			WarriorHitText.show(anchor, if id == "ClassWarriorSkyfall" then 96 else 34, { actionId = id }, false, false)
		end
	end)
end

return WarriorHitText

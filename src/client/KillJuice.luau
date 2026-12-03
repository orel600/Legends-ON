--!strict
-- Kill juice (Nir 1.12, "Magna 7"): makes every open-world kill feel satisfying. Client only,
-- cosmetic, never sends anything. Driven by the server's CombatEvent "Hit" (health <= 0 = a kill).
-- Wild creatures only (attribute Room >= FirstRoomId), so the arena is unchanged.
--   * Death burst for EVERY nearby kill: a white pop, the creature's own colour chunks and the zone's
--     flavour (Frost = ice shatter, Ember = ember burst + fire light, else forest leaf poof).
--     Rare and up: a tier-coloured shockwave ring on the ground.
--   * YOUR finishing blow: a longer hit-stop of your swing, a camera zoom punch, a buzz on phones.
--   * YOUR kill: coins and XP sparks fly from the creature into the coin counter and the XP bar.
--   * Kill streaks: DOUBLE / TRIPLE / QUAD KILL / RAMPAGE; "<Rare Biter> slain!" for Rare and up.
--   * Sounds: a punchy kill pop (bigger for Rare+), the coin chime when the coins land.
-- Bigger tiers (attribute Tier, PackLeader, EliteAffix, WildBoss) = more of everything.
-- Phone-light: anchored tweened parts only, a live-part cap, nothing beyond Range. Numbers:
-- Shared.Config.KillJuiceConfig.

local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.KillJuiceConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local MusicDirector = require(script.Parent.MusicDirector)
local NirMore = require(script.Parent.NirFX.NirMore)
local Settings = require(script.Parent.Settings)
local StormrendFX = require(script.Parent.StormrendFX)
local UiKit = require(script.Parent.UiKit)

local Burst = Cfg.Burst
local Punch = Cfg.Punch
local Loot = Cfg.Loot
local localPlayer = Players.LocalPlayer
local rng = Random.new()

local KillJuice = {}

local seen: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Helpers -------------------------------------------------------------------------------------------

local function isWild(model: Model): boolean
	local room = model:GetAttribute("Room")
	return type(room) == "number" and room >= Cfg.FirstRoomId
end

local function bodyOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root and root:IsA("BasePart") then
		return root
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

-- The creature's own colour: the first visible part (a rigged look's mesh counts).
local function colourOf(model: Model): Color3
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") and child.Transparency < 1 and child.Name ~= "HumanoidRootPart" then
			return child.Color
		end
	end
	return Color3.fromRGB(150, 60, 50)
end

-- 1 (Common) .. 6 (Boss), and the colour that goes with it.
local function rankOf(model: Model): (number, Color3)
	local rank = 1
	if model:GetAttribute("WildBoss") == true then
		rank = 6
	else
		local tier = model:GetAttribute("Tier")
		rank = if type(tier) == "string" then Cfg.Ranks[tier] or 1 else 1
		if model:GetAttribute("EliteAffix") ~= nil then
			rank = math.max(rank, Cfg.Ranks.Epic)
		end
		if model:GetAttribute("PackLeader") == true then
			rank = math.min(rank + 1, 5)
		end
	end
	local colour = model:GetAttribute("TierColor")
	if typeof(colour) ~= "Color3" then
		colour = Cfg.RankColors[rank]
	end
	return rank, colour :: Color3
end

local function nameOf(model: Model): string
	local name = model:GetAttribute("TierName") or model:GetAttribute("DisplayName") or model:GetAttribute("Creature")
	return if type(name) == "string" then name else "Monster"
end

local function zoneKind(at: Vector3): string
	local zone = WorldZones.zoneAt(at)
	local kind = zone and (zone :: any).Kind
	return if type(kind) == "string" and Burst.Kinds[kind] then kind else "Forest"
end

local function tween(
	instance: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	TweenService
		:Create(instance, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
		:Play()
end

-- The burst ---------------------------------------------------------------------------------------

-- 3.12 (Orel: no old VFX): the look itself is NirFX.NirMore.killBurst (toolkit: a flash + dark star,
-- the creature's chunks, the zone's flavour, a light pulse, a tier ring for Rare and up).
local function burst(model: Model, at: Vector3, rank: number, colour: Color3, mine: boolean)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > Burst.Range then
		return
	end
	local scale = (1 + Burst.RankScale * (rank - 1)) * (if mine then 1 else Burst.OthersScale)
	local kindName = zoneKind(at)
	local kind = Burst.Kinds[kindName]
	local big = rank >= Cfg.BigRank
	NirMore.killBurst(at, {
		rank = rank,
		colour = if big then colourOf(model) else colour,
		tier = colour,
		mine = mine,
		zone = kindName,
		chunks = math.round(Burst.Chunks * scale),
		flavour = math.round(kind.Count * scale),
		scale = scale,
		big = big,
		ringSize = Burst.RingSize + Burst.RingPerRank * (rank - Cfg.BigRank),
	})
end

-- The punch (YOUR finishing blow) -------------------------------------------------------------------

local fovPunchUntil = 0
local fovPunchDegrees = 0
local fovApplied = 0 -- the offset this module put on the camera last frame

local hapticPulse = 0
local function buzz(strength: number, seconds: number)
	hapticPulse += 1
	local mine = hapticPulse
	for _, inputType in { Enum.UserInputType.Touch, Enum.UserInputType.Gamepad1 } do
		pcall(function()
			if
				HapticService:IsVibrationSupported(inputType)
				and HapticService:IsMotorSupported(inputType, Enum.VibrationMotor.Large)
			then
				HapticService:SetMotor(inputType, Enum.VibrationMotor.Large, strength)
				task.delay(seconds, function()
					if hapticPulse == mine then
						pcall(HapticService.SetMotor, HapticService, inputType, Enum.VibrationMotor.Large, 0)
					end
				end)
			end
		end)
	end
end

local function punch(rank: number)
	local character = localPlayer.Character
	if character and CameraConfig.HitStop.Enabled then
		-- HitFeedback's light stop already froze this swing; a second stop now would end with it.
		-- So the kill's freeze starts the moment that one ends: one longer pause in a row.
		local seconds = Punch.HitStopSeconds + Punch.HitStopPerRank * (rank - 1)
		task.delay(CameraConfig.HitStop.LightSeconds, function()
			if character.Parent then
				StormrendFX.hitStop(character, seconds)
				CharacterAnimator.hitStop(character, seconds)
			end
		end)
	end
	if Settings.get().Shake then
		local degrees = Punch.FovDegrees + Punch.FovPerRank * (rank - 1)
		if degrees >= fovPunchDegrees or os.clock() >= fovPunchUntil then
			fovPunchDegrees = degrees
			fovPunchUntil = os.clock() + Punch.FovSeconds
		end
	end
	if rank >= Cfg.BigRank then
		buzz(Punch.HapticBigStrength, Punch.HapticBigSeconds)
	else
		buzz(Punch.HapticStrength, Punch.HapticSeconds)
	end
end

-- Coins and XP that fly into the counters ----------------------------------------------------------

local gui: ScreenGui? = nil

-- The centre (in our IgnoreGuiInset screen) of another widget's first visible frame, or nil.
local function targetOf(name: string): Vector2?
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = playerGui and playerGui:FindFirstChild(name)
	if not screen or not screen:IsA("ScreenGui") or not screen.Enabled then
		return nil
	end
	for _, child in screen:GetChildren() do
		if child:IsA("GuiObject") and child.Visible then
			local inset = if screen.IgnoreGuiInset then Vector2.zero else GuiService:GetGuiInset()
			return child.AbsolutePosition + child.AbsoluteSize / 2 + inset
		end
	end
	return nil
end

local livePieces = 0

local function flyPieces(from: Vector2, to: Vector2, count: number, isCoin: boolean)
	local screen = gui
	if not screen then
		return
	end
	local size = Loot.Size * (if UiKit.compact() then 0.8 else 1)
	count = math.min(count, Loot.MaxPieces - livePieces)
	for i = 1, count do
		livePieces += 1
		task.delay((i - 1) * Loot.Stagger, function()
			local piece = Instance.new("Frame")
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.Size = UDim2.fromOffset(size, size)
			piece.Position = UDim2.fromOffset(from.X, from.Y)
			piece.BorderSizePixel = 0
			piece.BackgroundColor3 = if isCoin then Loot.CoinColor else Loot.XpColor
			piece.Rotation = 45
			UiKit.corner(piece, if isCoin then 3 else size)
			if isCoin then
				UiKit.stroke(piece, Loot.CoinRim, 0, 2)
			end
			piece.Parent = screen
			local angle = rng:NextNumber(0, math.pi * 2)
			local hop = from
				+ Vector2.new(math.cos(angle), math.sin(angle) - 0.6) * Loot.BurstPixels * rng:NextNumber(0.5, 1)
			tween(
				piece,
				Loot.BurstSeconds,
				{ Position = UDim2.fromOffset(hop.X, hop.Y) },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			task.delay(Loot.BurstSeconds, function()
				tween(piece, Loot.FlySeconds, {
					Position = UDim2.fromOffset(to.X, to.Y),
					Size = UDim2.fromOffset(size * 0.6, size * 0.6),
					Rotation = 45 + 180,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(Loot.FlySeconds, function()
					piece:Destroy()
					livePieces -= 1
					if isCoin and i == 1 then
						MusicDirector.playUi("CoinPickup")
					end
				end)
			end)
		end)
	end
end

local function lootFly(at: Vector3, rank: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(at)
	if not onScreen then
		return
	end
	local from = Vector2.new(point.X, point.Y)
	local coinTarget = targetOf("CoinCounter")
	if coinTarget then
		flyPieces(from, coinTarget, Loot.Coins[rank] or Loot.Coins[1], true)
	end
	local xpTarget = targetOf("XpBar")
	if xpTarget then
		flyPieces(from, xpTarget, Loot.Xp[rank] or Loot.Xp[1], false)
	end
end

-- Streak and "slain" banners -----------------------------------------------------------------------

local streakCount = 0
local lastKillAt = -math.huge
local streakLabel: TextLabel? = nil
local streakScale: UIScale? = nil
local slainLabel: TextLabel? = nil
local streakToken = 0
local slainToken = 0

local function makeBanner(y: number, textSize: number): (TextLabel, UIScale)
	local label = UiKit.label(gui :: ScreenGui, "", textSize)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.new(0.9, 0, 0, textSize + 12)
	label.Font = Enum.Font.GothamBlack
	label.TextStrokeTransparency = 0.2
	label.TextTransparency = 1
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return label, scale
end

local fades: { [TextLabel]: Tween } = {}

-- The LEVEL UP card (XpBar) sits mid-screen: while it shows, both banners move above it.
local watchedCard: GuiObject? = nil
local function placeBanners()
	local card = watchedCard
	local over = card ~= nil and card.Visible
	if streakLabel then
		streakLabel.Position = UDim2.fromScale(0.5, if over then Cfg.Streak.YOverCard else Cfg.Streak.Y)
	end
	if slainLabel then
		slainLabel.Position = UDim2.fromScale(0.5, if over then Cfg.Slain.YOverCard else Cfg.Slain.Y)
	end
end
local function watchLevelCard()
	if watchedCard then
		return
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local xpBar = playerGui and playerGui:FindFirstChild("XpBar")
	local card = xpBar and xpBar:FindFirstChild("LevelUpCard", true)
	if card and card:IsA("GuiObject") then
		watchedCard = card
		card:GetPropertyChangedSignal("Visible"):Connect(placeBanners)
	end
end

local function show(
	label: TextLabel,
	scale: UIScale,
	text: string,
	colour: Color3,
	seconds: number,
	token: number,
	getToken: () -> number
)
	local fading = fades[label]
	if fading then
		fading:Cancel() -- a new kill inside the old banner's fade: show it fully again
		fades[label] = nil
	end
	label.Text = text
	label.TextColor3 = colour
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.2
	scale.Scale = 1.7
	tween(scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.delay(seconds, function()
		if getToken() == token then
			local fade = TweenService:Create(
				label,
				TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ TextTransparency = 1, TextStrokeTransparency = 1 }
			)
			fades[label] = fade
			fade:Play()
		end
	end)
end

local function onMyKill(model: Model, rank: number, colour: Color3)
	local now = os.clock()
	watchLevelCard()
	placeBanners()
	if gui then
		gui:SetAttribute("HoldNoticesUntil", now + Cfg.HoldNoticesSeconds)
	end
	streakCount = if now - lastKillAt <= Cfg.Streak.Window then streakCount + 1 else 1
	lastKillAt = now
	local label, scale = streakLabel, streakScale
	if streakCount >= 2 and label and scale then
		local n = streakCount
		local text = Cfg.Streak.Words[n] or (string.gsub(Cfg.Streak.More, "{n}", tostring(n)))
		local tint = Cfg.Streak.Colors[math.min(n, 5)]
		streakToken += 1
		show(label, scale, text, tint, Cfg.Streak.Seconds, streakToken, function()
			return streakToken
		end)
	end
	local slain = slainLabel
	-- the world boss / Gnarlhorn get BossFightFx's VICTORY banner in the same spot instead
	if rank >= Cfg.BigRank and slain and model:GetAttribute("WildBoss") ~= true then
		local slainScale = slain:FindFirstChildOfClass("UIScale")
		if slainScale then
			slainToken += 1
			local text = (string.gsub(Cfg.Slain.Text, "{name}", (string.gsub(nameOf(model), "%%", "%%%%"))))
			show(slain, slainScale, text, colour, Cfg.Slain.Seconds, slainToken, function()
				return slainToken
			end)
		end
	end
	-- Sounds: elites and the boss already have their own death sounds (WildSounds).
	local body = bodyOf(model)
	if body and model:GetAttribute("EliteAffix") == nil and model:GetAttribute("WildBoss") ~= true then
		MusicDirector.playAt(if rank >= Cfg.BigRank then "KillBig" else "KillPop", body)
	end
end

-- Start --------------------------------------------------------------------------------------------

function KillJuice.start()
	local screen = UiKit.screen("KillJuice")
	screen.IgnoreGuiInset = true
	gui = screen
	local compact = UiKit.compact()
	streakLabel, streakScale = makeBanner(Cfg.Streak.Y, if compact then 30 else 44)
	local slain = makeBanner(Cfg.Slain.Y, if compact then 20 else 28)
	slainLabel = slain
	-- names HudVisibility looks for: the quest lines step aside while either shows (playtest 3.12)
	streakLabel.Name = "StreakBanner"
	slain.Name = "SlainBanner"

	-- The camera zoom punch: undo last frame's offset, apply this frame's (plays well with any other
	-- script that sets the field of view).
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		fovApplied = 0 -- a new camera never had our offset
	end)
	RunService:BindToRenderStep("KillJuiceFov", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local left = fovPunchUntil - os.clock()
		local offset = if left > 0
			then fovPunchDegrees * math.sin(math.pi * math.sqrt(1 - left / Punch.FovSeconds))
			else 0
		if offset ~= fovApplied then
			camera.FieldOfView = camera.FieldOfView + fovApplied - offset
			fovApplied = offset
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
		if type(payload.health) == "number" and payload.health > 0 then
			seen[target] = nil -- alive again (never expected, but then it can die again)
			return
		end
		if type(payload.health) ~= "number" or seen[target] then
			return
		end
		seen[target] = true
		local body = bodyOf(target)
		if not body then
			return
		end
		local at = body.Position
		local rank, colour = rankOf(target)
		local mine = localPlayer.Character ~= nil and payload.attacker == localPlayer.Character
		burst(target, at, rank, if rank >= Cfg.BigRank then colour else colourOf(target), mine)
		if mine then
			punch(rank)
			lootFly(at, rank)
			onMyKill(target, rank, colour)
		end
	end)
end

-- Coins and XP sparks flying from a world point into the counters (also used by TreasureJuice when a
-- treasure chest opens). Holds the server's notices for a moment, like a kill does.
function KillJuice.flyLoot(at: Vector3, rank: number)
	if gui then
		gui:SetAttribute("HoldNoticesUntil", os.clock() + Cfg.HoldNoticesSeconds)
	end
	lootFly(at, rank)
end

return KillJuice

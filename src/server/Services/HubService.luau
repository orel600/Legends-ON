--!strict
-- Start area: builds a portal around the Stage 1 start pad and a forge next to it.
-- Forge: two ProximityPrompts (server-side triggers, no new remote), one per upgrade track
-- (HubConfig.Forge.Tracks): the anvil buys weapon levels, the armor stand buys armor levels.
-- Portal: a prompt that switches Stage 1 between Normal and Nightmare while no run is on.
-- Numbers live in HubConfig. Levels are saved in PlayerData.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local DifficultyService = require(script.Parent.DifficultyService)
local GatherService = require(script.Parent.GatherService)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PromptGuard = require(script.Parent.PromptGuard)

local Forge = HubConfig.Forge
local Weapon = Forge.Tracks.Weapon
local Armor = Forge.Tracks.Armor

local HubService = {}

local portalGlow: Part? = nil
local portalLight: PointLight? = nil
local portalSparkles: ParticleEmitter? = nil

local function part(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function addPrompt(parent: Instance, name: string, objectText: string, actionText: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name -- the client rewrites the text per player (cost / level)
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = Forge.PromptDistance
	prompt.HoldDuration = Forge.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

local function levelOf(player: Player, track: HubConfig.Track): number
	local data = PlayerData.get(player)
	local level = if data then data[track.DataKey] else 0
	return if type(level) == "number" then math.clamp(level, 0, HubConfig.maxLevel(track)) else 0
end

local function showLevels(player: Player)
	player:SetAttribute(Weapon.DataKey, levelOf(player, Weapon))
	player:SetAttribute(Armor.DataKey, levelOf(player, Armor))
end

local function tryUpgrade(player: Player, track: HubConfig.Track)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local level = levelOf(player, track)
	local cost = HubConfig.costOf(track, level)
	if not cost then
		RewardService.notify(player, `{track.Label} is at max level`)
		return
	end
	local materials = HubConfig.materialsOf(track, level)
	-- Check both before taking either: coins, then gathered wood / stone (GatherService).
	if (data.Coins or 0) < cost then
		local extra = if materials then ` + {GatherService.describe(materials)}` else ""
		RewardService.notify(player, `Need {cost} coins{extra} (you have {data.Coins or 0} coins)`)
		return
	end
	if materials then
		local missing: { [string]: number } = {}
		for item, amount in materials do
			local short = amount - GatherService.count(player, item)
			if short > 0 then
				missing[item] = short
			end
		end
		if next(missing) ~= nil then
			RewardService.notify(player, `Need {GatherService.describe(missing)} more. Gather it east of the road`)
			return
		end
	end
	if not RewardService.spendCoins(player, cost, `{track.Label} level {level + 1}`) then
		RewardService.notify(player, `Need {cost} coins (you have {data.Coins or 0})`)
		return
	end
	if materials and not GatherService.spend(player, materials) then
		RewardService.addCoins(player, cost, "refund") -- cannot happen after the check above; never lose coins
		return
	end
	data[track.DataKey] = level + 1
	showLevels(player)
	RewardService.report(player, "Upgrade", 1)
	local percent = math.round(HubConfig.bonusAt(track, level + 1) * 1000) / 10
	local effect = if track == Armor then `-{percent}% damage taken` else `+{percent}% damage`
	RewardService.notify(player, `{track.Label} level {level + 1}! {effect}`)
end

local function setPortalColor()
	local color = if DifficultyService.get() == "Nightmare"
		then HubConfig.Portal.NightmareGlowColor
		else HubConfig.Portal.GlowColor
	if portalGlow then
		portalGlow.Color = color
	end
	if portalLight then
		portalLight.Color = color
	end
	if portalSparkles then
		portalSparkles.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35))
	end
end

local function toggleDifficulty(player: Player)
	if ReplicatedStorage:GetAttribute("Stage_State") ~= "Idle" then
		RewardService.notify(player, "Wait until the current run ends")
		return
	end
	local clears = player:GetAttribute("Stage1Clears")
	if DifficultyService.get() == "Normal" and (type(clears) ~= "number" or clears < 1) then
		RewardService.notify(player, "Clear Stage 1 once to unlock Nightmare")
		return
	end
	DifficultyService.set(if DifficultyService.get() == "Normal" then "Nightmare" else "Normal")
	setPortalColor()
	local scale = HubConfig.Difficulty[DifficultyService.get()]
	for _, other in game:GetService("Players"):GetPlayers() do
		RewardService.notify(
			other,
			if DifficultyService.get() == "Nightmare"
				then `{player.DisplayName} chose NIGHTMARE: tougher creatures, x{scale.CoinScale} coins`
				else `{player.DisplayName} chose Normal`
		)
	end
end

-- Stone arch framing the start pad (the pad itself stays WaveDirector's), with the difficulty prompt.
local function buildPortal(parent: Instance)
	local cfg = HubConfig.Portal
	local padPos = WaveConfig.Run.StartPadPosition
	local padSize = WaveConfig.Run.StartPadSize
	local stone = Color3.fromRGB(70, 66, 78)
	local half = padSize.X / 2 + cfg.PillarSize.X / 2
	local baseY = padPos.Y - padSize.Y / 2
	-- Pillars and beam stand on the pad's back edge, in line with the glow sheet, so the pad is open
	-- from the plaza and both sides. At the pad's middle the right pillar sat right on the line
	-- between the Stage 2/3 pads and Stage 1: walking west, the hero snagged on it (Asta 5.12).
	local archZ = padPos.Z + padSize.Z / 2
	local pillars = {}
	for _, side in { -1, 1 } do
		local pillar = part(
			if side < 0 then "PortalPillarLeft" else "PortalPillarRight",
			cfg.PillarSize,
			CFrame.new(padPos.X + side * half, baseY + cfg.PillarSize.Y / 2, archZ),
			stone,
			Enum.Material.Slate,
			parent
		)
		table.insert(pillars, pillar)
	end
	local beamWidth = half * 2 + cfg.PillarSize.X
	local beam = part(
		"PortalBeam",
		Vector3.new(beamWidth, cfg.BeamHeight, cfg.PillarSize.Z),
		CFrame.new(padPos.X, baseY + cfg.PillarSize.Y + cfg.BeamHeight / 2, archZ),
		stone,
		Enum.Material.Slate,
		parent
	)
	local glow = part(
		"PortalGlow",
		Vector3.new(half * 2 - cfg.PillarSize.X, cfg.PillarSize.Y - 1, 0.2),
		CFrame.new(padPos.X, baseY + cfg.PillarSize.Y / 2 + 0.5, archZ),
		cfg.GlowColor,
		cfg.GlowMaterial,
		parent
	)
	glow.Transparency = cfg.GlowTransparency
	-- what the arch is, on the beam's plaza side (Front = -Z, toward the town square)
	local signGui = Instance.new("SurfaceGui")
	signGui.Name = "PortalSign"
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.LightInfluence = 0
	signGui.Parent = beam
	local function signLine(text: string, top: number, height: number)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, height)
		label.Position = UDim2.fromScale(0, top)
		label.BackgroundTransparency = 1
		label.Text = text
		label.Font = cfg.SignFont
		label.TextScaled = true
		label.TextColor3 = cfg.SignColor
		label.TextStrokeTransparency = 0.3
		label.Parent = signGui
	end
	signLine(cfg.Sign, 0.03, 0.52) -- Asta 4.12: STAGE 1 at a third of the beam was unreadable at 55
	signLine(cfg.SignSubtitle, 0.56, 0.42)
	local sp = cfg.Sparkles
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "PortalSparkles"
	sparkles.Texture = sp.Texture
	sparkles.Rate = sp.Rate
	sparkles.Lifetime = sp.Lifetime
	sparkles.Speed = sp.Speed
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Acceleration = Vector3.new(0, sp.Rise, 0)
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, sp.Size),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Transparency = NumberSequence.new(0.2)
	sparkles.LightEmission = 1
	sparkles.Parent = glow
	portalSparkles = sparkles
	glow.CanCollide = false
	glow.CanQuery = false
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 2
	light.Parent = glow
	portalGlow, portalLight = glow, light
	setPortalColor()

	local prompt = addPrompt(pillars[1], "DifficultyPrompt", "Stage 1", "Switch difficulty")
	prompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, prompt) then
			toggleDifficulty(player)
		end
	end)
end

-- Low-poly anvil (weapon) and armor stand (armor) on stone, with a fire glow.
local function buildForge(parent: Instance)
	local base = Forge.Position
	local model = Instance.new("Model")
	model.Name = "Forge"
	model.Parent = parent
	part(
		"Block",
		Vector3.new(6, 3, 4),
		CFrame.new(base + Vector3.new(0, 1.5, 0)),
		Color3.fromRGB(80, 74, 70),
		Enum.Material.Slate,
		model
	)
	local anvil = part(
		"Anvil",
		Vector3.new(4, 1.2, 1.6),
		CFrame.new(base + Vector3.new(0, 3.6, 0)),
		Color3.fromRGB(45, 45, 52),
		Enum.Material.Metal,
		model
	)
	local fire = part(
		"Fire",
		Vector3.new(2, 0.6, 2),
		CFrame.new(base + Vector3.new(4.5, 0.3, 0)),
		Color3.fromRGB(255, 120, 30),
		Enum.Material.Neon,
		model
	)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 60)
	light.Range = 14
	light.Brightness = 3
	light.Parent = fire
	-- A fire pit, not a glowing floor tile (Noelle 4): a ring of stones and two coal lumps on the glow.
	local pit = base + Vector3.new(4.5, 0, 0)
	for i = 0, 5 do
		local a = i * math.pi / 3 + 0.3
		local stone = part(
			"PitStone",
			Vector3.new(0.9, 0.7, 0.7),
			CFrame.new(pit + Vector3.new(math.cos(a) * 1.55, 0.3, math.sin(a) * 1.55))
				* CFrame.Angles(0.15 * (i % 2 * 2 - 1), -a, 0.1),
			Color3.fromRGB(78, 74, 70),
			Enum.Material.Slate,
			model
		)
		stone.CanCollide = false
		stone.CastShadow = false
		stone.CanQuery = false
		stone.CanTouch = false
	end
	for i, off in { Vector3.new(-0.35, 0.65, 0.2), Vector3.new(0.4, 0.6, -0.3) } do
		local coal = part(
			"Coal",
			Vector3.new(0.7, 0.45, 0.6),
			CFrame.new(pit + off) * CFrame.Angles(0.3, i * 1.1, 0.2),
			Color3.fromRGB(34, 28, 26),
			Enum.Material.Basalt,
			model
		)
		coal.CanCollide = false
		coal.CastShadow = false
		coal.CanQuery = false
		coal.CanTouch = false
	end
	-- Armor stand: a post with a chest plate, on the other side of the block.
	local standBase = base + Vector3.new(-7, 0, 0)
	part(
		"StandPost",
		Vector3.new(0.6, 5, 0.6),
		CFrame.new(standBase + Vector3.new(0, 2.5, 0)),
		Color3.fromRGB(90, 62, 40),
		Enum.Material.Wood,
		model
	)
	local plate = part(
		"ArmorPlate",
		Vector3.new(2.6, 2.4, 1.2),
		CFrame.new(standBase + Vector3.new(0, 4, 0)),
		Color3.fromRGB(60, 45, 80),
		Enum.Material.Metal,
		model
	)
	model.PrimaryPart = anvil

	local weaponPrompt = addPrompt(anvil, "WeaponPrompt", "Forge", "Upgrade weapon")
	weaponPrompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, weaponPrompt) then
			tryUpgrade(player, Weapon)
		end
	end)
	local armorPrompt = addPrompt(plate, "ArmorPrompt", "Armor stand", "Upgrade armor")
	armorPrompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, armorPrompt) then
			tryUpgrade(player, Armor)
		end
	end)
end

-- Players hit creatures harder with weapon levels, and take less from creatures with armor levels.
local function forgeDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local attacker = info.attackerPlayer
	if attacker and target.player == nil then
		return amount * (1 + HubConfig.bonusAt(Weapon, levelOf(attacker, Weapon)))
	end
	if target.player and attacker == nil and info.attacker then
		local source = HealthService.get(info.attacker)
		if source and source.team ~= "Players" then
			return amount * (1 - HubConfig.bonusAt(Armor, levelOf(target.player, Armor)))
		end
	end
	return amount
end

-- Call before PlayerData.start() (it registers onLoaded).
function HubService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Hub"
	folder.Parent = workspace
	buildPortal(folder)
	buildForge(folder)
	HealthService.addDamageModifier("forge", forgeDamage)
	PlayerData.onLoaded(function(player: Player)
		showLevels(player)
	end)
end

return HubService

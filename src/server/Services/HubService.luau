--!strict
-- Start area: builds a portal around the Stage 1 start pad and a forge next to it.
-- Forge: a ProximityPrompt (server-side trigger, no new remote). Each use buys the next weapon
-- level with coins; every level adds HubConfig.Forge.DamagePerLevel to the player's damage.
-- Numbers live in HubConfig. Level is saved in PlayerData (ForgeLevel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

local Forge = HubConfig.Forge
local MAX_LEVEL = #Forge.LevelCosts

local HubService = {}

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

local function notify(player: Player, text: string)
	Remotes.fireClient("StageEvent", player, "Notice", { text = text })
end

local function showLevel(player: Player, level: number)
	player:SetAttribute("ForgeLevel", level)
end

-- Stone arch framing the start pad (the pad itself stays WaveDirector's).
local function buildPortal(parent: Instance)
	local cfg = HubConfig.Portal
	local padPos = WaveConfig.Run.StartPadPosition
	local padSize = WaveConfig.Run.StartPadSize
	local stone = Color3.fromRGB(70, 66, 78)
	local half = padSize.X / 2 + cfg.PillarSize.X / 2
	local baseY = padPos.Y - padSize.Y / 2
	for _, side in { -1, 1 } do
		part(
			"PortalPillar",
			cfg.PillarSize,
			CFrame.new(padPos.X + side * half, baseY + cfg.PillarSize.Y / 2, padPos.Z),
			stone,
			Enum.Material.Slate,
			parent
		)
	end
	local beamWidth = half * 2 + cfg.PillarSize.X
	part(
		"PortalBeam",
		Vector3.new(beamWidth, cfg.BeamHeight, cfg.PillarSize.Z),
		CFrame.new(padPos.X, baseY + cfg.PillarSize.Y + cfg.BeamHeight / 2, padPos.Z),
		stone,
		Enum.Material.Slate,
		parent
	)
	local glow = part(
		"PortalGlow",
		Vector3.new(half * 2 - cfg.PillarSize.X, cfg.PillarSize.Y - 1, 0.2),
		CFrame.new(padPos.X, baseY + cfg.PillarSize.Y / 2 + 0.5, padPos.Z + padSize.Z / 2),
		cfg.GlowColor,
		Enum.Material.Neon,
		parent
	)
	glow.Transparency = 0.6
	glow.CanCollide = false
	glow.CanQuery = false
	local light = Instance.new("PointLight")
	light.Color = cfg.GlowColor
	light.Range = 16
	light.Brightness = 2
	light.Parent = glow
end

local function tryUpgrade(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local level = data.ForgeLevel or 0
	if level >= MAX_LEVEL then
		notify(player, "Your weapon is at max level")
		return
	end
	local cost = Forge.LevelCosts[level + 1]
	if not RewardService.spendCoins(player, cost, `forge level {level + 1}`) then
		notify(player, `Need {cost} coins (you have {data.Coins or 0})`)
		return
	end
	data.ForgeLevel = level + 1
	showLevel(player, data.ForgeLevel)
	notify(
		player,
		`Weapon level {data.ForgeLevel}! +{math.round(data.ForgeLevel * Forge.DamagePerLevel * 100)}% damage`
	)
end

-- Low-poly anvil on a stone block, with a fire glow and the upgrade prompt.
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
	model.PrimaryPart = anvil

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ForgePrompt" -- the client rewrites the text per player (cost / level)
	prompt.ObjectText = "Forge"
	prompt.ActionText = "Upgrade weapon"
	prompt.MaxActivationDistance = Forge.PromptDistance
	prompt.HoldDuration = Forge.PromptHoldSeconds
	prompt.RequiresLineOfSight = false
	prompt.Parent = anvil
	prompt.Triggered:Connect(function(player: Player)
		tryUpgrade(player)
	end)
end

-- Damage bonus for the attacking player's forge level.
local function forgeBonus(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local player = info.attackerPlayer
	if not player or target.player ~= nil then -- creatures only, never other players
		return amount
	end
	local data = PlayerData.get(player)
	local level = if data then data.ForgeLevel or 0 else 0
	if level <= 0 then
		return amount
	end
	return amount * (1 + math.min(level, MAX_LEVEL) * Forge.DamagePerLevel)
end

-- Call before PlayerData.start() (it registers onLoaded).
function HubService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Hub"
	folder.Parent = workspace
	buildPortal(folder)
	buildForge(folder)
	HealthService.addDamageModifier("forge", forgeBonus)
	PlayerData.onLoaded(function(player: Player, data)
		showLevel(player, data.ForgeLevel or 0)
	end)
end

return HubService

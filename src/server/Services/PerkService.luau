--!strict
-- Class perks (PerkConfig): the trainer in the start area sells two perks per class; a perk works
-- only while the player plays that class. Effects are one damage modifier + a heal on kills.
-- Trainer prompts are server-side ProximityPrompts (no new remote); the client rewrites their text.
-- Saved in PlayerData.Perks as { ["<Class>.<PerkId>"] = true }. Clients read player attribute
-- "Perks" (comma-separated keys) and the character's "Kit" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PerkConfig = require(ReplicatedStorage.Shared.Config.PerkConfig)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PromptGuard = require(script.Parent.PromptGuard)

local PerkService = {}

local function owned(player: Player): { [string]: boolean }
	local data = PlayerData.get(player)
	local perks = if data then data.Perks else nil
	return if type(perks) == "table" then perks else {}
end

-- The perks this player has for the class they play right now.
local function activePerks(player: Player): { PerkConfig.Perk }
	local class = KitService.getKitName(player)
	local list = PerkConfig.Classes[class]
	local result = {}
	if not list then
		return result
	end
	local mine = owned(player)
	for _, perk in list do
		if mine[`{class}.{perk.Id}`] then
			table.insert(result, perk)
		end
	end
	return result
end

local function publish(player: Player)
	local keys = {}
	for key in owned(player) do
		table.insert(keys, key)
	end
	table.sort(keys)
	player:SetAttribute("Perks", table.concat(keys, ","))
end

local function rootPosition(model: Model?): Vector3?
	if not model then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function isBehind(attacker: Model?, target: Model): boolean
	local from = rootPosition(attacker)
	local root = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
	if not from or not root or not root:IsA("BasePart") then
		return false
	end
	local toAttacker = (from - root.Position) * Vector3.new(1, 0, 1)
	if toAttacker.Magnitude < 0.01 then
		return false
	end
	-- attacker is behind when it stands opposite the way the target faces
	return root.CFrame.LookVector:Dot(toAttacker.Unit) < -0.3
end

local function perkDamage(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo): number
	local attacker = info.attackerPlayer
	if attacker and target.player == nil and target.team == "Creatures" then
		local scale = 1
		for _, perk in activePerks(attacker) do
			if perk.Effect == "DamageDealt" then
				scale += perk.Value
			elseif perk.Effect == "Execute" then
				if target.health / target.maxHealth < (perk.Threshold or 0) then
					scale += perk.Value
				end
			elseif perk.Effect == "Charged" then
				if info.charged then
					scale += perk.Value
				end
			elseif perk.Effect == "LongRange" then
				local from, to = rootPosition(info.attacker), rootPosition(target.model)
				if from and to and (from - to).Magnitude >= (perk.Threshold or math.huge) then
					scale += perk.Value
				end
			elseif perk.Effect == "Behind" then
				if isBehind(info.attacker, target.model) then
					scale += perk.Value
				end
			end
		end
		return amount * scale
	end
	if target.player and info.attackerPlayer == nil and info.attacker then
		local source = HealthService.get(info.attacker)
		if source and source.team ~= "Players" then
			local scale = 1
			for _, perk in activePerks(target.player) do
				if perk.Effect == "DamageTaken" then
					scale -= perk.Value
				end
			end
			return amount * math.max(0.1, scale)
		end
	end
	return amount
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	local player = if info then info.attackerPlayer else nil
	if not player or target.team ~= "Creatures" then
		return
	end
	local character = player.Character
	local me = if character then HealthService.get(character) else nil
	if not me then
		return
	end
	for _, perk in activePerks(player) do
		if perk.Effect == "HealOnKill" then
			HealthService.heal(me.model, me.maxHealth * perk.Value)
		end
	end
end

-- Slot = 1 or 2: the first or second perk of the player's current class.
local function tryBuy(player: Player, slot: number)
	local class = KitService.getKitName(player)
	local list = PerkConfig.Classes[class]
	local perk = if list then list[slot] else nil
	local data = PlayerData.get(player)
	if not perk or not data then
		RewardService.notify(player, "No perks for this class yet")
		return
	end
	local key = `{class}.{perk.Id}`
	if type(data.Perks) ~= "table" then
		data.Perks = {}
	end
	if data.Perks[key] then
		RewardService.notify(player, `You already know {perk.Name}`)
		return
	end
	if not RewardService.spendCoins(player, perk.Cost, `perk {key}`) then
		RewardService.notify(player, `Need {perk.Cost} coins (you have {data.Coins or 0})`)
		return
	end
	data.Perks[key] = true
	publish(player)
	RewardService.report(player, "Upgrade", 1)
	RewardService.notify(player, `{class} learned {perk.Name}: {perk.Text}`)
end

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

-- A low-poly training post with two scrolls (one prompt per perk slot).
local function buildTrainer()
	local cfg = PerkConfig.Trainer
	local hub = workspace:FindFirstChild("Hub")
	if not hub then
		hub = Instance.new("Folder")
		hub.Name = "Hub"
		hub.Parent = workspace
	end
	local model = Instance.new("Model")
	model.Name = "Trainer"
	model.Parent = hub
	local base = cfg.Position
	local post = part(
		"Post",
		Vector3.new(1.2, 6, 1.2),
		CFrame.new(base + Vector3.new(0, 3, 0)),
		Color3.fromRGB(90, 62, 40),
		Enum.Material.Wood,
		model
	)
	model.PrimaryPart = post
	for slot = 1, 2 do
		local scroll = part(
			`Scroll{slot}`,
			Vector3.new(1.6, 2.2, 0.3),
			CFrame.new(base + Vector3.new(if slot == 1 then -1.6 else 1.6, 3.5, 0)),
			if slot == 1 then Color3.fromRGB(230, 215, 170) else Color3.fromRGB(200, 170, 230),
			Enum.Material.SmoothPlastic,
			model
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = `PerkPrompt{slot}` -- the client rewrites the text for the player's class
		prompt.ObjectText = "Trainer"
		prompt.ActionText = `Learn perk {slot}`
		prompt.MaxActivationDistance = cfg.PromptDistance
		prompt.HoldDuration = cfg.PromptHoldSeconds
		prompt.RequiresLineOfSight = false
		prompt.UIOffset = Vector2.new(0, (slot - 1) * 70) -- two prompts on screen, not on top of each other
		prompt.Parent = scroll
		prompt.Triggered:Connect(function(player: Player)
			if not PromptGuard.allow(player, prompt) then
				return
			end
			tryBuy(player, slot)
		end)
	end
end

-- Call after HubService.start() and before PlayerData.start().
-- Asta's fresh run 3.12: 609 coins and nothing to spend them on, while the Trainer's perks (the only
-- coin-only buy early on) were never mentioned. Once a session, when your coins first cover a perk
-- you don't have for the class you play, the notice says where to go.
local nudged: { [Player]: boolean } = {}
local function nudge(player: Player)
	if nudged[player] then
		return
	end
	local coins = player:GetAttribute("Coins")
	local class = KitService.getKitName(player)
	local list = PerkConfig.Classes[class]
	if type(coins) ~= "number" or not list then
		return
	end
	local mine = owned(player)
	for _, perk in list do
		if not mine[`{class}.{perk.Id}`] and coins >= perk.Cost then
			nudged[player] = true
			RewardService.notify(
				player,
				(string.gsub(string.gsub(PerkConfig.Nudge, "{coins}", tostring(perk.Cost)), "{perk}", perk.Name))
			)
			return
		end
	end
end

function PerkService.start()
	buildTrainer()
	Players.PlayerAdded:Connect(function(player: Player)
		player:GetAttributeChangedSignal("Coins"):Connect(function()
			nudge(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		nudged[player] = nil
	end)
	HealthService.addDamageModifier("perks", perkDamage)
	HealthService.onDied(onDied)
	PlayerData.onLoaded(function(player: Player)
		publish(player)
	end)
end

return PerkService

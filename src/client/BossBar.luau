--!strict
-- Boss bar at the top of the screen (Gauche) while a Boss-role creature lives: its name, a
-- health fill with a trailing chip, and a tick at each phase threshold (WaveConfig Phases).
-- Reads only the creature's server-set attributes. Cosmetic only.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.BossBar
local HealthLook = UiConfig.HealthBar

local BossBar = {}

local function bossDef(instance: Instance): (string?, any)
	local typeId = instance:GetAttribute("Creature")
	if type(typeId) ~= "string" then
		return nil, nil
	end
	local def = (WaveConfig.CreatureTypes :: any)[typeId]
	if def and def.Role == "Boss" then
		return typeId, def
	end
	return nil, nil
end

function BossBar.start()
	local gui = UiKit.screen("BossBar")
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, Config.Top)
	holder.Size = UDim2.fromOffset(Config.Width, Config.Height + 26)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	UiKit.scaler(holder)
	local sizeLimit = Instance.new("UISizeConstraint") -- phones: never wider than the screen
	sizeLimit.MaxSize = Vector2.new(Config.Width, math.huge)
	sizeLimit.Parent = holder
	holder.Size = UDim2.new(0.8, 0, 0, Config.Height + 26)

	local nameLabel = UiKit.label(holder, "", 20)
	nameLabel.Size = UDim2.new(1, 0, 0, 24)
	nameLabel.TextColor3 = UiConfig.Theme.TextColor

	local back = UiKit.panel(holder, UDim2.new(1, 0, 0, Config.Height), UDim2.fromOffset(0, 26), Vector2.zero)
	back.BackgroundTransparency = 0.1
	back.ClipsDescendants = true
	UiKit.corner(back, 6)
	local chip = Instance.new("Frame")
	chip.BorderSizePixel = 0
	chip.BackgroundColor3 = Config.ChipColor
	chip.Size = UDim2.fromScale(1, 1)
	chip.Parent = back
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Config.FillColor
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	-- Asta 6 (2.12): the bar had no number, so a hit's effect on a big world boss was hard to read.
	local amount = UiKit.label(back, "", 14, UiConfig.Theme.BodyFont)
	amount.ZIndex = 4
	amount.TextStrokeTransparency = 0.2

	local ticks: { Frame } = {}
	local boss: Model? = nil
	local connections: { RBXScriptConnection } = {}
	local chipTween: Tween? = nil
	-- The wild boss also carries an overhead name tag (WildEliteService "EliteTag"). While this bar
	-- shows its name, that tag is hidden on this client so the name is not shown twice.
	local hiddenTag: BillboardGui? = nil

	local function clear()
		if hiddenTag then
			hiddenTag.Enabled = true
			hiddenTag = nil
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, tick in ticks do
			tick:Destroy()
		end
		table.clear(ticks)
		boss = nil
		holder.Visible = false
	end

	local function track(model: Model)
		local typeId, def = bossDef(model)
		if not typeId or boss == model then
			return
		end
		clear()
		boss = model
		local custom = model:GetAttribute("BossName") -- the open world's mini-boss (WildEliteService)
		nameLabel.Text = if type(custom) == "string" then custom else Config.Names[typeId] or Config.DefaultName
		if model:GetAttribute("WorldBoss") == true then -- the hourly world boss (WorldBossService)
			nameLabel.Text = `{Config.WorldBossPrefix}{nameLabel.Text}`
		end
		-- Open-world boss: sit under the compass / bounty / errand lines instead of over them.
		local top = if model:GetAttribute("WildBoss") then Config.OverworldTop else Config.Top
		holder.Position = UDim2.new(0.5, 0, 0, top)
		if model:GetAttribute("WildBoss") then
			local tag = model:FindFirstChild(Config.WildBossTagName, true)
			if tag and tag:IsA("BillboardGui") then
				tag.Enabled = false
				hiddenTag = tag
			end
		end
		for _, phase in (def.Phases or {}) :: { any } do
			local tick = Instance.new("Frame")
			tick.BorderSizePixel = 0
			tick.BackgroundColor3 = Color3.new(1, 1, 1)
			tick.BackgroundTransparency = 0.2
			tick.AnchorPoint = Vector2.new(0.5, 0)
			tick.Position = UDim2.fromScale(phase.AtFraction, 0)
			tick.Size = UDim2.new(0, 2, 1, 0)
			tick.ZIndex = 3
			tick.Parent = back
			table.insert(ticks, tick)
		end
		local lastRatio = 1
		local function update()
			local health = model:GetAttribute(CombatConfig.HealthAttribute)
			local maxHealth = model:GetAttribute(CombatConfig.MaxHealthAttribute)
			local h = if type(health) == "number" then health else 0
			local m = if type(maxHealth) == "number" and maxHealth > 0 then maxHealth else 1
			local r = math.clamp(h / m, 0, 1)
			holder.Visible = r > 0
			amount.Text = `{math.ceil(math.max(0, h))} / {math.ceil(m)}`
			TweenService:Create(fill, TweenInfo.new(HealthLook.FillTweenSeconds), { Size = UDim2.fromScale(r, 1) })
				:Play()
			if r < lastRatio then
				if chipTween then
					chipTween:Cancel()
				end
				local info = TweenInfo.new(
					HealthLook.ChipTweenSeconds,
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In,
					0,
					false,
					HealthLook.ChipDelaySeconds
				)
				chipTween = TweenService:Create(chip, info, { Size = UDim2.fromScale(r, 1) })
				chipTween:Play()
			else
				chip.Size = UDim2.fromScale(r, 1)
			end
			lastRatio = r
		end
		update()
		table.insert(connections, model:GetAttributeChangedSignal(CombatConfig.HealthAttribute):Connect(update))
		table.insert(connections, model:GetAttributeChangedSignal(CombatConfig.MaxHealthAttribute):Connect(update))
		table.insert(
			connections,
			model.AncestryChanged:Connect(function()
				if not model:IsDescendantOf(game) and boss == model then
					clear()
				end
			end)
		)
	end

	local function onAdded(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		local model = instance :: Model
		if model:GetAttribute("WildBoss") then
			return -- shown only while you are near it (loop below)
		end
		if model:GetAttribute("Creature") ~= nil then
			track(model)
			return
		end
		-- The type attribute can land after the tag: wait for it once.
		local waiting: RBXScriptConnection
		waiting = model:GetAttributeChangedSignal("Creature"):Connect(function()
			waiting:Disconnect()
			track(model)
		end)
	end
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		onAdded(instance)
	end
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(CombatConfig.Tag):Connect(function(instance: Instance)
		if instance == boss then
			clear()
		end
	end)

	-- The open world's mini-boss (attribute WildBoss): its bar shows only while you are near it, and
	-- never replaces an arena boss's bar.
	-- The hourly world boss carries its own (bigger) range in the attribute BarRange.
	local WILD_SHOW, WILD_HIDE = Config.WildShowRange, Config.WildHideRange
	local function showRange(model: Instance): number
		local range = model:GetAttribute("BarRange")
		return if type(range) == "number" then range else WILD_SHOW
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				if boss and boss:GetAttribute("WildBoss") then
					if
						(boss:GetPivot().Position - root.Position).Magnitude
						> showRange(boss) + WILD_HIDE - WILD_SHOW
					then
						clear()
					end
				elseif not boss then
					for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
						if
							instance:IsA("Model")
							and instance:GetAttribute("WildBoss")
							and (instance:GetPivot().Position - root.Position).Magnitude <= showRange(instance)
						then
							track(instance)
							break
						end
					end
				end
			end
		end
	end)
end

return BossBar

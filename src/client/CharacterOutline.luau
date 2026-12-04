--!strict
-- Thin outlines on heroes and townsfolk so they read on a phone (PolishConfig.Outline). Client
-- only. Monsters keep their own red rim (CreatureRim); this module never touches creatures.
-- The line is meant to look drawn, not pasted on: a dark ink tinted by the zone (Style "ZoneInk")
-- or one neutral ink ("Ink"), mostly see-through, fading out with distance, and turning a soft
-- almost gone at night (a light night line read as a sticker edge). Colours fade, never snap.
-- Budget: Roblox draws at most 31 Highlights. This takes only what the creature rims and
-- FlashReserve leave; your own hero first, then the nearest other heroes, then the nearest NPCs.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PolishConfig = require(ReplicatedStorage.Shared.Config.PolishConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local CreatureRim = require(script.Parent.CreatureRim)
local PolishQuality = require(script.Parent.PolishQuality)

local Cfg = PolishConfig.Outline
local NAME = "PolishOutline"

local localPlayer = Players.LocalPlayer

local CharacterOutline = {}

type Candidate = { model: Model, distance: number }

local lines: { [Model]: Highlight } = {}
local inkNow: Color3 = Cfg.Ink

local function inkWanted(): Color3
	if PolishQuality.outlineStyle() == "ZoneInk" then
		local zone = localPlayer:GetAttribute("Zone")
		local ink = if type(zone) == "string" then Cfg.ZoneInk[zone] else nil
		return ink or Cfg.Ink
	end
	return Cfg.Ink
end

-- Outline transparency at this distance from the camera (the close value, 1 at FadeTo). At night
-- the close value rises to NightTransparency, so the line all but goes.
local function fadeAt(distance: number, night: number): number
	local close = Cfg.Transparency + (Cfg.NightTransparency - Cfg.Transparency) * night
	local t = math.clamp((distance - Cfg.FadeFrom) / math.max(Cfg.FadeTo - Cfg.FadeFrom, 1), 0, 1)
	return close + (1 - close) * t
end

local function alive(model: Model): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health > 0
end

local function makeLine(model: Model): Highlight
	local h = Instance.new("Highlight")
	h.Name = NAME
	h.FillTransparency = 1
	h.OutlineColor = inkNow
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = model
	h.Parent = model
	return h
end

local function collect(origin: Vector3, out: { Candidate }, models: { Model })
	for _, model in models do
		if model.Parent and alive(model) then
			local distance = (model:GetPivot().Position - origin).Magnitude
			if distance < Cfg.FadeTo then
				table.insert(out, { model = model, distance = distance })
			end
		end
	end
	table.sort(out, function(a, b): boolean
		return a.distance < b.distance
	end)
end

local function heroModels(): { Model }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

local function npcModels(): { Model }
	local list = {}
	for _, folderName in Cfg.NpcFolders do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in folder:GetChildren() do
				if child:IsA("Model") then
					table.insert(list, child)
				end
			end
		end
	end
	for _, tag in Cfg.NpcTags do
		for _, instance in CollectionService:GetTagged(tag) do
			if instance:IsA("Model") and instance:IsDescendantOf(workspace) then
				table.insert(list, instance)
			end
		end
	end
	return list
end

local function refresh(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local phone = PolishQuality.phone()
	local low = PolishQuality.low()
	local night = TownClock.nightAmount(Lighting.ClockTime)
	local free = math.max(Cfg.HighlightCap - Cfg.FlashReserve - CreatureRim.count(), 0)

	-- Colour: fades toward the wanted ink.
	local fade = math.clamp(dt / math.max(Cfg.ColorFadeSeconds, 0.05), 0, 1)
	inkNow = inkNow:Lerp(inkWanted(), fade)

	local want: { [Model]: number } = {} -- model -> outline transparency
	local function take(candidates: { Candidate }, max: number)
		for index = 1, math.min(#candidates, max) do
			if free <= 0 then
				return
			end
			local c = candidates[index]
			if want[c.model] == nil then
				want[c.model] = fadeAt(c.distance, night)
				free -= 1
			end
		end
	end

	if PolishQuality.outlineStyle() ~= "Off" and not PolishQuality.off() then
		local me = localPlayer.Character
		if me and me.Parent and alive(me) then
			take({ { model = me, distance = (me:GetPivot().Position - origin).Magnitude } }, 1)
		end
		if not low then
			local heroes: { Candidate } = {}
			collect(origin, heroes, heroModels())
			take(heroes, (if phone then Cfg.Heroes.MaxPhone else Cfg.Heroes.Max) - 1)
			local npcs: { Candidate } = {}
			collect(origin, npcs, npcModels())
			take(npcs, if phone then Cfg.Npcs.MaxPhone else Cfg.Npcs.Max)
		end
	end

	for model, transparency in want do
		local h = lines[model]
		if not h or h.Parent == nil then
			h = makeLine(model)
			lines[model] = h
		end
		local line = h :: Highlight
		if line.OutlineColor ~= inkNow then
			line.OutlineColor = inkNow
		end
		if math.abs(line.OutlineTransparency - transparency) > 0.01 then
			line.OutlineTransparency = transparency
		end
	end
	for model, h in lines do
		if want[model] == nil then
			h:Destroy()
			lines[model] = nil
		end
	end
end

function CharacterOutline.start()
	if not Cfg.Enabled then
		return
	end
	inkNow = inkWanted()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(Cfg.RefreshSeconds)
			local now = os.clock()
			refresh(now - last)
			last = now
		end
	end)
end

return CharacterOutline

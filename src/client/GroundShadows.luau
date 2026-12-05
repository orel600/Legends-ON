--!strict
-- Blob shadows under monsters, bosses, NPCs, townsfolk, pets and loot (GroundShadowConfig). Phones at
-- low graphics quality draw no real shadows, so everything looked like it floated. Heroes have their
-- own blob (HeroShadow). Client only, local parts.
-- Cost: one pick of the nearest models every PickSeconds, then per frame one ground ray per picked
-- model that moved (standing NPCs and loot cast none). Disc pairs are pooled and reused.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GroundShadowConfig = require(ReplicatedStorage.Shared.Config.GroundShadowConfig)

local Cfg = GroundShadowConfig

local GroundShadows = {}

type Blob = { core: Part, rim: Part }

type Entry = {
	target: Instance, -- a Model or a BasePart
	kind: GroundShadowConfig.Kind,
	anchor: BasePart?,
	diameter: number,
	foot: number, -- studs from the anchor down to the bottom of the model
	measuredAt: number,
	remeasured: boolean,
	blob: Blob?,
	lastFrom: Vector3?,
	hitY: number,
	hitAt: Vector3?,
	hitNormal: Vector3,
	hit: boolean,
}

local entries: { [Instance]: Entry } = {}
local picked: { Entry } = {}
local pool: { Blob } = {}
local folder: Folder
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local filterDirty = true
local extraIgnore: { [Instance]: boolean } = {} -- invisible parts a ray stopped on (barriers, hitboxes)
local limits = Cfg.Pc
local lastPick = -math.huge

local HIDDEN = CFrame.new(0, -10000, 0)

local function disc(): Part
	local part = Instance.new("Part")
	part.Name = "GroundShadow"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.02, 1, 1)
	part.Color = Color3.new(0, 0, 0)
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = HIDDEN
	part.Parent = folder
	return part
end

local function takeBlob(): Blob
	local blob = table.remove(pool)
	if blob then
		return blob
	end
	return { core = disc(), rim = disc() }
end

local function release(entry: Entry)
	local blob = entry.blob
	if blob then
		blob.core.Transparency, blob.rim.Transparency = 1, 1
		blob.core.CFrame, blob.rim.CFrame = HIDDEN, HIDDEN
		table.insert(pool, blob)
		entry.blob = nil
	end
end

local function findAnchor(target: Instance): BasePart?
	if target:IsA("BasePart") then
		return target
	end
	if not target:IsA("Model") then
		return nil
	end
	local root = target:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	if target.PrimaryPart then
		return target.PrimaryPart
	end
	local best: BasePart? = nil
	local bestVolume = -1
	for _, d in target:GetDescendants() do
		if d:IsA("BasePart") then
			local s = d.Size
			local volume = s.X * s.Y * s.Z
			if volume > bestVolume then
				best, bestVolume = d, volume
			end
		end
	end
	return best
end

-- Footprint and foot height, from the model's box (cached: a box is not cheap every frame).
local function measure(entry: Entry)
	local target = entry.target
	local anchor = findAnchor(target)
	entry.anchor = anchor
	entry.measuredAt = os.clock()
	if not anchor then
		return
	end
	local box: CFrame, size: Vector3
	if target:IsA("Model") then
		box, size = target:GetBoundingBox()
	else
		box, size = anchor.CFrame, anchor.Size
	end
	local kind = entry.kind
	entry.diameter = math.clamp(math.max(size.X, size.Z) * kind.Scale, kind.Min, kind.Max)
	entry.foot = math.max(0, anchor.Position.Y - (box.Position.Y - size.Y / 2))
end

local function isHero(target: Instance): boolean
	return target:IsA("Model") and Players:GetPlayerFromCharacter(target) ~= nil
end

local function add(target: Instance, kindName: string)
	if entries[target] or isHero(target) then
		return
	end
	if not target:IsA("Model") and not target:IsA("BasePart") then
		return
	end
	local kind = Cfg.Kinds[kindName]
	if not kind then
		return
	end
	entries[target] = {
		target = target,
		kind = kind,
		anchor = nil,
		diameter = kind.Min,
		foot = 0,
		measuredAt = -math.huge,
		remeasured = false,
		blob = nil,
		lastFrom = nil,
		hitY = 0,
		hitAt = nil,
		hitNormal = Vector3.yAxis,
		hit = false,
	}
	filterDirty = true
end

local function remove(target: Instance)
	local entry = entries[target]
	if entry then
		release(entry)
		entries[target] = nil
		filterDirty = true
	end
end

local function rebuildFilter()
	local list: { Instance } = { folder }
	for target in entries do
		table.insert(list, target)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	for part in extraIgnore do
		if part.Parent then
			table.insert(list, part)
		else
			extraIgnore[part] = nil
		end
	end
	params.FilterDescendantsInstances = list
	filterDirty = false
end

local function pick(eye: Vector3)
	local now = os.clock()
	local range = limits.Range
	local near: { { entry: Entry, d: number } } = {}
	for target, entry in entries do
		if not target.Parent then
			continue
		end
		local anchor = entry.anchor
		if not anchor or not anchor.Parent then
			measure(entry)
			anchor = entry.anchor
		elseif not entry.remeasured and now - entry.measuredAt >= Cfg.RemeasureSeconds then
			entry.remeasured = true
			measure(entry)
			anchor = entry.anchor
		end
		if anchor then
			local d = (anchor.Position - eye).Magnitude
			if d <= range then
				table.insert(near, { entry = entry, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local keep: { [Entry]: boolean } = {}
	table.clear(picked)
	for i = 1, math.min(#near, limits.MaxCount) do
		local entry = near[i].entry
		keep[entry] = true
		table.insert(picked, entry)
	end
	for _, entry in entries do
		if entry.blob and not keep[entry] then
			release(entry)
		end
	end
end

-- One ground ray from the anchor down. A ray that stops on an invisible part (a barrier, a hitbox)
-- ignores that part from then on and casts again once.
local function cast(entry: Entry, from: Vector3)
	local depth = entry.foot + entry.kind.MaxDrop + 0.5
	for _ = 1, 2 do
		local result = workspace:Raycast(from, Vector3.new(0, -depth, 0), params)
		if not result then
			entry.hit = false
			return
		end
		local part = result.Instance
		if part:IsA("BasePart") and part.Transparency >= 0.95 then
			extraIgnore[part] = true
			rebuildFilter()
			continue
		end
		entry.hit = true
		entry.hitAt = result.Position
		entry.hitNormal = result.Normal
		entry.hitY = result.Position.Y
		return
	end
	entry.hit = false
end

local function place(entry: Entry, eye: Vector3)
	local anchor = entry.anchor
	if not anchor or not anchor.Parent then
		release(entry)
		return
	end
	local from = anchor.Position
	local last = entry.lastFrom
	if not last or (from - last).Magnitude > Cfg.RecastStuds then
		entry.lastFrom = from
		cast(entry, from)
	end
	local at = entry.hitAt
	if not entry.hit or not at then
		release(entry)
		return
	end
	local kind = entry.kind
	-- height of the model's bottom above the ground: 0 standing, more in a jump or flight
	local height = math.max(0, from.Y - entry.foot - entry.hitY)
	local high = math.clamp(height / kind.MaxDrop, 0, 1)
	local far = math.clamp(((from - eye).Magnitude - (limits.Range - Cfg.FadeStuds)) / Cfg.FadeStuds, 0, 1)
	local fade = math.max(high, far)
	if fade >= 1 then
		release(entry)
		return
	end
	local blob = entry.blob
	if not blob then
		blob = takeBlob()
		entry.blob = blob
	end
	local ground = Vector3.new(from.X, at.Y, from.Z)
	local normal = entry.hitNormal
	local base = ground + normal * Cfg.Lift
	local cf = CFrame.new(base, base + normal) * CFrame.Angles(0, math.rad(90), 0)
	local d = entry.diameter * (1 - (1 - Cfg.HighShrink) * high)
	local rimD = d * Cfg.RimScale
	blob.core.Size = Vector3.new(0.02, d, d)
	blob.rim.Size = Vector3.new(0.02, rimD, rimD)
	blob.core.CFrame = cf
	blob.rim.CFrame = cf * CFrame.new(-0.005, 0, 0)
	local strength = kind.Strength * (1 - fade)
	blob.core.Transparency = 1 - (1 - Cfg.CoreTransparency) * strength
	blob.rim.Transparency = 1 - (1 - Cfg.RimTransparency) * strength
end

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	if filterDirty then
		rebuildFilter()
	end
	local now = os.clock()
	if now - lastPick >= Cfg.PickSeconds then
		lastPick = now
		pick(eye)
	end
	for _, entry in picked do
		if entries[entry.target] == entry then
			place(entry, eye)
		end
	end
end

local function watchTag(tag: string, kindName: string)
	for _, target in CollectionService:GetTagged(tag) do
		add(target, kindName)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(target: Instance)
		add(target, kindName)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
end

local function watchFolder(root: Instance, kindName: string)
	for _, child in root:GetChildren() do
		add(child, kindName)
	end
	root.ChildAdded:Connect(function(child: Instance)
		add(child, kindName)
	end)
	root.ChildRemoved:Connect(remove)
end

function GroundShadows.start()
	if not Cfg.Enabled then
		return
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		limits = Cfg.Phone
	end
	folder = Instance.new("Folder")
	folder.Name = "GroundShadowsLocal"
	folder.Parent = workspace

	for tag, kindName in Cfg.Sources.Tags do
		watchTag(tag, kindName)
	end
	for name, kindName in Cfg.Sources.Folders do
		local existing = workspace:FindFirstChild(name)
		if existing then
			watchFolder(existing, kindName)
		end
	end
	workspace.ChildAdded:Connect(function(child: Instance)
		local kindName = Cfg.Sources.Folders[child.Name]
		if kindName and child:IsA("Folder") then
			watchFolder(child, kindName)
		end
	end)
	-- a character that spawns after being tagged elsewhere is never a blob here (HeroShadow owns it)
	Players.PlayerAdded:Connect(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			remove(character)
			filterDirty = true
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character: Model)
			remove(character)
			filterDirty = true
		end)
	end

	RunService.RenderStepped:Connect(step)
end

return GroundShadows

--!strict
-- The VFX library runtime (client only, cosmetic). Any game system plays a library effect by name:
--
--   local VfxLibrary = require(<Client>.VFX.Library.VfxLibrary)
--   local fx = VfxLibrary.Play("EnergyImpact", hitPos, { Color = "Storm", Scale = 1.2, Normal = hitNormal })
--   VfxLibrary.SetColor(fx, Color3.fromRGB(255, 40, 60))   -- palette name, Color3 or a role table
--   VfxLibrary.SetScale(fx, 1.5); VfxLibrary.SetIntensity(fx, 0.6)
--   VfxLibrary.Stop(fx, 0.2)                               -- fade out over 0.2 s, then cleaned up
--   VfxLibrary.Cleanup(fx)                                 -- remove now
--
-- Effects are data (src/shared/VFXLibrary/<Category>/*.luau), drawn by the layer drivers (Layers.luau) under
-- the performance manager (Budget.luau). One render-step loop drives every live effect; each effect cleans
-- itself up after its last layer. Nothing is sent to the server and nothing replicates: call Play on each
-- client from the event that already reaches it (the CombatEvents the class kits listen to).
--
-- This wraps, not replaces, the class kits (WarriorFX, TankFX, ArcherFX, MageFX, AssassinFX): those are
-- approved 1:1 ports of the picks and stay as they are. New effects and the reusable pieces go here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Registry = require(ReplicatedStorage.Shared.VFXLibrary.Registry)
local Types = require(ReplicatedStorage.Shared.VFXLibrary.Types)
local Budget = require(script.Parent.Budget)
local Layers = require(script.Parent.Layers)

export type Handle = Layers.Handle

export type Options = {
	Color: any?, -- palette name (VFXLibraryConfig.Palettes), a Color3, or a { Dark, Rim, Core, Accent } table
	Scale: number?, -- size multiplier (default 1)
	Intensity: number?, -- 0..1.5: brightness, counts, shake and post strength (default 1)
	TimeScale: number?, -- >1 plays faster (default 1)
	Normal: Vector3?, -- the surface normal at the impact (default up)
	Owner: Instance?, -- who caused it (kept for callers; the class kits' per-owner caps live there)
	Priority: number?, -- overrides the effect's Priority
	Sound: boolean?, -- false = no sound layer (default true)
	Shake: boolean?, -- false = no camera shake (default true)
	Post: boolean?, -- false = no screen grade / invert (default true)
	Seed: number?, -- same seed = same random layout (side-by-side videos)
}

type Live = {
	handle: Handle,
	pending: { Types.Layer },
	items: { { item: Layers.Item, start: number, life: number } },
	t: number,
	priority: number,
	born: number,
	fading: number?, -- seconds the fade lasts, while Stop fades it
	fadeLeft: number,
}

local VfxLibrary = {}

local live: { Live } = {}
local byHandle: { [Handle]: Live } = {}
local folder: Folder? = nil
local wake: () -> () -- binds the render step while effects are live (defined after step)

local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "VFXLibrary"
	f.Parent = workspace
	folder = f
	return f
end

-- A palette from a name, a Color3 (one colour -> the four roles) or a role table.
function VfxLibrary.palette(value: any): { [string]: Color3 }
	if type(value) == "string" and Cfg.Palettes[value] then
		return table.clone(Cfg.Palettes[value])
	elseif typeof(value) == "Color3" then
		local h, s, v = value:ToHSV()
		return {
			Rim = value,
			Dark = Color3.fromHSV(h, math.min(1, s + 0.2), 0.06),
			Core = value:Lerp(Color3.new(1, 1, 1), 0.85),
			Accent = Color3.fromHSV((h + 0.08) % 1, s, math.min(1, v + 0.1)),
		}
	elseif type(value) == "table" then
		local base = table.clone(Cfg.Palettes[Cfg.DefaultPalette])
		for role, c in value do
			if typeof(c) == "Color3" then
				base[role] = c
			end
		end
		return base
	end
	return table.clone(Cfg.Palettes[Cfg.DefaultPalette])
end

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude

-- The floor under `at` (characters and the library's own parts ignored): position and colour.
local function floorUnder(at: Vector3): (Vector3?, Color3?)
	local ignore: { Instance } = { fxFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	floorParams.FilterDescendantsInstances = ignore
	-- (training dummies and enemies are not player characters: step through anything that is a creature)
	local hit = workspace:Raycast(at + Vector3.yAxis * 3, Vector3.yAxis * -16, floorParams)
	local tries = 0
	while hit and tries < 6 do
		local model = hit.Instance:FindFirstAncestorWhichIsA("Model")
		local creature = false
		while model and model ~= workspace do
			if model:FindFirstChildWhichIsA("Humanoid") or string.find(string.lower(model.Name), "dummy", 1, true) then
				creature = true
				break
			end
			model = model.Parent and model.Parent:FindFirstAncestorWhichIsA("Model")
		end
		if not creature then
			break
		end
		table.insert(ignore, hit.Instance)
		floorParams.FilterDescendantsInstances = ignore
		hit = workspace:Raycast(at + Vector3.yAxis * 3, Vector3.yAxis * -16, floorParams)
		tries += 1
	end
	if not hit then
		return nil, nil
	end
	local c = if hit.Instance:IsA("BasePart") then hit.Instance.Color else nil
	if hit.Instance:IsA("Terrain") then
		local ok, tc = pcall(function()
			return workspace.Terrain:GetMaterialColor(hit.Material)
		end)
		c = if ok then tc else nil
	end
	return hit.Position, c
end

-- Removes an effect now (all its instances, lights released).
function VfxLibrary.Cleanup(handle: Handle?)
	if not handle then
		return
	end
	local entry = byHandle[handle]
	if not entry then
		return
	end
	byHandle[handle] = nil
	for _, it in entry.items do
		pcall(it.item.destroy)
	end
	entry.items = {}
	entry.pending = {}
	handle.folder:Destroy()
	local i = table.find(live, entry)
	if i then
		table.remove(live, i)
	end
end

-- Plays `name` at `where` (a position, or a CFrame whose UpVector is the normal). nil = culled / over budget.
function VfxLibrary.Play(name: string, where: Vector3 | CFrame, options: Options?): Handle?
	local effect = Registry[name]
	if not effect then
		warn(`[VfxLibrary] no effect named {name}`)
		return nil
	end
	local o: Options = options or {}
	local origin: CFrame
	if typeof(where) == "CFrame" then
		origin = where
	else
		local pos = where :: Vector3
		local n = if o.Normal and o.Normal.Magnitude > 0.01 then o.Normal.Unit else Vector3.yAxis
		local ref = if math.abs(n.Y) < 0.95 then Vector3.yAxis else Vector3.zAxis
		local right = ref:Cross(n).Unit
		origin = CFrame.fromMatrix(pos, right, n)
	end
	local range, distance = Budget.range(origin.Position)
	if range == "cull" then
		return nil
	end
	local priority = o.Priority or effect.Priority or 1
	if #live >= Budget.maxActive() then
		local oldest: Live? = nil
		for _, entry in live do
			if entry.priority <= priority and (not oldest or entry.born < oldest.born) then
				oldest = entry
			end
		end
		if not oldest then
			return nil
		end
		VfxLibrary.Cleanup(oldest.handle)
	end
	local tier, tierScale = Budget.tier()
	if range == "lite" or Budget.overParticles() then
		tier, tierScale = 1, math.min(tierScale, 0.5)
	end
	local floor, floorColor = floorUnder(origin.Position)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = fxFolder()
	local anchor = Instance.new("Part")
	anchor.Name = "Anchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = origin
	anchor.Parent = f
	local handle: Handle = {
		name = name,
		effect = effect,
		origin = origin,
		floor = floor,
		floorColor = floorColor,
		scale = o.Scale or 1,
		intensity = o.Intensity or 1,
		timeScale = o.TimeScale or 1,
		palette = VfxLibrary.palette(o.Color or effect.Palette),
		tier = tier,
		tierScale = tierScale,
		folder = f,
		anchor = anchor,
		near = distance <= Cfg.Budget.PostStuds,
		allowSound = o.Sound ~= false,
		allowShake = o.Shake ~= false,
		allowPost = o.Post ~= false,
		fadeMul = 1,
		partsLeft = Budget.maxParts(),
		rng = Random.new(o.Seed or math.floor(os.clock() * 1000) % 1000003),
	}
	local pending: { Types.Layer } = {}
	for _, layer in effect.Layers do
		if (layer.Tier or 1) <= tier then
			table.insert(pending, layer)
		end
	end
	table.sort(pending, function(a, b)
		return (a.At or 0) < (b.At or 0)
	end)
	local entry: Live = {
		handle = handle,
		pending = pending,
		items = {},
		t = 0,
		priority = priority,
		born = os.clock(),
		fading = nil,
		fadeLeft = 0,
	}
	table.insert(live, entry)
	byHandle[handle] = entry
	wake()
	return handle
end

-- Fades an effect out over `fade` seconds (default 0.15) and cleans it up; no new layer starts.
function VfxLibrary.Stop(handle: Handle?, fade: number?)
	local entry = if handle then byHandle[handle] else nil
	if not entry then
		return
	end
	entry.pending = {}
	local seconds = math.max(0, fade or 0.15)
	if seconds == 0 then
		VfxLibrary.Cleanup(entry.handle)
		return
	end
	entry.fading = seconds
	entry.fadeLeft = seconds
end

function VfxLibrary.SetColor(handle: Handle?, value: any)
	local entry = if handle then byHandle[handle] else nil
	if not entry then
		return
	end
	entry.handle.palette = VfxLibrary.palette(value)
	for _, it in entry.items do
		if it.item.recolor then
			it.item.recolor()
		end
	end
end

function VfxLibrary.SetScale(handle: Handle?, scale: number)
	local entry = if handle then byHandle[handle] else nil
	if entry then
		entry.handle.scale = math.max(0.05, scale)
	end
end

function VfxLibrary.SetIntensity(handle: Handle?, intensity: number)
	local entry = if handle then byHandle[handle] else nil
	if entry then
		entry.handle.intensity = math.clamp(intensity, 0, 2)
	end
end

function VfxLibrary.isPlaying(handle: Handle?): boolean
	return handle ~= nil and byHandle[handle] ~= nil
end

-- Names of every effect in the registry (QA menus, docs).
function VfxLibrary.names(): { string }
	local list = {}
	for name in Registry do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

function VfxLibrary.stats(): { [string]: number }
	local s = Budget.stats()
	s.active = #live
	return s
end

local stepBound = false
local function step(dt: number)
	for i = #live, 1, -1 do
		local entry = live[i]
		if not entry then
			continue
		end
		local h = entry.handle
		entry.t += dt * h.timeScale
		if entry.fading then
			entry.fadeLeft -= dt
			h.fadeMul = math.max(0, entry.fadeLeft / entry.fading)
		end
		-- start the layers whose time has come
		while #entry.pending > 0 and (entry.pending[1].At or 0) <= entry.t do
			local layer = table.remove(entry.pending, 1) :: Types.Layer
			local ok, item = pcall(Layers.start, h, layer, layer.Life)
			if ok and item then
				table.insert(entry.items, { item = item, start = layer.At or 0, life = layer.Life })
			elseif not ok and RunService:IsStudio() then
				warn(`[VfxLibrary] {h.name} {layer.Kind}: {item}`)
			end
		end
		-- drive the live layers, drop the finished ones
		for j = #entry.items, 1, -1 do
			local it = entry.items[j]
			local seconds = entry.t - it.start
			local k = math.clamp(seconds / it.life, 0, 1)
			if seconds < it.life and it.item.update then
				local ok, err = pcall(it.item.update :: any, k, seconds)
				if not ok and RunService:IsStudio() then
					warn(`[VfxLibrary] {h.name}: {err}`)
				end
			end
			if seconds >= it.life + (it.item.linger or 0) then
				pcall(it.item.destroy)
				table.remove(entry.items, j)
			end
		end
		if (#entry.pending == 0 and #entry.items == 0) or (entry.fading and entry.fadeLeft <= 0) then
			VfxLibrary.Cleanup(h)
		end
	end
	if #live == 0 and stepBound then
		-- nothing live: no per-frame work until the next Play (wake)
		stepBound = false
		RunService:UnbindFromRenderStep("VfxLibrary")
	end
end

-- after the camera (CameraNudge takes its offset back off before the camera scripts run)
wake = function()
	if not stepBound then
		stepBound = true
		RunService:BindToRenderStep("VfxLibrary", Enum.RenderPriority.Camera.Value + 3, step)
	end
end

-- Loads the textures and meshes of the named effects (all when nil) so the first play is on time.
function VfxLibrary.Preload(names: { string }?)
	local ContentProvider = game:GetService("ContentProvider")
	local ids: { any } = {} -- texture ids, and Sound instances for the audio (a raw audio id string is
	-- fetched as an image and warns)
	local seen: { [string]: boolean } = {}
	for _, name in names or VfxLibrary.names() do
		local effect = Registry[name]
		if not effect then
			continue
		end
		for _, layer in effect.Layers do
			local id = if layer.Texture then Layers.texture(layer.Texture) else ""
			local sound = if layer.Sound then Cfg.Sounds[layer.Sound] else nil
			if id ~= "" and not seen[id] then
				seen[id] = true
				table.insert(ids, id)
			end
			if sound and sound ~= "" and not seen[sound] then
				seen[sound] = true
				local preload = Instance.new("Sound")
				preload.SoundId = sound
				table.insert(ids, preload)
			end
		end
	end
	task.spawn(function()
		Layers.loadMeshes()
		if #ids > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(ids)
			end)
			for _, item in ids do
				if typeof(item) == "Instance" then
					item:Destroy()
				end
			end
		end
	end)
end

function VfxLibrary.start()
	VfxLibrary.Preload()
	-- (the render step is bound only while an effect is live: wake() on Play, unbound when the last ends)
	require(script.Parent.Bindings).start(VfxLibrary)
	if RunService:IsStudio() then
		require(script.Parent.LibraryTest).start(VfxLibrary)
	end
end

return VfxLibrary

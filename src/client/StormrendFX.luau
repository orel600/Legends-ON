--!strict
-- Stormrend client VFX (warrior sword). Purely visual and local: nothing here deals damage, sends
-- anything or changes the server. Driven by the server's AttackStarted events, so it works the same
-- for keyboard, touch and gamepad.
--   * Live arcs: a few neon zig-zags crawl over each visible sword, re-laid UpdateHz times a second
--     (not every frame), only within Arcs.MaxDistance of the camera; more during an attack ("surge").
--   * Swings: the sword itself swings on its grip weld (the static character model has no arm
--     animation): Windup frames over the action's windup, Strike frames over its active time, back.
--   * VFX Studio emitters (StormrendConfig.VFX; Shared.VFX.CombatKit) at the moment the hit lands:
--     VFXSlash on Storm Slash, VFXBolt on Thunder Lunge / Skybreaker (VFXImpact at hits: CombatVFX).
--   * The old code-made bursts per flavour (capped at MaxFxParts) only with VFX.CodeBursts on (off).
-- Flavours: WarriorCombo1..n-1 = Storm Slash, the last combo step = Skybreaker (the finisher),
-- WarriorSpecial = Thunder Lunge, WarriorCharge = Arc Cyclone.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local HeroPose = require(script.Parent.HeroPose)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local SlashArc = require(script.Parent.SlashArc)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)
local BenchmarkRetint = require(ReplicatedStorage.Shared.BenchmarkRetint)

local COL = StormrendConfig.Colors
-- the purple core under the benchmark look becomes the kit's retint colour (BenchmarkRetint)
local function core(): Color3
	return BenchmarkRetint.color("Warrior", COL.Core)
end
local ArcSettings = StormrendConfig.Arcs
local GRIP_WELD = "WeaponGrip"

-- VFX Studio emitters per flavour (StormrendConfig.VFX).
local VFX = StormrendConfig.VFX
type StudioDef = { Emitter: string, Hook: string?, Count: number, Tune: { Size: number, Fade: number }? }
local STUDIO_FOR: { [string]: StudioDef } = {
	StormSlash = VFX.Slash,
	ThunderLunge = VFX.Bolt,
	Skybreaker = VFX.Bolt,
}

type Arc = { parts: { Part }, points: { Vector3 }, life: number, wait: number, width: number, color: Color3 }
type Sword = {
	model: Model,
	owner: Model,
	handle: BasePart,
	weld: Weld?,
	restC0: CFrame,
	edge: { Vector3 },
	tip: Vector3,
	core: Vector3,
	trail: Trail?,
	light: PointLight?,
	lightBase: number,
	arcs: { Arc },
	surgeUntil: number,
	swing: Tween?,
	swingToken: number,
	stopDebt: number, -- hit-stop seconds the swing's frame loop still has to wait out
	swingLive: number?, -- the token of the swing whose frame loop is running (nil = none)
	charging: boolean,
	stateConnection: RBXScriptConnection?,
	gearConnection: RBXScriptConnection?,
	lookConnections: { RBXScriptConnection },
	hookRest: { [Attachment]: CFrame }, -- the handle's attachments as built (restored when the gear look goes)
	tipRest: Vector3,
	coreRest: Vector3,
}

local StormrendFX = {}

local rng = Random.new()
local swords: { [Model]: Sword } = {} -- by sword model
local byOwner: { [Model]: Sword } = {}
local gripTweens: { [Sword]: Tween } = setmetatable({}, { __mode = "k" }) :: any -- clip-grip blends
local chargeStateChanged: (Sword) -> ()
local emitOnHook: (Sword, StudioDef) -> ()
local restEmitter: (Sword, StudioDef) -> ()
local openWorld: (Sword) -> boolean
local carryC0: (Sword) -> CFrame
local fxFolder: Folder -- bursts (counted against MaxFxParts)
local arcFolder: Folder -- the swords' pooled arc parts (not counted)

-- ── helpers ────────────────────────────────────────────────────────────

-- An Armory sword model (GearService, attribute GearLook, model GearSwordLook welded to the handle at
-- GearConfig.HeldRotationDegrees) replaces Stormrend's look. Its REST glow (emitters, lightning arcs)
-- stays off, but the strike's trail and bursts stay on (Nir 2.12: a found sword swung with no trail
-- and no slash at all): the handle's hooks and trail points move onto the worn blade, client side only.
local REST_DEFS = { VFX.Sparks, VFX.Haze, VFX.CoreEmbers, VFX.PommelEmbers }
local GEAR_LOOK = "GearSwordLook"

local function gearOn(sword: Sword): boolean
	return sword.model:GetAttribute("GearLook") ~= nil
end

-- The worn blade in handle space: unit direction grip -> tip and its length (nil: no model yet).
local function gearBlade(sword: Sword): (Vector3?, number)
	local look = sword.model:FindFirstChild(GEAR_LOOK)
	if not look or not look:IsA("Model") then
		return nil, 0
	end
	local cf, size = look:GetBoundingBox()
	local axis = if size.X >= size.Y and size.X >= size.Z
		then cf.RightVector * size.X
		elseif size.Y >= size.Z then cf.UpVector * size.Y
		else cf.LookVector * size.Z
	local grip = sword.handle.Position
	local a, b = cf.Position + axis * 0.5, cf.Position - axis * 0.5
	local tip = if (a - grip).Magnitude >= (b - grip).Magnitude then a else b
	local local_ = sword.handle.CFrame:PointToObjectSpace(tip)
	if local_.Magnitude < 1 then
		return nil, 0
	end
	return local_.Unit, local_.Magnitude
end

local function applyGearLook(sword: Sword)
	local on = gearOn(sword)
	for _, def in REST_DEFS do
		local hook = if def.Hook then sword.handle:FindFirstChild(def.Hook) else nil
		local emitter = if hook then hook:FindFirstChild(def.Emitter) else nil
		if emitter and emitter:IsA("ParticleEmitter") then
			emitter.Enabled = not on
		end
	end
	-- Stormrend's blade runs +Y from the grip, tipRest long: map that onto the worn blade.
	local dir, length = gearBlade(sword)
	local map = CFrame.identity
	local scale = 1
	if on and dir then
		map = CFrame.fromRotationBetweenVectors(Vector3.yAxis, dir)
		scale = length / math.max(sword.tipRest.Magnitude, 0.5)
	end
	for att, rest in sword.hookRest do
		if att.Parent then
			att.CFrame = map * (rest - rest.Position + rest.Position * scale)
		end
	end
	sword.tip = map * (sword.tipRest * scale)
	sword.core = map * (sword.coreRest * scale)
end

local function fxCount(): number
	return #fxFolder:GetChildren()
end

local function neon(
	size: Vector3,
	cf: CFrame,
	color: Color3,
	life: number,
	goal: { [string]: any }?,
	shape: Enum.PartType?
)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = fxFolder
	if goal then
		TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	end
	Debris:AddItem(p, life + 0.05)
end

local function bolt(a: Vector3, b: Vector3, segments: number, width: number, color: Color3, life: number)
	if fxCount() + segments > StormrendConfig.MaxFxParts then
		return
	end
	local prev, spread = a, (a - b).Magnitude * 0.06
	for i = 1, segments do
		local nxt = if i == segments
			then b
			else a:Lerp(b, i / segments) + Vector3.new(
				rng:NextNumber(-1, 1),
				rng:NextNumber(-1, 1),
				rng:NextNumber(-1, 1)
			) * spread
		local d = (nxt - prev).Magnitude
		neon(
			Vector3.new(width, width, d + width),
			CFrame.lookAt((prev + nxt) / 2, nxt),
			color,
			life,
			{ Transparency = 1, Size = Vector3.new(0.01, 0.01, d) }
		)
		prev = nxt
	end
end

local function ring(position: Vector3, color: Color3, diameter: number, life: number, thick: number)
	if fxCount() >= StormrendConfig.MaxFxParts then
		return
	end
	neon(
		Vector3.new(thick, 2, 2),
		CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		life,
		{ Size = Vector3.new(0.05, diameter, diameter), Transparency = 1 },
		Enum.PartType.Cylinder
	)
end

local function burst(position: Vector3, color: Color3, size: number, life: number)
	if fxCount() >= StormrendConfig.MaxFxParts then
		return
	end
	neon(
		Vector3.one,
		CFrame.new(position),
		color,
		life,
		{ Size = Vector3.one * size, Transparency = 1 },
		Enum.PartType.Ball
	)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end

local function groundBelow(owner: Model, position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { owner, fxFolder, arcFolder }
	local hit = workspace:Raycast(position, Vector3.new(0, -8, 0), params)
	return if hit then hit.Position else position - Vector3.new(0, 3, 0)
end

local function ownerRoot(sword: Sword): BasePart?
	local root = sword.owner:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- ── registry ───────────────────────────────────────────────────────────

local function register(model: Model, owner: Model)
	local handle = model.PrimaryPart
	if not handle or swords[model] then
		return
	end
	local edge: { Vector3 } = {}
	local names: { string } = {}
	for _, child in handle:GetChildren() do
		if child:IsA("Attachment") and string.sub(child.Name, 1, 8) == "ArcPoint" then
			table.insert(names, child.Name)
		end
	end
	table.sort(names)
	for _, name in names do
		table.insert(edge, (handle:FindFirstChild(name) :: Attachment).Position)
	end
	local tipAtt = handle:FindFirstChild("TrailTip")
	local coreAtt = handle:FindFirstChild("CoreAttachment")
	local lightAtt = handle:FindFirstChild("BladeLight")
	local weld = handle:FindFirstChild(GRIP_WELD)
	local trail = handle:FindFirstChild("BladeTrail")
	local light = if lightAtt then lightAtt:FindFirstChildOfClass("PointLight") else nil
	local arcs: { Arc } = {}
	for _ = 1, ArcSettings.SurgeCount do
		local parts: { Part } = {}
		for _ = 1, ArcSettings.Segments do
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Transparency = 1
			p.Size = Vector3.new(0.05, 0.05, 0.1)
			p.Parent = arcFolder
			table.insert(parts, p)
		end
		table.insert(
			arcs,
			{ parts = parts, points = {}, life = 0, wait = rng:NextNumber(0, 0.3), width = 0.04, color = COL.Bolt }
		)
	end
	local sword: Sword = {
		model = model,
		owner = owner,
		handle = handle,
		weld = if weld and weld:IsA("Weld") then weld else nil,
		restC0 = if weld and weld:IsA("Weld") then weld.C0 else CFrame.identity,
		edge = edge,
		tip = if tipAtt and tipAtt:IsA("Attachment") then tipAtt.Position else Vector3.yAxis * 4,
		core = if coreAtt and coreAtt:IsA("Attachment") then coreAtt.Position else Vector3.yAxis,
		trail = if trail and trail:IsA("Trail") then trail else nil,
		light = light,
		lightBase = if light then light.Brightness else 0,
		arcs = arcs,
		surgeUntil = 0,
		swing = nil,
		swingToken = 0,
		stopDebt = 0,
		swingLive = nil,
		charging = false,
		stateConnection = nil,
		gearConnection = nil,
		lookConnections = {},
		hookRest = {},
		tipRest = Vector3.zero,
		coreRest = Vector3.zero,
	}
	sword.tipRest = sword.tip
	sword.coreRest = sword.core
	for _, d in handle:GetChildren() do
		if d:IsA("Attachment") then
			sword.hookRest[d] = d.CFrame
		end
	end
	swords[model] = sword
	byOwner[owner] = sword
	-- VFX Studio emitters running at rest on the blade
	restEmitter(sword, VFX.Sparks)
	restEmitter(sword, VFX.Haze)
	restEmitter(sword, VFX.CoreEmbers)
	restEmitter(sword, VFX.PommelEmbers)
	sword.gearConnection = model:GetAttributeChangedSignal("GearLook"):Connect(function()
		applyGearLook(sword)
	end)
	-- the server parents the worn model just after setting the attribute: re-fit when it lands / goes
	-- (and again as the look's parts stream in: a partial box would fit the hooks to a stub blade)
	local refitQueued = false
	local function refit()
		if not refitQueued then
			refitQueued = true
			task.delay(0.1, function()
				refitQueued = false
				if swords[sword.model] then
					applyGearLook(sword)
				end
			end)
		end
	end
	local lookParts: RBXScriptConnection? = nil
	local function lookChanged(child: Instance)
		if child.Name == GEAR_LOOK then
			if lookParts then
				lookParts:Disconnect()
				lookParts = nil
			end
			if child.Parent == model then
				lookParts = child.DescendantAdded:Connect(refit)
				table.insert(sword.lookConnections, lookParts :: RBXScriptConnection)
			end
			refit()
		end
	end
	local existingLook = model:FindFirstChild(GEAR_LOOK)
	if existingLook then
		lookChanged(existingLook)
	end
	table.insert(sword.lookConnections, model.ChildAdded:Connect(lookChanged))
	table.insert(sword.lookConnections, model.ChildRemoved:Connect(lookChanged))
	applyGearLook(sword)
	-- The charge hold reads the replicated ActionState (no new remotes).
	sword.stateConnection = owner:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		chargeStateChanged(sword)
	end)
	if sword.weld then
		sword.weld.C0 = carryC0(sword) -- a rigged hero carries the blade ready (no-op otherwise)
	end
	chargeStateChanged(sword)
end

local function unregister(sword: Sword)
	if sword.stateConnection then
		sword.stateConnection:Disconnect()
	end
	if sword.gearConnection then
		sword.gearConnection:Disconnect()
	end
	for _, c in sword.lookConnections do
		c:Disconnect()
	end
	for _, arc in sword.arcs do
		for _, p in arc.parts do
			p:Destroy()
		end
	end
	swords[sword.model] = nil
	if byOwner[sword.owner] == sword then
		byOwner[sword.owner] = nil
	end
end

-- Finds Stormrends on every character (cheap: once a second).
local function scan()
	for model, sword in swords do
		if not model:IsDescendantOf(workspace) then
			unregister(sword)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local weapons = if character then character:FindFirstChild("KitWeapon") else nil
		local model = if weapons then weapons:FindFirstChild(StormrendConfig.ModelName) else nil
		if character and model and model:IsA("Model") then
			register(model, character)
		end
	end
end

-- ── live arcs ──────────────────────────────────────────────────────────

local function jag(a: Vector3, b: Vector3, amp: number, bulge: Vector3): { Vector3 }
	local segments = ArcSettings.Segments
	local points = { a }
	for s = 1, segments - 1 do
		local t = s / segments
		local k = math.sin(t * math.pi)
		local jitter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * amp
		table.insert(points, a:Lerp(b, t) + jitter * k + bulge * k)
	end
	table.insert(points, b)
	return points
end

local function spawnArc(sword: Sword, arc: Arc, surge: boolean)
	local scale = StormrendConfig.Scale
	local boost = if surge then 1.8 else 1
	local amp = 0.1 * scale * boost
	local edge = sword.edge
	local k = rng:NextNumber()
	arc.color = COL.Bolt
	if k < 0.6 and #edge > 1 then
		local a = edge[rng:NextInteger(1, #edge)]
		local b = edge[rng:NextInteger(1, #edge)]
		for _ = 1, 6 do
			if a ~= b and (a - b).Magnitude < 1.3 * scale then
				break
			end
			b = edge[rng:NextInteger(1, #edge)]
		end
		local bulge = if a.X * b.X > 0
			then Vector3.new(math.sign(a.X) * rng:NextNumber(0.1, 0.3), 0, rng:NextNumber(-0.1, 0.1)) * scale * boost
			else Vector3.new(0, 0, (if rng:NextNumber() < 0.5 then 1 else -1) * rng:NextNumber(0.15, 0.3)) * scale
		arc.points = jag(a, b, amp, bulge)
	elseif k < 0.85 then
		local b = sword.tip
			+ Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0.3, 0.9), rng:NextNumber(-0.6, 0.6))
				* scale
				* boost
		arc.points = jag(sword.tip, b, amp, Vector3.zero)
	elseif #edge > 0 then
		arc.color = core()
		local b = edge[rng:NextInteger(1, math.max(1, math.floor(#edge / 3)))]
		arc.points = jag(sword.core, b, amp, Vector3.new(0, 0, 0.2 * scale))
	end
	arc.width = rng:NextNumber(0.03, 0.06) * scale * boost
	arc.life = rng:NextNumber(0.05, 0.12)
end

local function updateArcs(dt: number)
	local camera = workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else Vector3.zero
	local now = os.clock()
	for _, sword in swords do
		local handle = sword.handle
		local visible = handle:IsDescendantOf(workspace)
			and (handle.Position - cameraPosition).Magnitude <= ArcSettings.MaxDistance
			and handle.LocalTransparencyModifier < 0.5 -- your own sword, hidden in first person
			and sword.model:GetAttribute("GearLook") == nil -- an Armory sword model replaces the look
			and not WarriorFX.stormBlade(sword.owner) -- (the Storm kit's own crackle rides this blade, WarriorStorm)
		local surge = now < sword.surgeUntil
		local cf = handle.CFrame
		for index, arc in sword.arcs do
			local enabled = visible and index <= (if surge then ArcSettings.SurgeCount else ArcSettings.Count)
			if arc.life > 0 then
				arc.life -= dt
				if arc.life <= 0 then
					arc.wait = if surge then rng:NextNumber(0, 0.05) else rng:NextNumber(0.03, 0.3)
				end
			else
				arc.wait -= dt
				if arc.wait <= 0 and enabled then
					spawnArc(sword, arc, surge)
				end
			end
			local show = enabled and arc.life > 0
			for s, p in arc.parts do
				local a, b = arc.points[s], arc.points[s + 1]
				if show and a and b then
					local w0, w1 = cf * a, cf * b
					local d = (w1 - w0).Magnitude
					p.Size = Vector3.new(arc.width, arc.width, d + arc.width)
					p.CFrame = CFrame.lookAt((w0 + w1) / 2, w1)
					p.Color = if s % 3 == 0 then COL.White else arc.color
					p.Transparency = 0
				elseif p.Transparency ~= 1 then
					p.Transparency = 1
				end
			end
		end
	end
end

-- ── swings ─────────────────────────────────────────────────────────────

type Frame = { Rotation: Vector3, Offset: Vector3 }

local function degrees(v: Vector3?): CFrame
	local d = v or Vector3.zero
	return CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
end

-- The weld C0 at rest: a rigged hero's carry hold (ModelSwapConfig RigCarryRotationDegrees), else the
-- grip the server welded (restC0, the hold the attack clips were authored for). The server's proxy
-- sits at grip * A (A = RigGripRotationDegrees) and the weapon at proxy * offset, so the carry hold
-- grip * C * offset is A^-1 * C * restC0 in proxy space (the offset cancels out).
function carryC0(sword: Sword): CFrame
	local visual = sword.owner:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return sword.restC0
	end
	local entries = ModelSwapConfig.WeaponAttach[sword.owner:GetAttribute("Kit") :: string? or ""]
	for _, entry in entries or {} do
		if entry.Weapon == StormrendConfig.ModelName and entry.RigCarryRotationDegrees then
			local turn = entry.RigCarryRotationDegrees
			local root = sword.owner:FindFirstChild("HumanoidRootPart")
			-- (the run turn was fitted to the kit's own run; on the shared run the arm holds the idle
			-- ready-pose (SteadyArms.HoldFromIdle), so the idle turn fits)
			local held = AnimationConfig.RunClip > 0
				and AnimationConfig.SteadyArms.HoldFromIdle[sword.owner:GetAttribute("Kit") :: string? or ""]
					== true
			if entry.RigCarryRunRotationDegrees and not held and root and root:IsA("BasePart") then
				local v = root.AssemblyLinearVelocity
				if Vector2.new(v.X, v.Z).Magnitude >= AnimationConfig.RigCarryRunSpeed then
					turn = entry.RigCarryRunRotationDegrees
				end
			end
			return degrees(entry.RigGripRotationDegrees):Inverse() * degrees(turn) * sword.restC0
		end
	end
	return sword.restC0
end

local function frameCFrame(frame: Frame, mirror: boolean): CFrame
	local r = frame.Rotation
	local o = frame.Offset
	local sign = if mirror then -1 else 1
	return CFrame.new(o.X * sign, o.Y, o.Z) * CFrame.Angles(math.rad(r.X), math.rad(r.Y * sign), math.rad(r.Z * sign))
end

local function swing(sword: Sword, flavour: string, windup: number, strike: number, mirror: boolean, noTrail: boolean?)
	local weld = sword.weld
	local plan = (StormrendConfig.Swings :: { [string]: any })[flavour]
	if not weld or not plan then
		return
	end
	sword.swingToken += 1
	local token = sword.swingToken
	if sword.swing then
		sword.swing:Cancel()
	end
	sword.stopDebt = 0 -- a stale hit-stop from an earlier swing never delays this one
	sword.swingLive = token
	task.spawn(function()
		local function play(frames: { Frame }, total: number, linear: boolean): boolean
			local each = math.max(total / #frames, 1 / 60)
			local style = if linear then Enum.EasingStyle.Linear else Enum.EasingStyle.Quad
			for _, frame in frames do
				if sword.swingToken ~= token or not weld.Parent then
					return false
				end
				local tween = TweenService:Create(
					weld,
					TweenInfo.new(each, style, Enum.EasingDirection.Out),
					{ C0 = sword.restC0 * frameCFrame(frame, mirror) }
				)
				sword.swing = tween
				tween:Play()
				task.wait(each)
				-- A hit-stop paused this frame's tween: wait it out too, so the next frame (e.g. Arc
				-- Cyclone's spin) does not cut the pause short.
				if sword.stopDebt > 0 then
					local debt = sword.stopDebt
					sword.stopDebt = 0
					task.wait(debt)
				end
			end
			return true
		end
		if not play(plan.Windup, math.max(windup, 0.06), false) then
			if sword.swingLive == token then
				sword.swingLive = nil
			end
			return
		end
		if sword.trail and not openWorld(sword) and not noTrail then
			sword.trail.Enabled = true
		end
		local struck = play(plan.Strike, math.max(strike, StormrendConfig.StrikeMinSeconds), true)
		if sword.swingLive == token then
			sword.swingLive = nil
		end
		if sword.trail and sword.swingToken == token then
			sword.trail.Enabled = false
		end
		if struck and sword.swingToken == token and weld.Parent then
			local back = TweenService:Create(
				weld,
				TweenInfo.new(StormrendConfig.ReturnSeconds, Enum.EasingStyle.Sine),
				{ C0 = carryC0(sword) }
			)
			sword.swing = back
			back:Play()
		end
	end)
end

-- Charging (held): wind the blade back and surge the arcs; released or cancelled: back to rest
-- unless an attack swing took over (it cancels this by its own token).
function chargeStateChanged(sword: Sword)
	local weld = sword.weld
	local charging = sword.owner:GetAttribute(CombatConfig.ActionStateAttribute) == "Charging"
	if charging == sword.charging then
		return
	end
	sword.charging = charging
	if not weld then
		return
	end
	-- WarriorFX plays the charge: the blade still winds back (motion), but no legacy arc surge.
	local surge = not WarriorFX.owns(sword.owner, "WarriorCharge")
	local hold = StormrendConfig.ChargeHold
	sword.swingToken += 1
	if sword.swing then
		sword.swing:Cancel()
	end
	if charging and (CharacterAnimator.playsState(sword.owner, "Charging") or HeroPose.drives(sword.owner)) then
		if surge then
			sword.surgeUntil = math.huge -- the arcs surge; the charge clip moves the arm, no weld wind-back
		end
		if carryC0(sword) == sword.restC0 then
			weld.C0 = sword.restC0 -- (a rigged carry hold: followCarry blends it by the charge clips)
		end
		return
	end
	if charging then
		if surge then
			sword.surgeUntil = math.huge
		end
		local tween = TweenService:Create(
			weld,
			TweenInfo.new(hold.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ C0 = sword.restC0 * frameCFrame({ Rotation = hold.Rotation, Offset = hold.Offset }, false) }
		)
		sword.swing = tween
		tween:Play()
	else
		sword.surgeUntil = os.clock()
		local token = sword.swingToken
		task.delay(0.05, function() -- the release's own swing (AttackStarted) usually arrives first
			if sword.swingToken == token and weld.Parent then
				local back =
					TweenService:Create(weld, TweenInfo.new(StormrendConfig.ReturnSeconds), { C0 = carryC0(sword) })
				sword.swing = back
				back:Play()
			end
		end)
	end
end

-- ── bursts per flavour ─────────────────────────────────────────────────

local function tipWorld(sword: Sword): Vector3
	return sword.handle.CFrame * sword.tip
end

-- Outside Orel's arena the crescent (SlashArc) replaces the Trail and the VFXSlash sprite.
function openWorld(sword: Sword): boolean
	local root = ownerRoot(sword)
	return root ~= nil and not SkillSlots.inArena(root.Position)
end

local function crescent(sword: Sword, seconds: number, restartBefore: number?)
	local c = StormrendConfig.Crescent
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - sword.handle.Position).Magnitude > c.MaxDistance then
		return -- too far to read on a phone: skip the beams
	end
	-- a found sword's longer blade swept a wider band across the face (Asta 2.12): the band follows the
	-- worn blade's direction at Stormrend's own length
	local reach = if sword.tip.Magnitude > 0
		then sword.tip.Unit * math.min(sword.tip.Magnitude, sword.tipRest.Magnitude)
		else sword.tip
	local inset = if reach.Magnitude > 0 then reach.Unit * c.TipInset else Vector3.zero
	SlashArc.follow(function(): (Vector3?, Vector3?, Vector3?)
		if not swords[sword.model] or not sword.handle.Parent then
			return nil, nil, nil
		end
		local chest = sword.owner:FindFirstChild("UpperTorso") or sword.owner:FindFirstChild("Torso")
		local root = ownerRoot(sword)
		local pivot = if chest and chest:IsA("BasePart")
			then chest.Position
			elseif root then root.Position + Vector3.yAxis
			else nil
		local headPart = sword.owner:FindFirstChild("Head")
		local head = if headPart and headPart:IsA("BasePart")
			then headPart.Position
			elseif pivot then pivot + Vector3.yAxis * 1.5
			else nil
		return sword.handle.CFrame * (reach - inset), pivot, head
	end, seconds + c.ExtraSeconds, c, restartBefore)
end

local BURSTS: { [string]: (Sword, Vector3?) -> () } = {}

BURSTS.StormSlash = function(sword: Sword)
	local root = ownerRoot(sword)
	if not root then
		return
	end
	local b = StormrendConfig.Bursts.StormSlash
	local forward = flat(root.CFrame.LookVector)
	bolt(
		tipWorld(sword),
		root.Position + forward * b.BoltReach - Vector3.new(0, 2.5, 0),
		5,
		b.BoltWidth,
		COL.Bolt,
		b.Life
	)
end

BURSTS.ThunderLunge = function(sword: Sword, start: Vector3?)
	local root = ownerRoot(sword)
	if not root then
		return
	end
	local b = StormrendConfig.Bursts.ThunderLunge
	local stop = root.Position
	local from = start or (stop - flat(root.CFrame.LookVector) * 6)
	bolt(from, stop, 8, b.BoltWidth, COL.Bolt, b.Life)
	bolt(from + Vector3.new(0, 0.6, 0), stop + Vector3.new(0, 0.6, 0), 8, b.BoltWidth * 0.4, core(), b.Life + 0.1)
	ring(groundBelow(sword.owner, stop) + Vector3.new(0, 0.1, 0), COL.Bolt, b.RingDiameter, 0.3, 0.25)
end

BURSTS.ArcCyclone = function(sword: Sword)
	local root = ownerRoot(sword)
	if not root then
		return
	end
	local b = StormrendConfig.Bursts.ArcCyclone
	local centre = root.Position
	for i = 1, b.Bolts do
		local angle = (i / b.Bolts) * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = centre + out * 1.5
		bolt(
			from,
			from + out * b.BoltReach + Vector3.new(0, rng:NextNumber(-1, 1), 0),
			4,
			0.12,
			if i % 2 == 0 then core() else COL.Bolt,
			0.18
		)
	end
	local ground = groundBelow(sword.owner, centre)
	ring(ground + Vector3.new(0, 0.1, 0), COL.Bolt, b.RingDiameter, 0.4, 0.3)
	ring(ground + Vector3.new(0, 0.2, 0), core(), b.RingDiameter * 0.7, 0.5, 0.2)
end

BURSTS.Skybreaker = function(sword: Sword)
	local root = ownerRoot(sword)
	if not root then
		return
	end
	local b = StormrendConfig.Bursts.Skybreaker
	local tip = tipWorld(sword)
	local sky = tip + Vector3.new(rng:NextNumber(-4, 4), b.SkyHeight, rng:NextNumber(-4, 4))
	bolt(sky, tip, 10, 0.5, COL.White, 0.35)
	bolt(sky, tip, 10, 0.2, core(), 0.45)
	burst(tip, COL.Bolt, 6, 0.3)
	local ground = groundBelow(sword.owner, root.Position + flat(root.CFrame.LookVector) * 3)
	ring(ground + Vector3.new(0, 0.1, 0), COL.Bolt, b.RingDiameter, 0.5, 0.4)
	ring(ground + Vector3.new(0, 0.2, 0), core(), b.RingDiameter * 0.7, 0.6, 0.25)
	for i = 1, b.RainBolts do
		task.delay(i * 0.07, function()
			local angle, distance = rng:NextNumber(0, math.pi * 2), rng:NextNumber(2, b.RainRadius)
			local q = ground + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
			bolt(q + Vector3.new(0, b.SkyHeight * 0.8, 0), q, 8, 0.3, if i % 2 == 0 then core() else COL.Bolt, 0.3)
			ring(q + Vector3.new(0, 0.1, 0), COL.Bolt, 6, 0.35, 0.2)
		end)
	end
end

-- ── attacks ────────────────────────────────────────────────────────────

local function flavourFor(actionId: string): (string?, boolean)
	if actionId == "WarriorSpecial" then
		return "ThunderLunge", false
	elseif actionId == "WarriorCharge" then
		return "ArcCyclone", false
	end
	local step = tonumber(string.match(actionId, "^WarriorCombo(%d+)$"))
	if step then
		local action = Actions.get(actionId)
		if action and action.ComboNext == nil then
			return "Skybreaker", false -- the finisher
		end
		return "StormSlash", step % 2 == 0
	end
	return nil, false
end

local function onAttack(attacker: Model, actionId: string)
	local sword = byOwner[attacker]
	local action = Actions.get(actionId)
	if not sword or not action then
		return
	end
	local flavour, mirror = flavourFor(actionId)
	if not flavour then
		return
	end
	-- WarriorFX plays this action's effects (WarriorFXConfig.UseNew): only the blade's grip and
	-- motion run here, no surge light, trail, crescent or bursts.
	local quiet = WarriorFX.owns(attacker, actionId)
	local windup = action.Windup
	local strike = action.Active
	local total = windup + math.max(strike, StormrendConfig.StrikeMinSeconds) + StormrendConfig.ReturnSeconds
	if not quiet then
		sword.surgeUntil = os.clock() + total
	end
	local light = if quiet then nil else sword.light
	if light then
		light.Brightness = sword.lightBase * StormrendConfig.SurgeLightMultiplier
		task.delay(total, function()
			if light.Parent and os.clock() >= sword.surgeUntil then
				light.Brightness = sword.lightBase
			end
		end)
	end
	if CharacterAnimator.playsAttack(attacker, actionId) or HeroPose.drives(attacker, actionId) then
		-- The attack clip (or HeroPose on the plain R15 avatar) swings the arm (ARI: the clips assume no extra swing): the blade stays at its
		-- grip rest; only the trail follows the strike.
		sword.swingToken += 1
		sword.swingLive = nil
		if sword.swing then
			sword.swing:Cancel()
			sword.swing = nil
		end
		local weld = sword.weld
		local running = gripTweens[sword]
		if running then
			running:Cancel()
			gripTweens[sword] = nil
		end
		if weld then
			local clipGrip = AnimationConfig.PlainClipGrip[sword.owner:GetAttribute("Kit") :: string? or ""]
			local carry = carryC0(sword)
			local hasVisual = sword.owner:FindFirstChild(ModelSwapConfig.VisualName) ~= nil
			-- (a rigged hero with a carry hold: followCarry blends the blade by the clips' weight, every
			-- frame, so nothing is set here)
			local carried = hasVisual and carry ~= sword.restC0
			if carried then
				gripTweens[sword] = nil
			elseif not clipGrip or hasVisual or not CharacterAnimator.playsAttack(attacker, actionId) then
				weld.C0 = carry -- = restC0 unless a rigged hero carries the blade
			elseif clipGrip then
				-- (a chained clip swing eases on from the hold it is in: no snap to rest in between)
				-- Orel's clips on the plain avatar: hold the blade the way they were authored (blade
				-- forward and 45 deg down, edges front / back), not the R15 grip HeroPose swings with
				-- (Asta 3, 3.12: the tip pointed behind the back for the whole cut). Back after the swing.
				local blade, edge = clipGrip.Blade.Unit, clipGrip.Edge.Unit
				local held = CFrame.fromMatrix(sword.restC0.Position, edge, blade, edge:Cross(blade))
				local blend = AnimationConfig.PlainClipGripBlendSeconds
				local into = TweenService:Create(weld, TweenInfo.new(math.min(blend, windup * 0.5)), { C0 = held })
				gripTweens[sword] = into
				into:Play()
				local token = sword.swingToken
				-- Back only once the combo has stopped: the next hit's swing cancels this (token), so a
				-- chain stays in the hold instead of turning back and forth (Asta 3: hit 2's wrist flick).
				task.delay(windup + strike + action.Recovery + AnimationConfig.PlainClipGripHoldSeconds, function()
					if sword.swingToken == token and sword.weld == weld then
						-- eased back, not snapped (Asta 3, 3.12: the tip jumped 5 studs in one frame)
						local back = TweenService:Create(weld, TweenInfo.new(blend), { C0 = sword.restC0 })
						gripTweens[sword] = back
						back:Play()
					end
				end)
			end
		end
		local trail = if openWorld(sword) or quiet then nil else sword.trail
		if trail then
			local token = sword.swingToken
			task.delay(windup, function()
				if sword.swingToken == token then
					trail.Enabled = true
				end
			end)
			task.delay(windup + math.max(strike, StormrendConfig.StrikeMinSeconds), function()
				if sword.swingToken == token then
					trail.Enabled = false
				end
			end)
		end
	else
		swing(sword, flavour, windup, strike, mirror, quiet) -- fallback: no clip for this action
	end
	if quiet then
		return
	end
	local open = openWorld(sword)
	if open then
		local strikeSeconds = math.max(strike, StormrendConfig.StrikeMinSeconds)
		local from = windup
		local restartBefore: number? = nil
		if CharacterAnimator.playsAttack(attacker, actionId) then
			-- Orel's clips sweep the blade through the end of the windup and into the recovery, not
			-- only the 0.1 s strike (Asta 3, 3.12: hit 1 drew a small stub, hit 3's arc trailed off
			-- where the blade had been). Follow the whole cut; the crescent samples the real blade tip.
			local c = StormrendConfig.Crescent
			from = windup * (1 - c.ClipLeadShare)
			strikeSeconds = windup * c.ClipLeadShare + strike + c.ClipTailSeconds
			-- the clip's back-swing comes first: a reversal before mid-strike restarts the arc there
			restartBefore = windup * c.ClipLeadShare + strike * 0.5
		end
		task.delay(from, function()
			if swords[sword.model] then
				crescent(sword, strikeSeconds, restartBefore)
			end
		end)
	end
	local root = ownerRoot(sword)
	local start = if root then root.Position else nil
	local run = BURSTS[flavour]
	task.delay(windup + HeroPose.midStrikeDelay(attacker, actionId), function() -- blade in front
		if swords[sword.model] then
			if VFX.CodeBursts then
				run(sword, start)
			end
			local studio = STUDIO_FOR[flavour]
			-- out here the crescent is the slash; a found sword skips the bolt sprite (it hung ~0.4 s, Asta)
			if studio and not (open and (studio == VFX.Slash or (studio == VFX.Bolt and gearOn(sword)))) then
				emitOnHook(sword, studio)
			end
			-- The strike's burst (any flavour): sparks, haze and embers on top of their faint rest rate.
			emitOnHook(sword, VFX.Sparks)
			emitOnHook(sword, VFX.Haze)
			emitOnHook(sword, VFX.CoreEmbers)
			emitOnHook(sword, VFX.PommelEmbers)
		end
	end)
end

-- ── VFX Studio emitters ───────────────────────────────────────────────

local function template(name: string): ParticleEmitter?
	local folder = ReplicatedStorage.Shared:FindFirstChild("VFX")
	local kit = if folder then folder:FindFirstChild(VFX.Kit) else nil
	local emitter = if kit then kit:FindFirstChild(name) else nil
	return if emitter and emitter:IsA("ParticleEmitter") then emitter else nil
end

-- One local clone per hook, reused: emitters stay as authored (Enabled off), we only :Emit().
function emitOnHook(sword: Sword, def: StudioDef)
	local hook = if def.Hook then sword.handle:FindFirstChild(def.Hook) else nil
	if not hook or not hook:IsA("Attachment") then
		return
	end
	local existing = hook:FindFirstChild(def.Emitter)
	if existing and existing:IsA("ParticleEmitter") then
		existing:Emit(def.Count)
		return
	end
	local source = template(def.Emitter)
	if source then
		local emitter = source:Clone()
		emitter.Parent = hook
		emitter:Emit(def.Count)
	end
end

-- A VFX Studio emitter at rest: a clone on its hook, Enabled at its authored Rate (no code tuning).
function restEmitter(sword: Sword, def: StudioDef)
	local hook = if def.Hook then sword.handle:FindFirstChild(def.Hook) else nil
	if not hook or not hook:IsA("Attachment") or hook:FindFirstChild(def.Emitter) then
		return
	end
	local source = template(def.Emitter)
	if source then
		local emitter = source:Clone()
		emitter.Enabled = not gearOn(sword) -- as authored (the persisted copies are Enabled too)
		local tune = def.Tune
		if tune then -- v5: this sword's clone only (the shared CombatKit template is untouched)
			local size = {}
			for _, k in emitter.Size.Keypoints do
				table.insert(size, NumberSequenceKeypoint.new(k.Time, k.Value * tune.Size, k.Envelope * tune.Size))
			end
			emitter.Size = NumberSequence.new(size)
			local fade = {}
			for _, k in emitter.Transparency.Keypoints do
				table.insert(fade, NumberSequenceKeypoint.new(k.Time, 1 - (1 - k.Value) * (1 - tune.Fade), k.Envelope))
			end
			emitter.Transparency = NumberSequence.new(fade)
		end
		emitter.Parent = hook
	end
end

-- Hit-stop (HitFeedback, client only): freezes THIS owner's sword swing tween and the emitters on
-- the sword for `seconds`, then resumes them. Cosmetic; nothing else is paused.
function StormrendFX.hitStop(owner: Model, seconds: number)
	local sword = byOwner[owner]
	if not sword then
		return
	end
	-- MAX 17.11: the hit often lands on a frame boundary (no tween Playing that instant), so the frame
	-- loop owes the pause whenever a swing is in progress, not only while a tween plays.
	if sword.swingLive ~= nil and sword.swingLive == sword.swingToken then
		sword.stopDebt += seconds
	end
	local tween = sword.swing
	if tween and tween.PlaybackState == Enum.PlaybackState.Playing then
		tween:Pause()
		task.delay(seconds, function()
			if sword.swing == tween and tween.PlaybackState == Enum.PlaybackState.Paused then
				tween:Play()
			end
		end)
	end
	for _, emitter in sword.handle:GetDescendants() do
		if emitter:IsA("ParticleEmitter") and emitter.TimeScale > 0 then
			local scale = emitter.TimeScale
			emitter.TimeScale = 0
			task.delay(seconds, function()
				if emitter.Parent then
					emitter.TimeScale = scale
				end
			end)
		end
	end
end

-- Every frame, for a rigged hero with a carry hold: the blade sits between the carry hold and the
-- attack hold (restC0, the one the clips were authored for) by how much an attack / skill / charge /
-- guard clip drives the body (CharacterAnimator.clipWeight), smoothed. A legacy code swing (no clip)
-- owns the weld while it runs.
local function followCarry(dt: number)
	local k = 1 - math.exp(-dt / AnimationConfig.RigCarrySmoothSeconds)
	for _, sword in swords do
		local weld = sword.weld
		if not weld or sword.swingLive ~= nil then
			continue
		end
		local carry = carryC0(sword)
		if carry == sword.restC0 then
			continue
		end
		local target = carry:Lerp(sword.restC0, CharacterAnimator.clipWeight(sword.owner))
		weld.C0 = weld.C0:Lerp(target, k)
	end
end

function StormrendFX.start()
	local folder = Instance.new("Folder")
	folder.Name = "StormrendFXLocal" -- created by this client: nobody else sees these parts
	local bursts = Instance.new("Folder")
	bursts.Name = "Bursts"
	bursts.Parent = folder
	local arcs = Instance.new("Folder")
	arcs.Name = "Arcs"
	arcs.Parent = folder
	folder.Parent = workspace
	fxFolder = bursts
	arcFolder = arcs

	task.spawn(function()
		while true do
			scan()
			task.wait(1)
		end
	end)

	local accumulated = 0
	RunService.RenderStepped:Connect(function(dt: number)
		followCarry(dt)
		accumulated += dt
		local step = 1 / ArcSettings.UpdateHz
		if accumulated >= step then
			updateArcs(accumulated)
			accumulated = 0
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind ~= "AttackStarted" then
			return -- hit impacts for every kit: CombatVFX
		end
		local attacker, actionId = payload.attacker, payload.actionId
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
			if byOwner[attacker] == nil then
				scan() -- a sword attached since the last scan
			end
			onAttack(attacker, actionId)
		end
	end)
end

return StormrendFX

--!strict
-- The assassin's Smoke (special) look (Asta 2.12: it was a big pale disc on the ground and nobody
-- could tell what it did). Client only, every client, purely visual, open world only (Orel's arena
-- keeps its own look). Driven by the AreaMarker the server already sends (fx = "Smoke"):
--   * a smoke bomb: a dark violet puff bursts out and billows over the area, thinning out by the end
--   * violet sparks at the burst (reads as a trick, not dust)
--   * Vanish: while the caster is untargetable (attribute UntargetableUntil) the hero turns ghostly
--     for every client (LocalTransparencyModifier), and pops back with a small puff

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)

local AssassinSmokeFX = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKS = "rbxasset://textures/particles/sparkles_main.dds"
local DARK = Color3.fromRGB(52, 44, 70)
local LIGHT = Color3.fromRGB(120, 105, 150)
local VIOLET = Color3.fromRGB(190, 120, 255)
local GHOST = 0.65 -- how see-through the vanished hero is
local PUFF = 46 -- particles in the burst
local LINGER_RATE = 10 -- per second while the cloud lasts

local function emitterPart(at: Vector3, radius: number): (Part, Attachment)
	local part = Instance.new("Part")
	part.Name = "SmokeBomb"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(radius * 1.2, 1, radius * 1.2)
	part.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	part.Parent = workspace
	local holder = Instance.new("Attachment")
	holder.Parent = part
	return part, holder
end

local function smoke(holder: Instance, speed: NumberRange, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(DARK, LIGHT)
	e.LightInfluence = 0.4
	e.Rate = 0
	e.Speed = speed
	e.SpreadAngle = Vector2.new(180, 30) -- out sideways, a little up
	e.EmissionDirection = Enum.NormalId.Top
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(0.4, size),
		NumberSequenceKeypoint.new(1, size * 1.3),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Drag = 3
	e.Acceleration = Vector3.new(0, 1.5, 0)
	e.Parent = holder
	return e
end

local function sparks(holder: Instance, count: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKS
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), VIOLET)
	e.LightEmission = 1
	e.Rate = 0
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.25, 0.45)
	e.Size = NumberSequence.new(0.5, 0)
	e.Drag = 4
	e.Parent = holder
	e:Emit(count)
end

-- A short puff on one spot (the reappear).
local function puff(at: Vector3)
	local part, holder = emitterPart(at, 2)
	smoke(holder, NumberRange.new(4, 8), 3, 0.7):Emit(14)
	sparks(holder, 8)
	Debris:AddItem(part, 1.2)
end

-- The vanished hero turns ghostly until UntargetableUntil passes (camera scripts reset the local
-- player's own modifier each frame, so it is re-applied after the camera every frame).
local ghosts: { [Model]: number } = {}

local function ghostParts(character: Model, amount: number)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.LocalTransparencyModifier = math.max(d.LocalTransparencyModifier, amount)
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = math.max(d.LocalTransparencyModifier, amount)
		end
	end
end

local function clearGhost(character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
end

local function watchGhost(caster: Model)
	local untilTime = caster:GetAttribute("UntargetableUntil")
	if type(untilTime) ~= "number" or untilTime <= workspace:GetServerTimeNow() then
		return
	end
	ghosts[caster] = untilTime
end

function AssassinSmokeFX.drawsArea(payload: { [string]: any }): boolean
	local position = payload.position
	return payload.fx == "Smoke" and typeof(position) == "Vector3" and not SkillSlots.inArena(position)
end

function AssassinSmokeFX.onArea(payload: { [string]: any })
	if not AssassinSmokeFX.drawsArea(payload) then
		return
	end
	local at, radius, seconds = payload.position, payload.radius, payload.duration
	if typeof(at) ~= "Vector3" or type(radius) ~= "number" or type(seconds) ~= "number" then
		return
	end
	local part, holder = emitterPart(at, radius)
	local burst = smoke(holder, NumberRange.new(radius * 1.2, radius * 2.2), 5, 1.6)
	burst:Emit(PUFF)
	sparks(holder, 18)
	-- the cloud keeps billowing (thinner and thinner) while it lasts
	local linger = smoke(holder, NumberRange.new(1, 3), 4.5, 1.4)
	linger.Shape = Enum.ParticleEmitterShape.Box
	linger.Rate = LINGER_RATE
	task.delay(seconds * 0.5, function()
		linger.Rate = LINGER_RATE * 0.4
	end)
	task.delay(seconds, function()
		linger.Enabled = false
	end)
	Debris:AddItem(part, seconds + 2)
	local caster = payload.caster
	if typeof(caster) == "Instance" and caster:IsA("Model") then
		task.defer(watchGhost, caster) -- the status attribute replicates with (or right after) the marker
		task.delay(0.15, watchGhost, caster)
	end
end

function AssassinSmokeFX.start()
	RunService:BindToRenderStep("AssassinSmokeGhost", Enum.RenderPriority.Camera.Value + 2, function()
		if next(ghosts) == nil then
			return
		end
		local now = workspace:GetServerTimeNow()
		for character, untilTime in ghosts do
			local current = character:GetAttribute("UntargetableUntil")
			if type(current) == "number" and current > untilTime then
				untilTime = current
				ghosts[character] = current
			end
			if not character.Parent or now >= untilTime then
				ghosts[character] = nil
				if character.Parent then
					clearGhost(character)
					local root = character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						puff(root.Position - Vector3.new(0, 1.5, 0))
					end
				end
			else
				ghostParts(character, GHOST)
			end
		end
	end)
end

return AssassinSmokeFX

--!strict
-- ARI's guard bubble (guard B) and lightning on hit (attack 2), 3.12.2026 (art/vfx/guard_hit/README.md).
-- Client only, purely visual, driven by what the server already sends: the replicated ActionState
-- ("Guarding"), CombatEvent "Blocked" (GuardService) and CombatEvent "Hit". Nothing is sent back.
--   * Bubble     : while a Warrior / Tank guards, a tinted ForceField ball sits on its UpperTorso.
--   * Block      : a guarded or parried hit ripples the bubble where the attacker struck, and wobbles it.
--   * Lightning  : every hit a player lands throws class-tinted bolts at the target, plus one from
--                  the weapon's tip; the weapon crackles during the windup.
-- Every timing and count is an attribute on ARI's templates; who gets what is CombatVFXConfig.GuardHit.
-- Hit-stop, camera shake and recoil are NOT done here: HitFeedback already owns hit-stop and shake,
-- and moving the hero is the server's job.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatVFXConfig = require(ReplicatedStorage.Shared.Config.CombatVFXConfig)
local HeroPose = require(script.Parent.HeroPose)

local Cfg = CombatVFXConfig.GuardHit

local GuardHitFX = {}

type Bubble = {
	part: BasePart,
	torso: BasePart,
	baseSize: Vector3,
	wobbleStart: number, -- os.clock() of the last block; -inf = no wobble
	lowering: boolean,
}

local bubbles: { [Model]: Bubble } = {}
local liveBursts = 0
local crackleTokens: { [ParticleEmitter]: number } = setmetatable({}, { __mode = "k" }) :: any
local fxFolder: Folder? = nil

local function holderFolder(): Folder
	if fxFolder and fxFolder.Parent then
		return fxFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientGuardHitFX"
	folder.Parent = workspace
	fxFolder = folder
	return folder
end

local function template(name: string): Instance?
	local root = ReplicatedStorage:FindFirstChild(Cfg.Folder)
	return if root then root:FindFirstChild(name) else nil
end

local function num(source: Instance, attribute: string, fallback: number): number
	local value = source:GetAttribute(attribute)
	return if type(value) == "number" then value else fallback
end

local function kitOf(character: Model): string?
	local kit = character:GetAttribute("Kit")
	return if type(kit) == "string" and kit ~= "" then kit else nil
end

-- The class colours A and B from the template's Tints/<Kit>, or the fallback class's.
type Palette = { [string]: Color3 }

-- The class colours (A..D) from the template's Tints/<Kit>, else the fallback palette (General).
local function tintOf(fx: Instance, kit: string?): Palette
	local palette: Palette = {}
	local tints = fx:FindFirstChild("Tints")
	if not tints then
		return palette
	end
	local entry = if kit then tints:FindFirstChild(kit) else nil
	if entry and Cfg.ApprovedTintsOnly and entry:GetAttribute("Approved") ~= true then
		entry = nil
	end
	entry = entry or tints:FindFirstChild(Cfg.FallbackTint)
	if not entry then
		return palette
	end
	for name, value in entry:GetAttributes() do
		if typeof(value) == "Color3" then
			palette[name] = value
		end
	end
	return palette
end

-- Sets each piece's colour from its Tinted attribute (ARI's catalogue v4):
--   "A".."D" : that palette colour;
--   "X>Y"    : a gradient from X to Y over the particle's life (emitters and beams; a Part or a light
--              takes X);
--   ""       : keep the authored colour (the Dark* pieces stay black).
local function applyTint(root: Instance, palette: Palette)
	local pieces = root:GetDescendants()
	table.insert(pieces, root)
	for _, piece in pieces do
		local which = piece:GetAttribute("Tinted")
		if type(which) ~= "string" or which == "" then
			continue
		end
		local fromKey, toKey = string.match(which, "^(%w+)>(%w+)$")
		local from = palette[fromKey or which]
		local to = if toKey then palette[toKey] else from
		if not from or not to then
			continue -- an unknown key: keep the authored colour rather than guess
		end
		if piece:IsA("ParticleEmitter") or piece:IsA("Beam") then
			piece.Color = ColorSequence.new(from, to)
		elseif piece:IsA("BasePart") or piece:IsA("Light") then
			piece.Color = from
		end
	end
end

-- :Emit(EmitCount) on every emitter under `root` that has a count.
local function emitAll(root: Instance)
	for _, piece in root:GetDescendants() do
		if piece:IsA("ParticleEmitter") then
			local count = piece:GetAttribute("EmitCount")
			if type(count) == "number" and count > 0 then
				piece:Emit(count)
			end
		end
	end
end

-- Turns the light on and fades its brightness to 0 over `seconds`.
local function flash(light: Instance?, seconds: number)
	if light and light:IsA("PointLight") then
		light.Enabled = true
		TweenService:Create(light, TweenInfo.new(seconds), { Brightness = 0 }):Play()
	end
end

local function longestLifetime(root: Instance): number
	local longest = 0
	for _, piece in root:GetDescendants() do
		if piece:IsA("ParticleEmitter") then
			longest = math.max(longest, piece.Lifetime.Max)
		end
	end
	return longest
end

local function onPhone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- The first VFX_* hook on the character's weapon(s): where the tip bolt starts and Crackle runs.
local function weaponTip(character: Model): Attachment?
	local folder = character:FindFirstChild("KitWeapon")
	if not folder then
		return nil
	end
	for _, piece in folder:GetDescendants() do
		if piece:IsA("Attachment") and string.sub(piece.Name, 1, 4) == "VFX_" then
			return piece
		end
	end
	return nil
end

-- guard bubble ---------------------------------------------------------------

local function raiseBubble(character: Model)
	local existing = bubbles[character]
	if existing and not existing.lowering then
		return
	end
	local kit = kitOf(character)
	if not kit or not Cfg.BubbleKits[kit] then
		return
	end
	local fx = template(Cfg.Bubble)
	local source = if fx then fx:FindFirstChild("Bubble") else nil
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	if not fx or not source or not source:IsA("BasePart") or not torso or not torso:IsA("BasePart") then
		return
	end
	if existing then
		existing.part:Destroy() -- a guard raised again while the last one was still fading out
	end
	local part = source:Clone()
	applyTint(part, tintOf(fx, kit))
	-- Anchored and moved every frame (below) instead of welded: a client-only part welded to someone
	-- else's character is at the mercy of who simulates that assembly; a CFrame per frame is not.
	part.Anchored = true
	part.Transparency = 1
	part.CFrame = torso.CFrame
	part.Parent = holderFolder()
	bubbles[character] = {
		part = part,
		torso = torso,
		baseSize = part.Size,
		wobbleStart = -math.huge,
		lowering = false,
	}
	TweenService:Create(part, TweenInfo.new(num(fx, "FadeInSeconds", 0.33)), { Transparency = 0 }):Play()
end

local function lowerBubble(character: Model)
	local bubble = bubbles[character]
	if not bubble or bubble.lowering then
		return
	end
	bubble.lowering = true
	local fx = template(Cfg.Bubble)
	local seconds = if fx then num(fx, "FadeInSeconds", 0.33) else 0.33
	for _, piece in bubble.part:GetDescendants() do
		if piece:IsA("ParticleEmitter") then
			piece.Enabled = false
		end
	end
	TweenService:Create(bubble.part, TweenInfo.new(seconds), { Transparency = 1 }):Play()
	task.delay(seconds, function()
		if bubbles[character] == bubble then
			bubbles[character] = nil
		end
		bubble.part:Destroy()
	end)
end

local function updateGuard(character: Model)
	if character:GetAttribute(CombatConfig.ActionStateAttribute) == "Guarding" then
		raiseBubble(character)
	else
		lowerBubble(character)
	end
end

-- Follows the torso; a block wobbles the size by a damped sine (WobbleAmplitude over WobbleSeconds).
local wobbleAmplitude: number? = nil
local wobbleSeconds = 0.8
local function stepBubbles()
	if not next(bubbles) then
		return
	end
	if not wobbleAmplitude then
		local fx = template(Cfg.Bubble)
		wobbleAmplitude = if fx then num(fx, "WobbleAmplitude", 0.03) else 0.03
		wobbleSeconds = if fx then num(fx, "WobbleSeconds", 0.8) else 0.8
	end
	local amplitude = wobbleAmplitude :: number
	local seconds = wobbleSeconds
	local now = os.clock()
	for character, bubble in bubbles do
		if not character.Parent or not bubble.torso.Parent then
			bubbles[character] = nil
			bubble.part:Destroy()
			continue
		end
		bubble.part.CFrame = bubble.torso.CFrame
		local t = now - bubble.wobbleStart
		if t >= 0 and t < seconds then
			local progress = t / seconds
			local scale = 1 + amplitude * math.sin(progress * Cfg.WobbleCycles * math.pi * 2) * (1 - progress)
			bubble.part.Size = bubble.baseSize * scale
		elseif bubble.part.Size ~= bubble.baseSize then
			bubble.part.Size = bubble.baseSize -- one reset after the wobble, then no Size writes
		end
	end
end

local function onBlocked(payload: { [string]: any })
	local target, attacker = payload.target, payload.attacker
	if typeof(target) ~= "Instance" or not target:IsA("Model") then
		return
	end
	local bubble = bubbles[target]
	local fx = template(Cfg.Bubble)
	local source = if fx then fx:FindFirstChild("HitPoint") else nil
	if not bubble or bubble.lowering or not fx or not source then
		return
	end
	bubble.wobbleStart = os.clock()
	-- Where the blow landed: on the bubble's surface, facing the attacker (+Y toward it).
	local centre = bubble.part.Position
	local toward = if typeof(attacker) == "Instance" and attacker:IsA("Model")
		then attacker:GetPivot().Position - centre
		else bubble.torso.CFrame.LookVector
	if toward.Magnitude < 0.01 then
		toward = bubble.torso.CFrame.LookVector
	end
	local up = toward.Unit
	local side = up:Cross(Vector3.yAxis)
	if side.Magnitude < 0.01 then
		side = up:Cross(Vector3.xAxis)
	end
	side = side.Unit
	local worldPoint = CFrame.fromMatrix(centre + up * num(fx, "Radius", 2.7), side, up, side:Cross(up))
	local hitPoint = source:Clone() :: Attachment
	applyTint(hitPoint, tintOf(fx, kitOf(target)))
	hitPoint.Parent = bubble.part
	hitPoint.CFrame = bubble.part.CFrame:ToObjectSpace(worldPoint)
	emitAll(hitPoint)
	flash(hitPoint:FindFirstChild("Flash"), num(fx, "FlashSeconds", 0.3))
	Debris:AddItem(hitPoint, Cfg.HitPointLifetime)
end

-- lightning on hit -----------------------------------------------------------

local function randomUnit(rng: Random): Vector3
	local v = rng:NextUnitVector()
	return if v.Magnitude > 0 then v else Vector3.yAxis
end

-- Sets a bolt's points along from -> to, inner points pushed sideways by jitter x sin(pi k / n).
local function placeBolt(points: { Attachment }, from: Vector3, to: Vector3, jitter: number, rng: Random)
	local n = #points - 1
	for k = 0, n do
		local along = from:Lerp(to, k / n)
		local push = if k == 0 or k == n then 0 else jitter * math.sin(math.pi * k / n)
		points[k + 1].WorldPosition = along + randomUnit(rng) * push * rng:NextNumber()
	end
end

local function newBolt(fx: Instance, pieces: number, holder: Instance, palette: Palette): { Attachment }
	local segment = fx:FindFirstChild("BoltSegment")
	local points: { Attachment } = {}
	for k = 0, pieces do
		local point = Instance.new("Attachment")
		point.Name = "BoltPoint"
		point.Parent = workspace.Terrain
		points[k + 1] = point
	end
	if segment then
		for k = 1, pieces do
			for _, beamSource in segment:GetChildren() do
				if beamSource:IsA("Beam") then
					local beam = beamSource:Clone()
					applyTint(beam, palette)
					beam.Attachment0 = points[k]
					beam.Attachment1 = points[k + 1]
					beam.Parent = holder
				end
			end
		end
	end
	return points
end

local function lightningAt(attacker: Model, target: Model)
	local fx = template(Cfg.Lightning)
	local burstSource = if fx then fx:FindFirstChild("HitBurst") else nil
	if not fx or not burstSource then
		return
	end
	local palette = tintOf(fx, kitOf(attacker))
	local hit = target:GetPivot().Position

	-- The flash and sparks, every hit.
	local burst = burstSource:Clone() :: Attachment
	applyTint(burst, palette)
	burst.Parent = workspace.Terrain
	burst.WorldPosition = hit
	emitAll(burst)
	Debris:AddItem(burst, math.max(longestLifetime(burst), num(fx, "HitSeconds", 0.45)) + 0.5)

	-- The bolts AND the light, only while fewer than MaxLightningBursts are alive (README phone
	-- budget): one spin hitting eight creatures must not light eight PointLights on every client.
	if liveBursts >= Cfg.MaxLightningBursts then
		return
	end
	flash(burst:FindFirstChild("Flash"), num(fx, "FlashSeconds", 0.3))
	liveBursts += 1
	local bolts: { { Attachment } } = {}
	local tipBolt: { Attachment }? = nil
	-- Always runs, error or not: a stuck counter would end lightning for the session (review 3.12).
	local function cleanup()
		for _, points in bolts do
			for _, point in points do
				point:Destroy()
			end
		end
		if tipBolt then
			for _, point in tipBolt do
				point:Destroy()
			end
		end
		for _, child in burst:GetChildren() do
			if child:IsA("Beam") then
				child:Destroy()
			end
		end
		liveBursts -= 1
	end
	local ok, err = pcall(function()
		local rng = Random.new()
		local pieces = math.max(2, math.floor(num(fx, if onPhone() then "BoltPiecesPhone" else "BoltPieces", 6)))
		local reachMin, reachMax = num(fx, "ReachMin", 1.8), num(fx, "ReachMax", 3.4)
		local jitter, tipJitter = num(fx, "BoltJitter", 0.5), num(fx, "TipBoltJitter", 0.35)
		for _ = 1, math.floor(num(fx, "BoltCount", 5)) do
			table.insert(bolts, newBolt(fx, pieces, burst, palette))
		end
		local tip = weaponTip(attacker)
		tipBolt = if tip then newBolt(fx, pieces, burst, palette) else nil
		local tipPoints = tipBolt

		local function reroll()
			for _, points in bolts do
				placeBolt(
					points,
					hit,
					hit + randomUnit(rng) * (reachMin + rng:NextNumber() * (reachMax - reachMin)),
					jitter,
					rng
				)
			end
			if tipPoints and tip and tip.Parent then
				placeBolt(tipPoints, tip.WorldPosition, hit, tipJitter, rng)
			end
		end

		task.spawn(function()
			local endsAt = os.clock() + num(fx, "HitSeconds", 0.45)
			local every = num(fx, "RerollSeconds", 0.04)
			local looped, loopErr = pcall(function()
				while os.clock() < endsAt and target.Parent do
					reroll() -- only moves the points: no new instances per re-roll
					task.wait(every)
				end
			end)
			cleanup()
			if not looped then
				warn(`GuardHitFX: lightning loop failed: {loopErr}`)
			end
		end)
	end)
	if not ok then
		cleanup()
		warn(`GuardHitFX: lightning setup failed: {err}`)
	end
end

local function onHit(payload: { [string]: any })
	local attacker, target = payload.attacker, payload.target
	if
		payload.lingering == true -- burns and wall ticks: no burst per tick (as CombatVFX's impact)
		or typeof(attacker) ~= "Instance"
		or not attacker:IsA("Model")
		or not Players:GetPlayerFromCharacter(attacker)
		or typeof(target) ~= "Instance"
		or not target:IsA("Model")
	then
		return
	end
	local kit = kitOf(attacker)
	if not kit or not Cfg.LightningKits[kit] then
		return
	end
	HeroPose.atImpact(payload, function()
		if attacker.Parent and target.Parent then
			lightningAt(attacker, target)
		end
	end)
end

-- Crackle on the weapon tip for the windup of every damaging action.
local function onAttackStarted(attacker: Model, actionId: string)
	local kit = kitOf(attacker)
	if not kit or not Cfg.LightningKits[kit] or not Players:GetPlayerFromCharacter(attacker) then
		return
	end
	local action = Actions.get(actionId)
	local fx = template(Cfg.Lightning)
	local source = if fx then fx:FindFirstChild("Crackle") else nil
	local tip = weaponTip(attacker)
	if not action or action.Damage <= 0 or not fx or not source or not source:IsA("ParticleEmitter") or not tip then
		return
	end
	local crackle = tip:FindFirstChild("Crackle")
	if not crackle or not crackle:IsA("ParticleEmitter") then
		local clone = source:Clone()
		applyTint(clone, tintOf(fx, kit))
		clone.Enabled = false
		clone.Parent = tip
		crackle = clone
	end
	local emitter = crackle :: ParticleEmitter
	emitter.Enabled = true
	-- Only the LATEST windup switches it off: an earlier attack's timer must not cut a newer windup
	-- short (review 3.12).
	local token = (crackleTokens[emitter] or 0) + 1
	crackleTokens[emitter] = token
	task.delay(action.Windup, function()
		if crackleTokens[emitter] == token then
			emitter.Enabled = false
		end
	end)
end

-- start -----------------------------------------------------------------------

local function watchCharacter(character: Model)
	updateGuard(character)
	character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		updateGuard(character)
	end)
end

local function watchPlayer(player: Player)
	if player.Character then
		watchCharacter(player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)
end

-- Called by CombatVFX.start with the CombatEvent kinds it already receives.
function GuardHitFX.onCombatEvent(kind: string, payload: { [string]: any })
	if kind == "Hit" then
		onHit(payload)
	elseif kind == "Blocked" then
		onBlocked(payload)
	elseif kind == "AttackStarted" then
		local attacker, actionId = payload.attacker, payload.actionId
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
			onAttackStarted(attacker, actionId)
		end
	end
end

function GuardHitFX.start()
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	RunService.RenderStepped:Connect(stepBubbles)
end

return GuardHitFX

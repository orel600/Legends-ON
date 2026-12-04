--!strict
-- The show around chopping trees and mining rocks in the open world (server GatherService), drawn only on
-- the screen. Ported from Nir's training place (roblox-learn ChopFx, tune 1: no camera shake).
-- The server says what happened ("swing", "hit", "fall", "crumble", "regrow") and hides or shows
-- the real parts. This file draws everything that moves: the swinging tool, the flying piece,
-- the wobble, the whole fall or crumble, the pieces flying to the player and the regrow.
-- The chopper's own device also vibrates on every hit and on the break.
-- Every part made here can't be touched, hit or clicked, so it never
-- pushes players or swallows the camera.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local HapticService = game:GetService("HapticService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local GatherFunConfig = require(ReplicatedStorage.Shared.Config.GatherFunConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local CameraNudge = require(script.Parent.CameraNudge)
local HeroPose = require(script.Parent.HeroPose)
local localPlayer = Players.LocalPlayer
local UP = Vector3.new(0, 1, 0)
local DROP_SECONDS = 0.12
local CAMERA_MARGIN = 1.5 -- extra studs around a falling piece that still count as blocking the view
local SEE_THROUGH = 0.75 -- how see-through a falling piece gets when it blocks the view
local FADE_SECONDS = 0.5 -- how long a falling piece takes to fade to see-through (about the creak)
local SHOW_DISTANCE = GatherConfig.ShowDistance -- a show farther than this from the camera is skipped (the chopper always sees theirs)

local Fx = {}

-- Parts that fade on this screen while they block the view (see watchFades).
-- A strong table on purpose (Asta 3, 2.12): with weak Instance keys Luau dropped the stumps' cut faces
-- (their Lua handles were collected while the parts lived on). Parts leave it when unparented.
local fadeables: { [BasePart]: boolean } = {}

-- Is this show too far away to bother drawing? Skipping it is safe:
-- the server has already put the real parts where they belong.
local function tooFar(position: Vector3, chopper: Player?): boolean
	if chopper == localPlayer then
		return false
	end
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude > SHOW_DISTANCE
end

-- ===== Small building blocks =====

-- An invisible part to hang effects on, removed after `lifetime` seconds.
local function anchorAt(position: Vector3, lifetime: number): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = position
	anchor.Parent = workspace
	Debris:AddItem(anchor, lifetime)
	return anchor
end

-- A copy of a piece of the tree, as the server described it.
local function copyOf(piece: { [string]: any }): BasePart
	local part: BasePart = if piece.wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = piece.size
	part.Color = piece.color
	part.Material = piece.material
	if piece.ball and part:IsA("Part") then
		part.Shape = Enum.PartType.Ball
	end
	part.CFrame = piece.cframe
	part.Parent = workspace
	fadeables[part] = true -- instant see-through while it blocks the view (Asta 6)
	return part
end

-- Animate a number from `from` to `to` and call `onStep` with each value.
local function animate(from: number, to: number, info: TweenInfo, onStep: (number) -> ()): Tween
	local value = Instance.new("NumberValue")
	value.Value = from
	value.Changed:Connect(onStep)
	local tween = TweenService:Create(value, info, { Value = to })
	tween.Completed:Connect(function()
		value:Destroy()
	end)
	tween:Play()
	return tween
end

-- Does the part stand on the straight line from `eye` to `target` (or around `eye`)?
local function blocksView(part: BasePart, eye: Vector3, target: Vector3): boolean
	local from = part.CFrame:PointToObjectSpace(eye)
	local step = part.CFrame:PointToObjectSpace(target) - from
	local half = part.Size / 2 + Vector3.new(CAMERA_MARGIN, CAMERA_MARGIN, CAMERA_MARGIN)
	-- Clip the line to the part's box, one axis at a time.
	local enter, leave = 0, 1
	local function clip(start: number, move: number, size: number): boolean
		if math.abs(move) < 1e-6 then
			return math.abs(start) <= size
		end
		local a, b = (-size - start) / move, (size - start) / move
		enter = math.max(enter, math.min(a, b))
		leave = math.min(leave, math.max(a, b))
		return enter <= leave
	end
	return clip(from.X, step.X, half.X) and clip(from.Y, step.Y, half.Y) and clip(from.Z, step.Z, half.Z)
end

-- Asta 6 (phone test 2.12): parts the camera can't see through on its own (no-query parts: the
-- stump's cut face, the logs and their round ends) fade on this screen while they block the view
-- from the camera to you. Logs register themselves; cut faces are found under the gather folder.
local FADE_NEAR = 40 -- studs from the camera: farther parts are skipped (cheap on phones)
-- A cut stump sits below the camera-to-hero line, so it never "blocks" it, yet right in front of a
-- low camera it covered the legs and the coin counter (Asta 3, 2.12): within this many studs of the
-- camera, stumps and their cut faces fade too.
local CLOSE_FADE = 13 -- Asta 3: at the default phone zoom the camera ends ~10 studs from it
local closeFade: { [BasePart]: boolean } = {}

local function watchFades()
	local function addCutFace(object: Instance)
		if object:IsA("BasePart") and (object.Name == "CutFace" or object.Name == "Stump") then
			fadeables[object] = true
			closeFade[object] = true
		end
	end
	task.spawn(function()
		local folder = workspace:WaitForChild(GatherConfig.FolderName, 60)
		if folder then
			for _, object in folder:GetDescendants() do
				addCutFace(object)
			end
			folder.DescendantAdded:Connect(addCutFace)
		end
	end)
	local tick = 0
	RunService.RenderStepped:Connect(function(dt: number)
		tick += dt
		if tick < 1 / 15 then
			return
		end
		tick = 0
		local camera = workspace.CurrentCamera
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not camera or not root then
			return
		end
		local eye = camera.CFrame.Position
		local target = root.Position
		for part in fadeables do
			if part.Parent == nil then
				fadeables[part] = nil
				closeFade[part] = nil
			else
				local distance = (part.Position - eye).Magnitude
				local blocking = distance <= FADE_NEAR and blocksView(part, eye, target)
					or (
						closeFade[part] == true
						and distance <= CLOSE_FADE
						and distance < (target - eye).Magnitude -- nearer the camera than you are
					)
				local goal = if blocking then SEE_THROUGH else 0
				if part.LocalTransparencyModifier ~= goal then
					part.LocalTransparencyModifier = goal
				end
			end
		end
	end)
end

-- Turns things around the hinge by `angle` (radians), tipping them toward `away`.
local function turnAround(hinge: Vector3, away: Vector3, angle: number): CFrame
	return CFrame.new(hinge) * CFrame.fromAxisAngle(UP:Cross(away), angle) * CFrame.new(-hinge)
end

type BurstOptions = {
	colors: { Color3 },
	size: { number },
	lifetime: { number },
	speed: { number },
	spread: number,
	gravity: number,
	count: number,
	drag: number?,
}

local function burst(position: Vector3, options: BurstOptions)
	local anchor = anchorAt(position, options.lifetime[2] + 0.5)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(options.colors[1], options.colors[2] or options.colors[1])
	emitter.Size = NumberSequence.new(options.size[1], options.size[2])
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(options.lifetime[1], options.lifetime[2])
	emitter.Speed = NumberRange.new(options.speed[1], options.speed[2])
	emitter.SpreadAngle = Vector2.new(options.spread, options.spread)
	emitter.Acceleration = Vector3.new(0, -options.gravity, 0)
	emitter.Drag = options.drag or 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Enabled = false
	emitter.Parent = anchor
	emitter:Emit(options.count)
end

local function woodChips(position: Vector3, count: number)
	burst(position, {
		colors = { Color3.fromRGB(150, 100, 55), Color3.fromRGB(225, 180, 120) },
		size = { 0.5, 0.15 },
		lifetime = { 0.6, 1.1 },
		speed = { 18, 32 },
		spread = 60,
		gravity = 60,
		count = count,
	})
end

local function leaves(position: Vector3, count: number, speed: number)
	burst(position, {
		colors = { Color3.fromRGB(70, 150, 60), Color3.fromRGB(150, 200, 80) },
		size = { 0.7, 0.4 },
		lifetime = { 1.5, 2.6 },
		speed = { speed * 0.4, speed },
		spread = 180,
		gravity = 6,
		drag = 2,
		count = count,
	})
end

local function dust(position: Vector3, count: number)
	burst(position, {
		colors = { Color3.fromRGB(190, 175, 150), Color3.fromRGB(140, 125, 105) },
		size = { 3, 7 },
		lifetime = { 1.2, 2.2 },
		speed = { 8, 18 },
		spread = 80,
		gravity = -2,
		drag = 3,
		count = count,
	})
end

local function stoneChips(position: Vector3, count: number, speed: number)
	burst(position, {
		colors = { Color3.fromRGB(105, 105, 110), Color3.fromRGB(175, 172, 165) },
		size = { 0.55, 0.2 },
		lifetime = { 0.6, 1.2 },
		speed = { speed * 0.55, speed },
		spread = 70,
		gravity = 70,
		count = count,
	})
end

local function sparks(position: Vector3, count: number)
	burst(position, {
		colors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 235, 180) },
		size = { 0.25, 0 },
		lifetime = { 0.15, 0.35 },
		speed = { 20, 38 },
		spread = 75,
		gravity = 40,
		count = count,
	})
end

local function stoneDust(position: Vector3, count: number)
	burst(position, {
		colors = { Color3.fromRGB(170, 168, 162), Color3.fromRGB(120, 118, 115) },
		size = { 3, 8 },
		lifetime = { 1.2, 2.4 },
		speed = { 6, 16 },
		spread = 90,
		gravity = -1,
		drag = 3,
		count = count,
	})
end

local function floatingText(position: Vector3, text: string, color: Color3, size: number)
	local anchor = anchorAt(position, 1.4)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size * 4, size)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = gui

	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

-- ===== Camera =====

-- Nir (16.11): no camera shake or zoom at all. Two trees falling at once felt
-- like too much. Set to true to bring both back.
local CAMERA_FX = false

-- Nir: when the shake is on, it must be very light. Every shake is scaled down by this.
local SHAKE_SCALE = 0.25

local function cameraShake(strength: number, duration: number)
	if not CAMERA_FX then
		return
	end
	strength *= SHAKE_SCALE
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > duration then
			connection:Disconnect()
			return
		end
		local fade = (1 - t / duration) ^ 2
		local x = (math.random() - 0.5) * strength * fade
		local y = (math.random() - 0.5) * strength * fade
		CameraNudge.add(CFrame.Angles(math.rad(x), math.rad(y), 0)) -- undone next frame (no drift)
	end)
end

local baseFov = 70
local function fovPunch(amount: number, back: number)
	if not CAMERA_FX then
		return
	end
	amount *= 0.4 -- a light zoom, not a jolt
	local camera = workspace.CurrentCamera
	camera.FieldOfView = baseFov + amount
	TweenService:Create(camera, TweenInfo.new(back, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = baseFov,
	}):Play()
end

-- ===== Vibration (only the chopper feels it) =====

-- First HapticService motors, on every input that says it can vibrate (the documented way on phones
-- and gamepads). If none can, the newer HapticEffect instance, if this engine has it.
-- Every call is guarded, so a device without vibration just gets no buzz, never an error.
local hapticEffects: { [string]: Instance } = {}
local lastHapticPath: string? = nil
local motorPulse = 0 -- counts motor pulses, so an old pulse never stops a newer one

-- Play a ready-made HapticEffect ("GameplayCollision", "GameplayExplosion"). False if there is none.
local function playHapticEffect(kind: string): boolean
	local ok = pcall(function()
		local effect = hapticEffects[kind]
		if not effect then
			local made = Instance.new("HapticEffect") :: any
			made.Type = (Enum :: any).HapticEffectType[kind]
			made.Parent = workspace
			hapticEffects[kind] = made
			effect = made
		end
		(effect :: any):Play()
	end)
	return ok
end

-- Turn on the big motor of every input that can vibrate, then off again. Returns how many buzzed.
local function pulseMotors(strength: number, seconds: number): number
	motorPulse += 1
	local mine = motorPulse
	local used = 0
	for _, inputType in { Enum.UserInputType.Touch, Enum.UserInputType.Gamepad1 } do
		pcall(function()
			if
				HapticService:IsVibrationSupported(inputType)
				and HapticService:IsMotorSupported(inputType, Enum.VibrationMotor.Large)
			then
				HapticService:SetMotor(inputType, Enum.VibrationMotor.Large, strength)
				used += 1
				task.delay(seconds, function()
					if motorPulse == mine then
						pcall(HapticService.SetMotor, HapticService, inputType, Enum.VibrationMotor.Large, 0)
					end
				end)
			end
		end)
	end
	return used
end

-- A short punch on a hit, a longer, stronger rumble on the break.
local function vibrate(big: boolean)
	local path
	local used = pulseMotors(if big then 1 else 0.6, if big then 0.35 else 0.08)
	if used > 0 then
		path = `HapticService motors ({used} inputs)`
	elseif playHapticEffect(if big then "GameplayExplosion" else "GameplayCollision") then
		path = "HapticEffect"
	else
		path = "none"
	end
	-- Say which way it buzzes the first time, and again if that changes (a gamepad plugged in).
	if path ~= lastHapticPath then
		lastHapticPath = path
		print(`[ChopFx] vibration uses {path}`)
	end
end

-- ===== Big moments =====

-- A flat ring that races outward along the ground.
local function shockwave(position: Vector3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 230, 170)
	ring.Transparency = 0.3
	ring.Size = Vector3.new(0.3, 2, 2)
	-- A cylinder lies along X; turn it to lie flat on the ground.
	ring.CFrame = CFrame.new(position.X, 0.2, position.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 45, 45),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.8)
end

-- ===== The shatter: the fallen tree breaks up and flies into the player =====

type Chunk = {
	part: BasePart,
	from: Vector3,
	burstTo: Vector3,
	start: CFrame, -- how it is turned when it breaks off
	spin: CFrame, -- how it is turned while it flies
	size: Vector3,
	delay: number, -- how long it hovers before it gets pulled in
}

local BURST_TIME = 0.55
local PULL_TIME = 0.55
local LOG_COUNT = 8 -- small logs a trunk breaks into
local LOG_LENGTH = 2.4
local LOG_WIDTH = 1.1
local END_GRAIN = Color3.fromRGB(205, 165, 110) -- the lighter wood at a log's cut ends
local CHUNK_LIFETIME = 8 -- safety: a flying chunk never stays longer than this

-- The two light end discs of each log, so they can follow it when it moves or shrinks.
local endsOf: { [BasePart]: { Part } } = setmetatable({}, { __mode = "k" }) :: any

-- Put a log's end discs on its two ends, sized to the log as it is now.
-- A cylinder lies along its X axis, so the ends are at +X and -X.
local function fitEnds(log: BasePart)
	local ends = endsOf[log]
	if not ends then
		return
	end
	local size = log.Size
	local thick = size.Y * 0.08
	for i, disc in ends do
		local side = if i == 1 then 1 else -1
		disc.Size = Vector3.new(thick, size.Y * 0.85, size.Z * 0.85)
		disc.CFrame = log.CFrame * CFrame.new(side * (size.X / 2 + thick / 2 - 0.02), 0, 0)
	end
end

-- A small log: a wooden cylinder with two light end discs.
-- `welded` logs fly with physics, so their discs are welded on;
-- the others are moved by hand and call fitEnds after every move.
local function makeLog(cframe: CFrame, length: number, width: number, color: Color3, welded: boolean): Part
	local log = Instance.new("Part")
	log.Shape = Enum.PartType.Cylinder
	log.Anchored = true
	log.CanCollide = false
	log.CanQuery = false
	log.CanTouch = false
	log.CastShadow = false
	log.Color = color
	log.Material = Enum.Material.Wood
	log.Size = Vector3.new(length, width, width)
	log.CFrame = cframe

	local ends = {}
	for _ = 1, 2 do
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = not welded
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.CastShadow = false
		disc.Massless = true
		disc.Color = END_GRAIN
		disc.Material = Enum.Material.Wood
		disc.Parent = log
		table.insert(ends, disc)
	end
	endsOf[log] = ends
	fitEnds(log)
	if welded then
		for _, disc in ends do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = log
			weld.Part1 = disc
			weld.Parent = disc
		end
	end
	log.Parent = workspace
	fadeables[log] = true
	for _, disc in ends do
		fadeables[disc] = true
	end
	return log
end

-- The trunk's color, a little lighter or darker (up to 8%), so logs don't all look the same.
local function shade(color: Color3): Color3
	local f = 1 + (math.random() * 2 - 1) * 0.08
	return Color3.new(math.min(color.R * f, 1), math.min(color.G * f, 1), math.min(color.B * f, 1))
end

-- Break one part of a tree or rock into smaller chunks with the same look.
local function chunksOf(piece: { [string]: any }, rock: boolean): { BasePart }
	local result = {}
	local cframe: CFrame = piece.cframe
	local size: Vector3 = piece.size

	local function make(position: Vector3, chunkSize: Vector3, ball: boolean, turn: CFrame?)
		local chunk = Instance.new("Part")
		chunk.Anchored = true
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		chunk.Color = piece.color
		chunk.Material = piece.material
		chunk.Size = chunkSize
		if ball then
			chunk.Shape = Enum.PartType.Ball
		end
		chunk.CFrame = CFrame.new(position) * (turn or CFrame.identity)
		chunk.Parent = workspace
		Debris:AddItem(chunk, CHUNK_LIFETIME)
		table.insert(result, chunk)
	end

	if piece.chunk == "Skip" then
		-- A small mark or band (GatherModels): it just goes with the rest, no chunks of its own.
		return result
	elseif piece.chunk == "Leaf" then
		-- A leaf blob or moss breaks into two leafy bits, a pine's needle wedge into one
		-- (the leaf burst does the rest).
		for _ = 1, if piece.wedge then 1 else 2 do
			local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 0.5
			local d = math.clamp(math.min(size.X, size.Z) * 0.3, 0.8, 2.2)
			local turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			make((cframe * CFrame.new(offset)).Position, Vector3.new(d, d * 0.8, d), false, turn)
		end
	elseif rock then
		-- A rock part breaks into rough, crooked blocks of different sizes (fewer for small facets).
		for _ = 1, if size.Magnitude > 8 then 5 else 3 do
			local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 0.5
			local chunkSize = Vector3.new(
				size.X * (0.3 + math.random() * 0.2),
				size.Y * (0.25 + math.random() * 0.2),
				size.Z * (0.3 + math.random() * 0.2)
			)
			local turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			make((cframe * CFrame.new(offset)).Position, chunkSize, false, turn)
		end
	elseif piece.ball then
		-- A leaf ball breaks into 6 smaller balls spread inside it.
		for _ = 1, 6 do
			local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size.X * 0.6
			local d = size.X * (0.25 + math.random() * 0.15)
			make(cframe.Position + offset, Vector3.new(d, d, d), true)
		end
	else
		-- The trunk breaks into small logs along its length, each lying in its own direction
		-- (a short branch into fewer).
		local logs = math.clamp(math.round(size.Y / 2.1), 1, LOG_COUNT)
		for i = 1, logs do
			local along = (i - 0.5) / logs - 0.5
			local position = (cframe * CFrame.new(0, along * size.Y, 0)).Position
			local facing = CFrame.new(position) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
			local log = makeLog(facing, LOG_LENGTH, LOG_WIDTH, shade(piece.color), false)
			Debris:AddItem(log, CHUNK_LIFETIME)
			table.insert(result, log)
		end
	end
	return result
end

type Counter = {
	follow: (position: Vector3) -> (),
	show: (count: number, final: boolean) -> (),
}

-- A popup over the player that counts up as the pieces arrive: "+1 Wood", "+2 Wood" ...
-- The last number gets the big gold style, then floats up and fades.
local function counterPopup(item: string, position: Vector3): Counter
	-- Made once, hidden until the first piece arrives; every later piece only changes the text.
	local anchor = anchorAt(position + Vector3.new(0, 3, 0), 6)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(60 * 4, 60)
	gui.AlwaysOnTop = true
	gui.Enabled = false
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = label

	local function follow(where: Vector3)
		anchor.Position = where + Vector3.new(0, 3, 0)
	end

	local function show(count: number, final: boolean)
		gui.Enabled = true
		-- A small pop on every new number, a bigger one on the last.
		local rest = if final then 1 else 0.7
		scale.Scale = rest * 1.25
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = rest,
		}):Play()
		if final then
			label.Text = `+{count} {item}!`
			label.TextColor3 = Color3.fromRGB(255, 200, 70)
			local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 4, 0) }):Play()
			TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			Debris:AddItem(anchor, 1.4)
		else
			label.Text = `+{count} {item}`
			label.TextColor3 = Color3.fromRGB(255, 225, 140)
		end
	end

	return { follow = follow, show = show }
end

local function shatterToPlayer(data: { [string]: any })
	-- The chopper may have left before the event got here: then there's no one to fly to.
	local chopper: Player? = data.chopper
	if not chopper then
		return
	end
	local character = chopper.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- Build every chunk and decide where it bursts to.
	local rock = data.item == "Stone"
	local chunks: { Chunk } = {}
	local center = Vector3.zero
	local total = 0
	for _, piece in data.pieces do
		for _, part in chunksOf(piece, rock) do
			local up = Vector3.new((math.random() - 0.5) * 10, 6 + math.random() * 8, (math.random() - 0.5) * 10)
			-- A log stays lying down: it turns around and rolls on its own length, never stands up.
			local spin = if endsOf[part]
				then CFrame.Angles(0, math.random() * 6, 0) * CFrame.Angles(math.random() * 6, 0, 0)
				else CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			table.insert(chunks, {
				part = part,
				from = part.Position,
				burstTo = part.Position + up,
				start = part.CFrame.Rotation,
				spin = spin,
				size = part.Size,
				delay = 0.2 + math.random() * 0.8,
			})
			center += part.Position
			total += 1
		end
	end
	if total == 0 then
		return
	end
	center /= total

	-- One puff where it breaks.
	if rock then
		stoneChips(center, 50, 30)
		stoneDust(center, 25)
	else
		leaves(center, 50, 18)
		dust(center, 20)
	end

	local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
	local started = os.clock()
	local arrived = 0
	-- Only the chopper sees the count. It spreads the bonus over the arriving pieces,
	-- so it always ends exactly on the bonus, however many pieces there are.
	local bonus: number = data.bonus
	local counter = if chopper == localPlayer and bonus > 0 then counterPopup(data.item, root.Position) else nil
	local shown = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		-- The chopper died or left: the pieces just vanish.
		if not root:IsDescendantOf(workspace) or (humanoid and humanoid.Health <= 0) then
			connection:Disconnect()
			for _, c in chunks do
				c.part:Destroy()
			end
			return
		end

		local t = os.clock() - started
		local target = root.Position
		local remaining = 0
		if counter then
			counter.follow(target)
		end

		for _, c in chunks do
			if c.part.Parent then
				remaining += 1
				if t < BURST_TIME then
					-- 1. Burst up and out, slowing down at the top.
					local u = 1 - (1 - t / BURST_TIME) ^ 3
					c.part.CFrame = CFrame.new(c.from:Lerp(c.burstTo, u)) * c.start:Lerp(c.spin, u)
				elseif t < BURST_TIME + c.delay then
					-- 2. Hang in the air for a moment, bobbing.
					local bob = math.sin((t + c.delay) * 12) * 0.25
					c.part.CFrame = CFrame.new(c.burstTo + Vector3.new(0, bob, 0)) * c.spin
				else
					-- 3. Get pulled into the player, faster and faster, shrinking.
					local u = math.clamp((t - BURST_TIME - c.delay) / PULL_TIME, 0, 1)
					local eased = u * u
					local arc = Vector3.new(0, math.sin(u * math.pi) * 3, 0)
					c.part.CFrame = CFrame.new(c.burstTo:Lerp(target, eased) + arc) * c.spin
					c.part.Size = c.size * (1 - 0.85 * eased)
					if u >= 1 then
						c.part:Destroy()
						arrived += 1
						local count = math.floor(arrived * bonus / total) -- reaches the bonus only on the last piece
						if counter and count > shown then
							shown = count
							counter.show(count, arrived == total)
						end
						if arrived % 4 == 0 and chopper == localPlayer then
							burst(target, {
								colors = { Color3.fromRGB(255, 230, 150) },
								size = { 0.6, 0 },
								lifetime = { 0.2, 0.35 },
								speed = { 6, 12 },
								spread = 180,
								gravity = 0,
								count = 4,
							})
						end
					end
				end
				if c.part.Parent then
					fitEnds(c.part) -- a log's end discs follow it and shrink with it
				end
			end
		end

		if remaining == 0 then
			connection:Disconnect()
			if chopper == localPlayer then
				fovPunch(-6, 0.3)
			end
		end
	end)
end

-- ===== The real tree, moved only on this screen =====

-- A tree this screen is moving right now (a wobble or a regrow),
-- and where its parts rest, so they always end up back in place.
type TreeShow = {
	rest: { [BasePart]: CFrame },
	sizes: { [BasePart]: Vector3 }?, -- set when the show also squashes parts
}
local shows: { [Model]: TreeShow } = {}

local function putBack(show: TreeShow)
	for part, cframe in show.rest do
		part.CFrame = cframe
	end
	for part, size in show.sizes or {} do
		part.Size = size
	end
end

-- Stop whatever this screen is doing with the tree and put it back.
local function stopShow(model: Model)
	local show = shows[model]
	if show then
		putBack(show)
		shows[model] = nil
	end
end

-- The point the tree turns around: the far edge of the cut.
local function hingeOf(model: Model, away: Vector3): Vector3?
	local stump = model:FindFirstChild("Stump")
	local cut = model:FindFirstChild("Cut")
	local slice = cut and cut:FindFirstChildWhichIsA("BasePart")
	if not (stump and stump:IsA("BasePart") and slice) then
		return nil
	end
	local cutTop = stump.Position.Y + stump.Size.Y / 2 + slice.Size.Y
	return Vector3.new(stump.Position.X, cutTop, stump.Position.Z) + away * (stump.Size.X / 2)
end

-- Nero 2 (30.11): the hit "feel" numbers. A hit is a springy, fading wiggle (not a stiff tilt):
-- the tree rocks away and back while its leaves puff out; the rock squashes down and springs back.
local HIT = {
	TreeAngle = math.rad(3.2), -- the first lean away from the axe
	TreeSeconds = 0.55,
	TreeFreq = 20, -- how fast it rocks (radians per second)
	TreeDamp = 6.5, -- how fast the rocking dies down
	LeafPuff = 0.08, -- leaves grow up to 8% and back
	RockSeconds = 0.4,
	RockFreq = 26,
	RockDamp = 8,
	RockSquash = 0.07, -- the rock gets 7% lower (and a little wider) on the hit
	RockJitter = 0.18, -- studs of shake on top
	FlashSeconds = 0.16,
	FlashStrength = 0.55, -- how far the colours go toward white on a hit
	FlashColor = Color3.fromRGB(255, 250, 235),
}

-- Plays `onStep(t)` every frame for `seconds`, then `onDone`. Stops early when the show is replaced.
local function runShow(model: Model, show: TreeShow, seconds: number, onStep: (number) -> ())
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if shows[model] ~= show then
			connection:Disconnect()
			return
		end
		local t = os.clock() - started
		if t >= seconds then
			connection:Disconnect()
			stopShow(model)
			return
		end
		onStep(t)
	end)
end

-- A springy wiggle of the tree on every hit: it rocks away and back, and its leaves puff.
local function wobble(model: Model, away: Vector3)
	local top = model:FindFirstChild("Top")
	local hinge = hingeOf(model, away)
	if shows[model] or not (top and hinge) then
		return
	end
	local rest: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	local leafParts: { BasePart } = {}
	local center = Vector3.zero
	for _, part in top:GetChildren() do
		if part:IsA("BasePart") then
			rest[part] = part.CFrame
			if part:GetAttribute("Chunk") == "Leaf" then
				sizes[part] = part.Size
				table.insert(leafParts, part)
				center += part.Position
			end
		end
	end
	center /= math.max(#leafParts, 1)
	local show: TreeShow = { rest = rest, sizes = sizes }
	shows[model] = show

	runShow(model, show, HIT.TreeSeconds, function(t)
		local fade = math.exp(-HIT.TreeDamp * t)
		local turn = turnAround(hinge, away, HIT.TreeAngle * fade * math.sin(HIT.TreeFreq * t))
		local puff = 1 + HIT.LeafPuff * fade * math.sin(HIT.TreeFreq * t)
		for part, cframe in rest do
			local size = sizes[part]
			if size then
				part.Size = size * puff
				part.CFrame = turn * (CFrame.new(center + (cframe.Position - center) * puff) * cframe.Rotation)
			else
				part.CFrame = turn * cframe
			end
		end
	end)
end

-- Crack lines on the rock's core: one more on every hit, on the side the miner is hitting
-- (the shell that just came off shows that side). Gone when it bursts or grows back.
local cracks: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local CRACK_COLOR = Color3.fromRGB(44, 40, 38)

local function clearCracks(model: Model)
	for _, line in cracks[model] or {} do
		line:Destroy()
	end
	cracks[model] = nil
end

local function addCrack(model: Model, toPlayer: Vector3)
	local top = model:FindFirstChild("Top")
	if not top then
		return
	end
	local lines: { BasePart } = {}
	for _, line in cracks[model] or {} do
		if line.Parent then -- the safety timer may have removed old ones
			table.insert(lines, line)
		end
	end
	cracks[model] = lines
	local stage = #lines // 3 + 1 -- every crack is 3 short lines
	-- The first cracks go on the big core, later ones on the peak too.
	local target = top:FindFirstChild(if stage >= 3 and math.random() < 0.5 then "Peak" else "Crown")
	if not (target and target:IsA("BasePart")) then
		return
	end
	local cf, size = target.CFrame, target.Size
	-- The face of the part that looks most toward the miner (sides only).
	local seen = cf:VectorToObjectSpace(toPlayer)
	local normal = if math.abs(seen.X) > math.abs(seen.Z)
		then Vector3.new(math.sign(seen.X), 0, 0)
		else Vector3.new(0, 0, math.sign(seen.Z))
	local across = Vector3.new(normal.Z, 0, normal.X) -- along the face, sideways
	local depth = math.abs(normal:Dot(size)) / 2 + 0.04
	local width = math.abs(across:Dot(size))
	-- A zigzag running down from near the top of the face.
	local point = across * (math.random() - 0.5) * width * 0.6
		+ Vector3.new(0, size.Y * (0.2 + math.random() * 0.25), 0)
	for _ = 1, 3 do
		local length = size.Y * (0.18 + math.random() * 0.12)
		local tilt = (math.random() - 0.5) * 1.4
		local step = (Vector3.new(0, -math.cos(tilt), 0) + across * math.sin(tilt)) * length
		local mid = point + step / 2
		local line = Instance.new("Part")
		line.Name = "Crack"
		line.Anchored = true
		line.CanCollide = false
		line.CanQuery = false
		line.CanTouch = false
		line.CastShadow = false
		line.Material = Enum.Material.SmoothPlastic
		line.Color = CRACK_COLOR
		line.Size = Vector3.new(0.22 + 0.06 * stage, length + 0.1, 0.08)
		-- Local space of the part: lying on the face, along `step`.
		local look = CFrame.fromMatrix(normal * depth + mid, step.Unit:Cross(normal), step.Unit, normal)
		line.CFrame = cf * look
		line.Parent = workspace
		Debris:AddItem(line, 60) -- safety; normally cleared on the burst
		table.insert(lines, line)
		point += step
	end
end

-- A hard, springy squash of a rock on every hit: the core, the shells still standing and the cracks.
local function shudder(model: Model)
	local top = model:FindFirstChild("Top")
	local stump = model:FindFirstChild("Stump")
	if shows[model] or not (top and stump and stump:IsA("BasePart")) then
		return
	end
	local rest: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	local folders: { Instance } = { top }
	local cut = model:FindFirstChild("Cut")
	if cut then
		table.insert(folders, cut)
	end
	for _, folder in folders do
		for _, part in folder:GetChildren() do
			if part:IsA("BasePart") then
				rest[part] = part.CFrame
				sizes[part] = part.Size
			end
		end
	end
	for _, line in cracks[model] or {} do
		rest[line] = line.CFrame
	end
	local show: TreeShow = { rest = rest, sizes = sizes }
	shows[model] = show
	local ground = stump.Position - Vector3.new(0, stump.Size.Y / 2, 0)

	runShow(model, show, HIT.RockSeconds, function(t)
		local fade = math.exp(-HIT.RockDamp * t)
		local wave = fade * math.cos(HIT.RockFreq * t) -- starts squashed, springs back past and settles
		local down = 1 - HIT.RockSquash * wave
		local wide = 1 + HIT.RockSquash * 0.6 * wave
		local jitter = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * HIT.RockJitter * fade
		for part, cframe in rest do
			local offset = cframe.Position - ground
			local moved = ground + Vector3.new(offset.X * wide, offset.Y * down, offset.Z * wide) + jitter
			part.CFrame = CFrame.new(moved) * cframe.Rotation
			local size = sizes[part]
			if size then
				part.Size = Vector3.new(size.X * wide, size.Y * down, size.Z * wide)
			end
		end
	end)
end

-- A quick white flash over the whole node on a hit, so every hit reads at a glance.
local flashing: { [Model]: boolean } = {}
local function flash(model: Model, strength: number)
	if flashing[model] then
		return
	end
	local colors: { [BasePart]: Color3 } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			colors[part] = part.Color
		end
	end
	flashing[model] = true
	local info = TweenInfo.new(HIT.FlashSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	animate(strength, 0, info, function(amount)
		for part, color in colors do
			part.Color = color:Lerp(HIT.FlashColor, amount)
		end
	end).Completed:Connect(function()
		for part, color in colors do
			part.Color = color
		end
		flashing[model] = nil
	end)
end

-- ===== Trees breathe: the leaves sway a little in the wind (only near the camera) =====

local SWAY = {
	Range = 100, -- studs from the camera
	Degrees = 0.9, -- the main sway
	Speed = 1.1,
	FlutterDegrees = 0.3, -- a quicker small sway on top
	FlutterSpeed = 2.6,
	Wind = Vector3.new(1, 0, 0.35).Unit, -- the direction the wind blows
	Step = 1 / 30, -- seconds between updates
}

type Sway = { leaves: { [BasePart]: CFrame }, pivot: Vector3, phase: number }
local sways: { [Model]: Sway } = setmetatable({}, { __mode = "k" }) :: any

local function swayOf(model: Model): Sway?
	local found = sways[model]
	if found then
		return found
	end
	local top = model:FindFirstChild("Top")
	local trunk = top and top:FindFirstChild("Trunk")
	if not (top and trunk and trunk:IsA("BasePart")) then
		return nil
	end
	local leafRest: { [BasePart]: CFrame } = {}
	for _, part in top:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Chunk") == "Leaf" then
			leafRest[part] = part.CFrame
		end
	end
	local pivot = (trunk.CFrame * CFrame.new(0, trunk.Size.Y * 0.3, 0)).Position
	local made = { leaves = leafRest, pivot = pivot, phase = (pivot.X * 0.37 + pivot.Z * 0.61) % (math.pi * 2) }
	sways[model] = made
	return made
end

local function startSway()
	local axis = UP:Cross(SWAY.Wind)
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < SWAY.Step then
			return
		end
		last = now
		local root = workspace:FindFirstChild(GatherConfig.FolderName)
		local trees = root and root:FindFirstChild("Trees")
		local camera = workspace.CurrentCamera
		if not (trees and camera) then
			return
		end
		local eye = camera.CFrame.Position
		for _, model in trees:GetChildren() do
			-- A tree in a show (hit, regrow) or not yet set up is left alone.
			if model:IsA("Model") and not shows[model] and model:GetAttribute("Look") ~= nil then
				local stump = model:FindFirstChild("Stump")
				local top = model:FindFirstChild("Top")
				local crown = top and top:FindFirstChild("Crown")
				local standing = crown ~= nil and crown:IsA("BasePart") and crown.Transparency < 1
				if standing and stump and stump:IsA("BasePart") and (stump.Position - eye).Magnitude < SWAY.Range then
					local sway = swayOf(model)
					if sway then
						local angle = math.rad(SWAY.Degrees) * math.sin(now * SWAY.Speed + sway.phase)
							+ math.rad(SWAY.FlutterDegrees) * math.sin(now * SWAY.FlutterSpeed + sway.phase * 1.7)
						local turn = CFrame.new(sway.pivot)
							* CFrame.fromAxisAngle(axis, angle)
							* CFrame.new(-sway.pivot)
						for part, cframe in sway.leaves do
							part.CFrame = turn * cframe
						end
					end
				end
			end
		end
	end)
end

-- The server has put the tree back in full; here it grows from tiny to full size
-- around the ground under the stump, and ends exactly where the server has it.
local function onRegrow(data: { [string]: any })
	local model: Model? = data.model
	if not model then
		return
	end
	stopShow(model)
	clearCracks(model)
	-- Too far to see: leave the model exactly as the server has it (full size, in place).
	if tooFar(model:GetPivot().Position, nil) then
		return
	end

	local rest: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			rest[part] = part.CFrame
			sizes[part] = part.Size
		end
	end
	local show = { rest = rest }
	shows[model] = show

	-- A node may stand bigger or smaller than its template: grow to its own size.
	local full = model:GetScale()
	model:ScaleTo(full * 0.05)
	local info = TweenInfo.new(data.growSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local grow = animate(0.05, 1, info, function(scale)
		if shows[model] == show then
			model:ScaleTo(full * math.max(scale, 0.05))
		end
	end)
	-- A small puff where it sprouts.
	local stump = model:FindFirstChild("Stump")
	local base = if stump and stump:IsA("BasePart") then stump.Position else model:GetPivot().Position
	local topFolder = model:FindFirstChild("Top")
	local rock = topFolder ~= nil and topFolder:FindFirstChild("Trunk") == nil
	if rock then
		stoneDust(base, 4)
	else
		dust(base, 4)
	end
	grow.Completed:Connect(function()
		model:ScaleTo(full)
		for part, size in sizes do
			part.Size = size
		end
		putBack(show)
		if shows[model] == show then
			shows[model] = nil
		end
		-- Ready again: a pop of leaves (trees) or grit (rocks) and a little sparkle.
		local crown = topFolder and topFolder:FindFirstChild("Crown")
		local at = if crown and crown:IsA("BasePart") then crown.Position else base
		if rock then
			stoneChips(at, 10, 14)
		else
			leaves(at, 16, 9)
		end
		burst(at, {
			colors = { Color3.fromRGB(255, 255, 220), Color3.fromRGB(255, 230, 140) },
			size = { 0.5, 0 },
			lifetime = { 0.4, 0.8 },
			speed = { 4, 10 },
			spread = 180,
			gravity = -2,
			count = 10,
		})
	end)
end

-- ===== The swing: a low-poly axe / pickaxe in the gatherer's hand, on every screen =====
-- Our kits are not Roblox Tools, so the gathering tool is drawn here. On the plain R15 hero (HeroPose)
-- the kit weapon hides, the tool is welded into the right hand and HeroPose swings both arms (Nir 3.12:
-- the tool floated beside the body). Anyone HeroPose does not pose keeps the old drawn swing: the
-- tool appears at the right shoulder and chops toward the tree or rock. It fades when gathering stops.

type Ghost = {
	model: Model,
	parts: { BasePart },
	rest: { [BasePart]: CFrame }, -- each part's offset from the grip
	root: BasePart,
	target: Vector3,
	started: number,
	windup: number,
	from: number, -- angle the swing started from
	now: number, -- angle drawn last frame
	kind: string,
	tier: GatherFunConfig.ToolTier, -- the tool look it was built with (rebuilt after an upgrade)
	held: boolean, -- welded in the hand and swung by HeroPose (else drawn at the shoulder)
	hidden: { BasePart }, -- the kit weapon's parts, hidden while the tool is out
	quiet: { [Instance]: boolean }, -- the kit weapon's emitters and lights switched off (their old Enabled)
	fight: RBXScriptConnection?, -- drops the tool the moment the hero starts any action
	follow: { bone: Bone, offset: CFrame }?, -- a rigged look: the tool rides its hand bone (anchored)
}

local REST_ANGLE = math.rad(35) -- 0 = tool straight up; positive leans it forward toward the target
local RAISED_ANGLE = math.rad(-45)
local STRUCK_ANGLE = math.rad(115)
local RECOIL_ANGLE = math.rad(95)
local RAISE_SHARE = 0.75 -- part of the wind-up spent raising the tool; the rest is the strike down
local RECOIL_SECONDS = 0.08
local SETTLE_SECONDS = 0.2
local LINGER_SECONDS = 0.9 -- with no new swing, the tool fades out after this
local FADE_OUT = 0.3
local SHOULDER = Vector3.new(1.6, 1.3, -0.6) -- grip point, from the HumanoidRootPart (right, up, forward)
-- In the hand: the R15 RightGripAttachment points +Y out of the fist along the thumb and +Z up the
-- back of the hand, so the tool's striking side (-Z) leads the chop. The fist closes this far up the
-- handle (the handle runs from -0.2 to 3.4 in grip space).
local HAND_GRIP_AT = 0.5
local HELD_SECONDS = 1.6 -- with no new swing, a held tool fades out after this

local ghosts: { [Model]: Ghost } = {}
local ghostConnection: RBXScriptConnection? = nil
local followConnection: RBXScriptConnection? = nil

local function toolPart(
	model: Model,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	rest: { [BasePart]: CFrame },
	glow: boolean?
)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Size = size
	part.Color = color
	part.Parent = model
	rest[part] = offset
end

-- The tool tier a player owns (GatherFunConfig.Tools, from the server's player attribute).
local function tierOf(player: Player?): GatherFunConfig.ToolTier
	local level = player and player:GetAttribute(GatherFunConfig.ToolAttribute)
	return GatherFunConfig.Tools[if type(level) == "number" then level else 1] or GatherFunConfig.Tools[1]
end

-- The tool in grip space: the handle runs up +Y from the grip, the striking side faces -Z (forward).
-- Better tools (GatherFun) get other colours, and the best one a shining head and a bigger blade.
local function buildTool(kind: string, tier: GatherFunConfig.ToolTier): (Model, { [BasePart]: CFrame })
	local model = Instance.new("Model")
	model.Name = "GatherTool"
	local rest: { [BasePart]: CFrame } = {}
	local head = tier.Head
	local glow = tier.Glow
	local big = if glow then 1.3 else 1
	toolPart(model, Vector3.new(0.3, 3.6, 0.3), CFrame.new(0, 1.6, 0), tier.Handle, rest)
	if kind == "Rock" then
		-- pickaxe: a bar across the top, both ends bent down
		toolPart(model, Vector3.new(0.3, 0.35, 2.4 * big), CFrame.new(0, 3.3, 0), head, rest, glow)
		toolPart(
			model,
			Vector3.new(0.22, 0.3, 0.7),
			CFrame.new(0, 3.1, -1.35 * big) * CFrame.Angles(-0.5, 0, 0),
			head,
			rest,
			glow
		)
		toolPart(
			model,
			Vector3.new(0.22, 0.3, 0.7),
			CFrame.new(0, 3.1, 1.35 * big) * CFrame.Angles(0.5, 0, 0),
			head,
			rest,
			glow
		)
	else
		-- axe: a wide blade on the forward side
		toolPart(model, Vector3.new(0.2, 1.1 * big, 1.0 * big), CFrame.new(0, 3.0, -0.6 * big), head, rest, glow)
		toolPart(model, Vector3.new(0.24, 0.5, 0.3), CFrame.new(0, 3.0, 0.2), head, rest, glow)
	end
	if glow then
		for part in rest do
			if part.Material == Enum.Material.Neon then
				local light = Instance.new("PointLight")
				light.Color = head
				light.Range = 8
				light.Brightness = 1.5
				light.Parent = part
				break
			end
		end
	end
	model.Parent = workspace
	return model, rest
end

local function angleAt(ghost: Ghost, t: number): number
	local raiseEnd = ghost.windup * RAISE_SHARE
	if t < raiseEnd then
		local u = t / raiseEnd
		return ghost.from + (RAISED_ANGLE - ghost.from) * (1 - (1 - u) ^ 2)
	elseif t < ghost.windup then
		local u = (t - raiseEnd) / (ghost.windup - raiseEnd)
		return RAISED_ANGLE + (STRUCK_ANGLE - RAISED_ANGLE) * u * u
	elseif t < ghost.windup + RECOIL_SECONDS then
		return STRUCK_ANGLE + (RECOIL_ANGLE - STRUCK_ANGLE) * (t - ghost.windup) / RECOIL_SECONDS
	elseif t < ghost.windup + RECOIL_SECONDS + SETTLE_SECONDS then
		local u = (t - ghost.windup - RECOIL_SECONDS) / SETTLE_SECONDS
		return RECOIL_ANGLE + (REST_ANGLE - RECOIL_ANGLE) * u
	end
	return REST_ANGLE
end

local function dropGhost(character: Model)
	local ghost = ghosts[character]
	if ghost then
		ghost.model:Destroy()
		for _, part in ghost.hidden do
			part.LocalTransparencyModifier = 0
		end
		for item, enabled in ghost.quiet do
			(item :: any).Enabled = enabled
		end
		if ghost.fight then
			ghost.fight:Disconnect()
		end
		ghosts[character] = nil
	end
end

-- The kit weapon (KitVisuals' "KitWeapon"), hidden on this screen while the tool is out: its parts,
-- and its glow (Asta 3 on #174: Stormrend's sparks, haze, embers and light floated around the axe).
local function hideWeapon(character: Model): ({ BasePart }, { [Instance]: boolean })
	local hidden, quiet = {}, {}
	local weapon = character:FindFirstChild("KitWeapon")
	if weapon then
		for _, item in weapon:GetDescendants() do
			if item:IsA("BasePart") then
				item.LocalTransparencyModifier = 1
				table.insert(hidden, item)
			elseif item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Beam") or item:IsA("Trail") then
				local glow = item :: any
				quiet[item] = glow.Enabled
				glow.Enabled = false
				if item:IsA("ParticleEmitter") then
					item:Clear()
				end
			end
		end
	end
	return hidden, quiet
end

-- The rigged look's (SwappedVisual) right-hand bone and its grip attachment, or nil.
local function visualHand(visual: Instance): (Bone?, Attachment?)
	if visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return nil, nil
	end
	local bone: Bone? = nil
	local grip: Attachment? = nil
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("Bone") then
			if descendant.Name == "RightHand" then
				bone = descendant
			end
		elseif
			descendant:IsA("Attachment")
			and (descendant.Name == "RightGripAttachment" or descendant.Name == "RightGrip")
		then
			if descendant.Parent and descendant.Parent:IsA("BasePart") then
				grip = descendant
			end
		end
	end
	return bone, grip
end

-- A bone's rest pose in the world: its part x the chain of Bone.CFrame, with no Transform (WorldCFrame
-- would include the parents' animation).
local function boneRest(bone: Bone): CFrame?
	local rest = bone.CFrame
	local parent = bone.Parent
	while parent and parent:IsA("Bone") do
		rest = parent.CFrame * rest
		parent = parent.Parent
	end
	return if parent and parent:IsA("BasePart") then parent.CFrame * rest else nil
end

-- Puts the tool into the right hand at the grip. A plain R15 hero: welded to its RightHand. A hero in
-- a rigged look (SwappedVisual, Asta 4.12 on #239): its invisible R15 hand sits 2-5 studs from the
-- visible fist, so the tool rides the look's RightHand BONE instead (anchored, moved every frame by
-- stepGhosts; the grip offset is measured at rest from the look's own RightGrip attachment, like
-- KitVisuals' GripProxy). Returns false (the old drawn swing at the shoulder) when no hand fits.
local function holdInHand(character: Model, rest: { [BasePart]: CFrame }): (boolean, { bone: Bone, offset: CFrame }?)
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if visual then
		local bone, grip = visualHand(visual)
		local restCFrame = if bone then boneRest(bone) else nil
		if not (bone and grip and restCFrame) then
			return false, nil
		end
		-- the looks' RightGrip faces the other way from the R15 RightGripAttachment (Asta 4.12: the
		-- tool head pointed back past the elbow on all 5 classes): turn it half round on X
		local offset =
			restCFrame:ToObjectSpace(grip.WorldCFrame * CFrame.Angles(math.pi, 0, 0) * CFrame.new(0, -HAND_GRIP_AT, 0))
		for part in rest do
			part.Anchored = true
			part.CanCollide = false
		end
		return true, { bone = bone, offset = offset }
	end
	local hand = character:FindFirstChild("RightHand")
	local grip = hand and hand:FindFirstChild("RightGripAttachment")
	if not (hand and hand:IsA("BasePart") and grip and grip:IsA("Attachment")) then
		return false, nil
	end
	local base = grip.CFrame * CFrame.new(0, -HAND_GRIP_AT, 0)
	for part, offset in rest do
		part.Anchored = false
		part.Massless = true
		part.CFrame = hand.CFrame * base * offset
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = part
		weld.C0 = base * offset
		weld.Parent = part
	end
	return true, nil
end

-- Tools riding a rigged look's hand bone: moved after the Animator's step (PreSimulation), so the
-- bone pose is this frame's, not the last one.
local function followHands()
	for _, ghost in ghosts do
		local follow = ghost.follow
		if ghost.held and follow and follow.bone.Parent then
			local hand = follow.bone.TransformedWorldCFrame * follow.offset
			for _, part in ghost.parts do
				part.CFrame = hand * ghost.rest[part]
			end
		end
	end
end

local function stepGhosts()
	local now = os.clock()
	for character, ghost in ghosts do
		local t = now - ghost.started
		local linger = if ghost.held then HELD_SECONDS else RECOIL_SECONDS + SETTLE_SECONDS + LINGER_SECONDS
		local over = t - (ghost.windup + linger)
		if not ghost.root:IsDescendantOf(workspace) or over > FADE_OUT then
			dropGhost(character)
			continue
		end
		if ghost.held then
			local fade = if over > 0 then over / FADE_OUT else 0
			for _, part in ghost.parts do
				part.Transparency = fade
			end
			-- every frame: the camera's fade-near also writes LocalTransparencyModifier (Asta 3 on #174)
			for _, part in ghost.hidden do
				part.LocalTransparencyModifier = 1
			end
			continue
		end
		local angle = angleAt(ghost, t)
		ghost.now = angle
		local grip = ghost.root.CFrame:PointToWorldSpace(SHOULDER)
		local flat = Vector3.new(ghost.target.X, grip.Y, ghost.target.Z)
		local facing = if (flat - grip).Magnitude > 0.1 then CFrame.lookAt(grip, flat) else CFrame.new(grip)
		local gripCFrame = facing * CFrame.Angles(-angle, 0, 0)
		local fade = if over > 0 then over / FADE_OUT else 0
		for _, part in ghost.parts do
			part.CFrame = gripCFrame * ghost.rest[part]
			part.Transparency = fade
		end
	end
	if next(ghosts) == nil and ghostConnection then
		ghostConnection:Disconnect()
		ghostConnection = nil
		if followConnection then
			followConnection:Disconnect()
			followConnection = nil
		end
	end
end

-- A player starts a swing at a tree or rock. The strike lands after `windup` seconds,
-- when the server's hit arrives. A new swing starts from wherever the tool is now.
local function onSwing(data: { [string]: any })
	local player: Player? = data.player
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and root) or tooFar(root.Position, player) then
		return
	end
	-- Our own character turns to face what it hits, but only while standing still,
	-- so it never fights the thumbstick when walking past.
	local target: Vector3 = data.target
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if player == localPlayer and humanoid and humanoid.MoveDirection.Magnitude < 0.1 then
		local flat = Vector3.new(target.X, root.Position.Y, target.Z)
		if (flat - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end
	local kind: string = if data.tool == "Rock" then "Rock" else "Tree"
	local tier = tierOf(player)
	local existing = ghosts[character]
	if existing and (existing.kind ~= kind or existing.tier ~= tier) then
		dropGhost(character)
		existing = nil
	end
	local ghost: Ghost
	if existing then
		ghost = existing
	else
		local model, rest = buildTool(kind, tier)
		local parts: { BasePart } = {}
		for part in rest do
			table.insert(parts, part)
		end
		local held, follow = false, nil
		if HeroPose.drives(character) then
			held, follow = holdInHand(character, rest)
		end
		ghost = {
			model = model,
			parts = parts,
			rest = rest,
			root = root,
			target = target,
			started = 0,
			windup = 0,
			from = REST_ANGLE,
			now = REST_ANGLE,
			kind = kind,
			tier = tier,
			held = held,
			hidden = {},
			quiet = {},
			fight = nil,
			follow = follow,
		}
		if held then
			ghost.hidden, ghost.quiet = hideWeapon(character)
		end
		-- Any action (an attack, a guard, a dodge) puts the tool away at once and the weapon back
		-- (Asta 3 on #174: the hero swung the sword attacks with the axe). In BOTH modes: the drawn
		-- swing (rigged heroes, BOB 4.12) otherwise hung in the air through the attack until its linger.
		ghost.fight = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
			if state ~= nil and state ~= "Idle" then
				dropGhost(character)
			end
		end)
		ghosts[character] = ghost
	end
	ghost.root = root
	ghost.target = target
	ghost.started = os.clock()
	ghost.windup = data.windup
	ghost.from = ghost.now
	if ghost.held then
		HeroPose.gather(character, kind, data.windup)
	end
	if not ghostConnection then
		ghostConnection = RunService.RenderStepped:Connect(stepGhosts)
		followConnection = RunService.PreSimulation:Connect(followHands)
	end
end

-- ===== Events from the server =====

local FLING_SECONDS = 0.45 -- a cut piece's heavy arc down to the ground
local FLING_DISTANCE = 4 -- studs it lands away from where it was cut, toward the player
local FLING_REST = 0.7 -- it lies on the ground this long before it fades

-- A copy of the cut piece tears off toward the player in a short, heavy arc,
-- lands on the ground with a thud of dust, lies there a moment and fades.
-- A tree piece flies as a short thick log, a rock piece as a big grey chunk.
local function flingSlice(piece: { [string]: any }, toward: Vector3, log: boolean, ground: number)
	local size: Vector3 = piece.size
	local flying: BasePart
	local start: CFrame
	local lying: CFrame -- how it is turned when it lies on the ground
	local height: number -- how high its middle is when it lies
	if log then
		-- The log runs along the piece's longest side and is as thick as its other two sides
		-- together. A cylinder lies along X, so turn X onto that side.
		local along, length, width
		if size.Z >= size.X and size.Z >= size.Y then
			along, length, width = CFrame.Angles(0, math.pi / 2, 0), size.Z, math.sqrt(size.X * size.Y)
		elseif size.Y >= size.X then
			along, length, width = CFrame.Angles(0, 0, math.pi / 2), size.Y, math.sqrt(size.X * size.Z)
		else
			along, length, width = CFrame.identity, size.X, math.sqrt(size.Y * size.Z)
		end
		start = piece.cframe * along
		flying = makeLog(start, length, width, piece.color, false)
		lying = CFrame.Angles(0, math.random() * math.pi * 2, 0) -- the log lies on its side
		height = width / 2
	else
		start = piece.cframe
		flying = copyOf(piece)
		-- The chunk lies flat: its thinnest side points up.
		local flat
		if size.X <= size.Y and size.X <= size.Z then
			flat, height = CFrame.Angles(0, 0, math.pi / 2), size.X / 2
		elseif size.Z <= size.Y then
			flat, height = CFrame.Angles(math.pi / 2, 0, 0), size.Z / 2
		else
			flat, height = CFrame.identity, size.Y / 2
		end
		lying = CFrame.Angles(0, math.random() * math.pi * 2, 0) * flat
	end
	Debris:AddItem(flying, FLING_SECONDS + FLING_REST + 0.6)

	local from = start.Position
	local land = from + toward * FLING_DISTANCE
	local finish = CFrame.new(land.X, ground + height, land.Z) * lying
	local flight = animate(0, 1, TweenInfo.new(FLING_SECONDS, Enum.EasingStyle.Linear), function(u)
		if flying.Parent then
			local arc = Vector3.new(0, math.sin(u * math.pi) * 3, 0)
			flying.CFrame = CFrame.new(from:Lerp(finish.Position, u * u) + arc)
				* start.Rotation:Lerp(finish.Rotation, u)
			fitEnds(flying)
		end
	end)
	flight.Completed:Connect(function()
		if not flying.Parent then
			return
		end
		flying.CFrame = finish
		fitEnds(flying)
		-- The thud where it lands.
		local spot = Vector3.new(land.X, ground + 0.5, land.Z)
		if log then
			dust(spot, 5)
			woodChips(spot, 10)
		else
			stoneDust(spot, 8)
			stoneChips(spot, 16, 16)
		end
		local fade = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, FLING_REST)
		TweenService:Create(flying, fade, { Transparency = 1 }):Play()
		for _, disc in endsOf[flying] or {} do
			TweenService:Create(disc, fade, { Transparency = 1 }):Play()
		end
	end)
end

-- The ground under a node: the bottom of its stump.
local function groundOf(model: Model?, piece: { [string]: any }): number
	local stump = model and model:FindFirstChild("Stump")
	if stump and stump:IsA("BasePart") then
		return stump.Position.Y - stump.Size.Y / 2
	end
	return piece.cframe.Position.Y - piece.size.Y / 2
end

local function onHit(data: { [string]: any })
	local position: Vector3 = data.piece.cframe.Position
	if tooFar(position, data.chopper) then
		return
	end
	flingSlice(data.piece, data.toPlayer, data.item ~= "Stone", groundOf(data.model, data.piece))
	if data.quiet then
		return -- one of many slices a blast knocks off: one loud hit already shows the total
	end
	if data.model then
		flash(data.model, HIT.FlashStrength)
	end
	if data.item == "Stone" then
		if data.model then
			stopShow(data.model) -- read the rock at rest, so the new crack sits on it and joins the squash
			addCrack(data.model, data.toPlayer)
			shudder(data.model)
		end
		stoneChips(position, 26, 30)
		sparks(position, 12)
		stoneDust(position, 4)
	else
		if data.model then
			wobble(data.model, data.away)
		end
		woodChips(position, 26)
		leaves(data.crown, 10, 6)
	end
	if data.crit then
		-- A lucky hit (GatherFun): a bright gold burst everyone sees.
		burst(position, {
			colors = { Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 170, 40) },
			size = { 0.9, 0 },
			lifetime = { 0.3, 0.6 },
			speed = { 18, 34 },
			spread = 180,
			gravity = -10,
			count = 30,
		})
	end
	if data.chopper == localPlayer then
		if data.crit then
			floatingText(
				position + Vector3.new(0, 3, 0),
				`CRIT! +{data.amount} {data.item}`,
				Color3.fromRGB(255, 200, 60),
				56
			)
			cameraShake(2.6, 0.25)
			fovPunch(-8, 0.3)
			vibrate(true)
		else
			floatingText(
				position + Vector3.new(0, 2, 0),
				`+{data.amount} {data.item}`,
				Color3.fromRGB(255, 225, 140),
				36
			)
			cameraShake(1.2, 0.15)
			fovPunch(-4, 0.2)
			vibrate(false)
		end
	end
end

local function onCreak(data: { [string]: any })
	leaves(data.position, 25, 8)
	cameraShake(0.5, 0.5)
end

local function onImpact(data: { [string]: any })
	local hinge: Vector3 = data.hinge
	local trunkEnd: Vector3 = data.trunkEnd

	-- Dust all along the fallen trunk, and a big burst at the crown.
	for i = 0, 4 do
		dust(hinge:Lerp(trunkEnd, i / 4), 12)
	end
	dust(data.crown, 25)
	leaves(data.crown, 60, 22)
	shockwave(data.crown)

	-- Everyone nearby feels the ground shake; the chopper feels it most.
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if data.chopper == localPlayer then
		cameraShake(4, 0.6)
		fovPunch(8, 0.6)
		vibrate(true)
	elseif root and (root.Position - data.crown).Magnitude < 80 then
		cameraShake(2, 0.4)
	end
end

-- A copy between the camera and the player slowly turns see-through, so a falling
-- tree or a crumbling rock never swallows the screen, and fades back once it's out of the way.
-- Returns a function to call on every step, after the copies have moved.
local function viewFader(copies: { BasePart }): () -> ()
	local lastStep = os.clock()
	return function()
		local eye = workspace.CurrentCamera.CFrame.Position
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local target = if root then root.Position else eye
		local now = os.clock()
		local fade = (now - lastStep) / FADE_SECONDS * SEE_THROUGH
		lastStep = now
		for _, copy in copies do
			local goal = if blocksView(copy, eye, target) then SEE_THROUGH else 0
			if goal > copy.Transparency then
				copy.Transparency = math.min(goal, copy.Transparency + fade)
			else
				copy.Transparency = math.max(goal, copy.Transparency - fade)
			end
		end
	end
end

-- The server has hidden the real top of the tree. This screen plays the whole fall
-- with copies: creak, fall, drop, impact, then the pieces fly to the chopper.
local function onFall(data: { [string]: any })
	local model: Model? = data.model
	if model then
		stopShow(model)
	end
	local hinge: Vector3 = data.hinge
	if tooFar(hinge, data.chopper) then
		return
	end
	local away: Vector3 = data.away
	local pieces: { { [string]: any } } = data.pieces

	-- Safety: even if something breaks mid-fall, the copies don't stay forever.
	local lifetime = data.creakSeconds + data.fallSeconds + DROP_SECONDS + data.shatterDelay + 2
	local copies: { BasePart } = {}
	for _, piece in pieces do
		local copy = copyOf(piece)
		Debris:AddItem(copy, lifetime)
		table.insert(copies, copy)
	end

	local fadeCopies = viewFader(copies)
	local function lean(angle: number, drop: number): CFrame
		local turn = CFrame.new(0, -drop, 0) * turnAround(hinge, away, angle)
		for i, piece in pieces do
			copies[i].CFrame = turn * piece.cframe
		end
		fadeCopies()
		return turn
	end

	-- Where the crown starts; the trunk is always the first piece.
	local top = model and model:FindFirstChild("Top")
	local crownPart = top and top:FindFirstChild("Crown")
	local crown: CFrame = if crownPart and crownPart:IsA("BasePart") then crownPart.CFrame else pieces[#pieces].cframe
	local trunk = pieces[1]

	-- 1. Creak: a slow, small lean that builds tension.
	onCreak({ position = crown.Position })
	local creakInfo = TweenInfo.new(data.creakSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	animate(0, math.rad(6), creakInfo, function(angle)
		lean(angle, 0)
	end).Completed:Wait()

	-- 2. Fall: speeds up all the way down, like a real tree.
	local fallInfo = TweenInfo.new(data.fallSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animate(math.rad(6), math.rad(88), fallInfo, function(angle)
		lean(angle, 0)
	end).Completed:Wait()

	-- The hinge is at the height of the cut, so the lying tree would float.
	-- Drop it the last bit onto the ground.
	local drop = hinge.Y - trunk.size.X / 2
	local dropInfo = TweenInfo.new(DROP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animate(0, drop, dropInfo, function(d)
		lean(math.rad(88), d)
	end).Completed:Wait()
	local fallen = lean(math.rad(88), drop)

	-- 3. Impact: a big show on every screen.
	local trunkPosition = (fallen * trunk.cframe).Position
	onImpact({
		chopper = data.chopper,
		crown = (fallen * crown).Position,
		hinge = hinge,
		trunkEnd = trunkPosition + (trunkPosition - hinge),
	})

	-- 4. Shatter: the fallen tree breaks into pieces that fly into the chopper.
	task.wait(data.shatterDelay)
	local lying = {}
	for i, piece in pieces do
		local copy = table.clone(piece)
		copy.cframe = copies[i].CFrame
		table.insert(lying, copy)
		copies[i]:Destroy()
	end
	shatterToPlayer({ chopper = data.chopper, pieces = lying, bonus = data.bonus, item = data.item })
end

-- The big crack when a rock breaks: dust all around, chips, sparks and a shockwave.
local function onCrack(data: { [string]: any }, base: Vector3, crown: Vector3)
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		stoneDust(base + Vector3.new(math.cos(angle) * 5, 1, math.sin(angle) * 5), 10)
	end
	stoneDust(crown, 25)
	stoneChips(crown, 90, 45)
	sparks(crown, 40)
	shockwave(base)

	-- Everyone nearby feels the ground shake; the miner feels it most.
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if data.chopper == localPlayer then
		cameraShake(4, 0.6)
		fovPunch(8, 0.6)
		vibrate(true)
	elseif root and (root.Position - base).Magnitude < 80 then
		cameraShake(2, 0.4)
	end
end

-- The server has hidden the real top of the rock. This screen plays the whole crumble
-- with copies: a rumble that grows, the crack, then the pieces fly to the miner.
local function onCrumble(data: { [string]: any })
	local model: Model? = data.model
	if model then
		stopShow(model)
		clearCracks(model)
	end
	local pieces: { { [string]: any } } = data.pieces
	local rumbleSeconds: number = data.rumbleSeconds
	if #pieces == 0 or tooFar(pieces[1].cframe.Position, data.chopper) then
		return
	end

	-- Safety: even if something breaks mid-rumble, the copies don't stay forever.
	local copies: { BasePart } = {}
	for _, piece in pieces do
		local copy = copyOf(piece)
		Debris:AddItem(copy, rumbleSeconds + data.shatterDelay + 2)
		table.insert(copies, copy)
	end

	-- Where the rock stands: the middle of its pieces, and the ground under it.
	local crown = Vector3.zero
	for _, piece in pieces do
		crown += piece.cframe.Position
	end
	crown /= math.max(#pieces, 1)
	local ground = 0
	local stump = model and model:FindFirstChild("Stump")
	if stump and stump:IsA("BasePart") then
		ground = stump.Position.Y - stump.Size.Y / 2
	end
	local base = Vector3.new(crown.X, ground + 0.5, crown.Z)

	-- 1. Rumble: the rock jitters, harder and harder, and dust leaks out at its foot.
	local fadeCopies = viewFader(copies)
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = root ~= nil and (root.Position - base).Magnitude < 60
	local started = os.clock()
	local nextPuff = 0
	local done = Instance.new("BindableEvent")
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.min((os.clock() - started) / rumbleSeconds, 1)
		local strength = 0.05 + 0.55 * t * t
		for i, piece in pieces do
			local shake = Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.5, math.random() - 0.5)
			local tilt =
				CFrame.Angles((math.random() - 0.5) * strength * 0.08, 0, (math.random() - 0.5) * strength * 0.08)
			copies[i].CFrame = piece.cframe * tilt + shake * strength
		end
		fadeCopies()
		if near then
			local x = (math.random() - 0.5) * strength * 2
			local y = (math.random() - 0.5) * strength * 2
			CameraNudge.add(CFrame.Angles(math.rad(x), math.rad(y), 0)) -- undone next frame (no drift)
		end
		if t >= nextPuff then
			nextPuff += 0.25
			stoneDust(base, 6)
			stoneChips(base + Vector3.new(0, 2, 0), 8, 18)
		end
		if t >= 1 then
			connection:Disconnect()
			done:Fire()
		end
	end)
	done.Event:Wait()
	done:Destroy()

	-- 2. Crack: a big show on every screen.
	onCrack(data, base, crown)

	-- 3. Shatter: the rock breaks into chunks that fly into the miner.
	task.wait(data.shatterDelay)
	for _, copy in copies do
		copy:Destroy()
	end
	shatterToPlayer({ chopper = data.chopper, pieces = pieces, bonus = data.bonus, item = data.item })
end

function Fx.start()
	baseFov = workspace.CurrentCamera.FieldOfView
	watchFades()
	startSway()
	Net.getEvent("GatherFx").OnClientEvent:Connect(function(kind: string, data: { [string]: any })
		if kind == "swing" then
			onSwing(data)
		elseif kind == "hit" then
			onHit(data)
		elseif kind == "fall" then
			task.spawn(onFall, data)
		elseif kind == "crumble" then
			task.spawn(onCrumble, data)
		elseif kind == "regrow" then
			onRegrow(data)
		end
	end)
end

return Fx

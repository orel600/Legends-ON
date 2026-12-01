--!strict
-- Ground warnings for creature leaps and charges (CreatureTelegraphConfig). Listens to the server's
-- "AttackStarted" combat event; draws a landing circle (Leap movement, toward the locked target) or a
-- lane (Dash movement, along the aim) for the action's windup, getting brighter as the hit nears.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local Config = require(ReplicatedStorage.Shared.Config.CreatureTelegraphConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local CreatureTelegraphs = {}

local function groundY(position: Vector3, ignore: Instance): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore }
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else position.Y
end

local function marker(
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	seconds: number,
	round: boolean,
	look: { Transparency: number, FinalTransparency: number, PulseSeconds: number? }?
)
	local fade = look or Config
	local part = Instance.new("Part")
	part.Name = "CreatureTelegraph"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = fade.Transparency
	if round then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(Config.Thickness, size.X, size.Z)
		part.CFrame = cframe * CFrame.Angles(0, 0, math.rad(90))
	else
		part.Size = Vector3.new(size.X, Config.Thickness, size.Z)
		part.CFrame = cframe
	end
	part.Parent = workspace
	local pulse = look and look.PulseSeconds
	if pulse and pulse > 0 then
		-- Asta pass 4: a blinking warning reads on a phone; a slow fade did not.
		TweenService:Create(
			part,
			TweenInfo.new(pulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = fade.FinalTransparency }
		):Play()
	else
		TweenService:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
			Transparency = fade.FinalTransparency,
		}):Play()
	end
	task.delay(seconds, function()
		part:Destroy()
	end)
end

local function shows(attacker: Model): boolean
	local typeId = attacker:GetAttribute("Creature")
	if type(typeId) ~= "string" then
		return false
	end
	return Config.AllCreatures
		or Config.Slots[typeId] == true
		or (Config.WildBoss and attacker:GetAttribute("WildBoss") == true)
end

-- Gauche 3: the creature's real melee hit shape on the ground during its windup (open world).
local function meleeWarning(attacker: Model, action: any, aim: any)
	local Melee = Config.Melee
	if not Melee.Enabled or action.Movement or not action.Shape or action.Windup < Melee.MinWindup then
		return
	end
	if type(attacker:GetAttribute("Creature")) ~= "string" then
		return -- creatures only (never players or dummies)
	end
	local room = attacker:GetAttribute("Room")
	if Melee.OpenWorldOnly and type(room) == "number" and room <= WildConfig.FirstRoomId then
		return
	end
	local from = attacker:GetPivot().Position
	local look = if typeof(aim) == "Vector3" then Vector3.new(aim.X, 0, aim.Z) else Vector3.zero
	if look.Magnitude < 0.01 then
		local pivotLook = attacker:GetPivot().LookVector
		look = Vector3.new(pivotLook.X, 0, pivotLook.Z)
	end
	if look.Magnitude < 0.01 then
		return
	end
	local direction = look.Unit
	local y = groundY(from, attacker) + Melee.HeightAboveGround
	local base = Vector3.new(from.X, y, from.Z)
	local shape = action.Shape
	local seconds = action.Windup
	if shape.Kind == "Box" then
		-- Asta pass 4: the lane hid under the body. It now starts at the body's front edge and reaches
		-- at least Melee.MinReach past it, with an arrow tip pointing at you.
		local body = attacker.PrimaryPart
		local half = if body then math.max(body.Size.X, body.Size.Z) / 2 else 1.5
		local reach = math.max(action.Range, half + Melee.MinReach)
		local length = reach - half
		local width = math.max(shape.Width, Melee.MinWidth)
		local centre = base + direction * (half + length / 2)
		marker(
			Vector3.new(width, 0, length),
			CFrame.lookAt(centre, centre + direction),
			Config.LeapColor,
			seconds,
			false,
			Melee
		)
		local tip = base + direction * reach
		for _, side in { -1, 1 } do
			local arm = CFrame.lookAt(tip, tip + direction)
				* CFrame.Angles(0, math.rad(35 * side), 0)
				* CFrame.new(0, 0, width * 0.35)
			marker(Vector3.new(0.6, 0, width * 0.75), arm, Config.LeapColor, seconds, false, Melee)
		end
	elseif shape.Kind == "Sphere" then
		local centre = base + direction * action.Range
		local d = shape.Radius * 2
		marker(Vector3.new(d, 0, d), CFrame.new(centre), Config.LeapColor, seconds, true, Melee)
	elseif shape.Kind == "Cone" then
		local centre = base + direction * (action.Range / 2)
		marker(Vector3.new(action.Range, 0, action.Range), CFrame.new(centre), Config.LeapColor, seconds, true, Melee)
	elseif shape.Kind == "AreaBox" then
		marker(
			Vector3.new(shape.Size.X, 0, shape.Size.Z),
			CFrame.lookAt(base, base + direction),
			Config.LeapColor,
			seconds,
			false,
			Melee
		)
	end
end

local function onAttack(payload: { [string]: any })
	local attacker = payload.attacker
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") then
		return
	end
	if not shows(attacker) then
		local actionId = payload.actionId
		local action = if type(actionId) == "string" then Actions.get(actionId) else nil
		if action then
			meleeWarning(attacker, action, payload.aim)
		end
		return
	end
	local actionId = payload.actionId
	local action = if type(actionId) == "string" then Actions.get(actionId) else nil
	local movement = action and action.Movement
	if action and not movement and attacker:GetAttribute("WildBoss") == true then
		-- The open-world boss's slam: a ring on the ground for its windup (a second cue next to the
		-- body's warning fill), sized to its reach around it.
		local from = attacker:GetPivot().Position
		local reach = (action.Range or 8) * 2
		local y = groundY(from, attacker) + Config.HeightAboveGround
		marker(Vector3.new(reach, 0, reach), CFrame.new(from.X, y, from.Z), Config.SlamColor, action.Windup, true)
		return
	end
	if not action or not movement then
		return
	end
	local from = attacker:GetPivot().Position
	local seconds = action.Windup
	if movement.Kind == "Leap" then
		-- where it lands: the locked target, at most the leap's Distance away
		local target = payload.target
		local goal = if typeof(target) == "Instance" and target:IsA("Model") then target:GetPivot().Position else nil
		if not goal then
			return
		end
		local flat = Vector3.new(goal.X - from.X, 0, goal.Z - from.Z)
		if flat.Magnitude > movement.Distance then
			goal = from + flat.Unit * movement.Distance
		end
		local shape = action.Shape :: any
		local width = if shape and typeof(shape.Size) == "Vector3" then math.max(shape.Size.X, shape.Size.Z) else 8
		local y = groundY(goal, attacker) + Config.HeightAboveGround
		marker(Vector3.new(width, 0, width), CFrame.new(goal.X, y, goal.Z), Config.LeapColor, seconds, true)
	elseif movement.Kind == "Dash" then
		local aim = payload.aim
		if typeof(aim) ~= "Vector3" then
			return
		end
		local flat = Vector3.new(aim.X, 0, aim.Z)
		if flat.Magnitude < 0.01 then
			return
		end
		local direction = flat.Unit
		local shape = action.Shape :: any
		local width = if shape and type(shape.Width) == "number" then shape.Width else 4
		local length = movement.Distance + action.Range
		local middle = from + direction * (length / 2)
		local y = groundY(from, attacker) + Config.HeightAboveGround
		local centre = Vector3.new(middle.X, y, middle.Z)
		marker(
			Vector3.new(width, 0, length),
			CFrame.lookAt(centre, centre + direction),
			Config.ChargeColor,
			seconds,
			false
		)
	end
end

function CreatureTelegraphs.start()
	if not Config.Enabled then
		return
	end
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind == "AttackStarted" and type(payload) == "table" then
			onAttack(payload)
		end
	end)
end

return CreatureTelegraphs

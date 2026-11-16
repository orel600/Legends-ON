--!strict
-- Server-applied movement (dash / leap) and a walking sanity check on players.
-- Movement abilities are never trusted from the client: the server owns the character's root for
-- the move, moves it along a wall-checked path, then hands physics back.
-- The sanity check only LOGS suspicious speed (never kicks); server moves, teleports and grabs are exempt.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)

local Settings = CombatConfig.Movement

type MovementDef = CombatConfig.MovementDef
type Sample = { position: Vector3, time: number }

local MovementService = {}

local exemptUntil: { [Model]: number } = {}
local samples: { [Model]: Sample } = {}
local lastLog: { [Player]: number } = {}

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- Skips the walking check for this model for `seconds` (server moves, teleports, grabs).
function MovementService.exempt(model: Model, seconds: number)
	exemptUntil[model] = math.max(exemptUntil[model] or 0, os.clock() + seconds)
	samples[model] = nil -- next sample starts fresh from the new position
end

-- Moves `model` as `def` says, along the flattened aim. Stops early if the action is interrupted
-- (its token is no longer current). Walls stop the move WallPadding studs short.
function MovementService.perform(model: Model, def: MovementDef, aim: Vector3, token: number)
	local root = getRoot(model)
	if not root then
		return
	end
	local flat = Vector3.new(aim.X, 0, aim.Z)
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local direction = if flat.Magnitude > 0.01 then flat.Unit elseif look.Magnitude > 0.01 then look.Unit else nil
	if not direction then
		return
	end

	local start = root.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
	-- Sweep a character-sized box along the path; a leap also sweeps one at the top of its arc.
	local distance = def.Distance
	local heights: { number } = { 0 }
	if def.Height > 0 then
		table.insert(heights, def.Height)
	end
	for _, extra in heights do
		local centre = start + Vector3.yAxis * (Settings.CastOffsetY + extra)
		local hit = workspace:Blockcast(
			CFrame.lookAt(centre, centre + direction),
			Settings.CastSize,
			direction * def.Distance,
			params
		)
		if hit then
			distance = math.min(distance, math.max(0, hit.Distance - Settings.WallPadding))
		end
	end
	local finish = start + direction * distance

	local player = Players:GetPlayerFromCharacter(model)
	local physical = not root.Anchored
	if player and physical then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	MovementService.exempt(model, def.Duration + Settings.ExemptGraceSeconds)

	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local alpha = if def.Duration > 0 then math.clamp(elapsed / def.Duration, 0, 1) else 1
		local stopped = not ActionState.isCurrent(model, token) or root.Parent == nil
		if not stopped then
			local position = start:Lerp(finish, alpha) + Vector3.yAxis * (def.Height * 4 * alpha * (1 - alpha))
			model:PivotTo(CFrame.lookAt(position, position + direction))
			if physical then
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
		if stopped or alpha >= 1 then
			connection:Disconnect()
			if player and physical and root.Parent then
				pcall(function()
					root:SetNetworkOwner(player)
				end)
			end
			MovementService.exempt(model, Settings.ExemptGraceSeconds)
		end
	end)
end

local function checkPlayer(player: Player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then getRoot(character) else nil
	if not character or not humanoid or not root then
		return
	end
	local now = os.clock()
	local position = root.Position
	local previous = samples[character]
	samples[character] = { position = position, time = now }
	if not previous or now < (exemptUntil[character] or 0) or root.Anchored then
		return
	end
	local dt = now - previous.time
	if dt <= 0 then
		return
	end
	local delta = position - previous.position
	local detail: string? = nil

	local speed = Vector3.new(delta.X, 0, delta.Z).Magnitude / dt
	local allowed = humanoid.WalkSpeed * Settings.SpeedTolerance + Settings.AllowanceStudsPerSecond
	if speed > allowed then
		detail = string.format("moved %.1f studs/s, allowed %.1f", speed, allowed)
	end

	-- Rising: compare with the take-off speed of a normal jump. Falling is never flagged.
	local jumpHeight = if humanoid.UseJumpPower
		then humanoid.JumpPower ^ 2 / (2 * workspace.Gravity)
		else humanoid.JumpHeight
	local jumpSpeed = math.sqrt(2 * workspace.Gravity * math.max(jumpHeight, 0))
	local rise = delta.Y / dt
	local allowedRise = jumpSpeed * Settings.VerticalTolerance + Settings.VerticalAllowanceStudsPerSecond
	if rise > allowedRise then
		detail = string.format("rose %.1f studs/s, allowed %.1f", rise, allowedRise)
	end

	if detail and now - (lastLog[player] or -math.huge) >= Settings.LogCooldownSeconds then
		lastLog[player] = now
		CombatLog.suspicious(character, detail)
	end
end

function MovementService.start()
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		exemptUntil[combatant.model] = nil
		samples[combatant.model] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastLog[player] = nil
	end)
	if not Settings.SanityEnabled then
		return
	end
	task.spawn(function()
		while true do
			task.wait(Settings.SampleSeconds)
			for _, player in Players:GetPlayers() do
				checkPlayer(player)
			end
		end
	end)
end

return MovementService

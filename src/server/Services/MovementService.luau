--!strict
-- Server-applied movement (dash / leap) and a walking sanity check on players.
-- Movement abilities are never trusted from the client: the server owns the character's root for
-- the move, moves it along a wall-checked path, then hands physics back.
-- The sanity check only LOGS suspicious speed (never kicks); server moves, teleports and grabs are exempt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local Perf = require(script.Parent.Perf)
local QueryParams = require(script.Parent.QueryParams)

local Settings = CombatConfig.Movement

type MovementDef = CombatConfig.MovementDef
type Sample = { position: Vector3, time: number }
type AirRecord = { since: number }

local MovementService = {}

local exemptUntil: { [Model]: number } = {}
local samples: { [Model]: Sample } = {}
local lastLog: { [Player]: number } = {}
local airborne: { [Model]: AirRecord } = {}

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- Skips the walking check for this model for `seconds` (server moves, teleports, grabs).
function MovementService.exempt(model: Model, seconds: number)
	exemptUntil[model] = math.max(exemptUntil[model] or 0, os.clock() + seconds)
	samples[model] = nil -- next sample starts fresh from the new position
	airborne[model] = nil
end

local function worldParams(): RaycastParams
	return QueryParams.world() -- cached, read-only
end

-- Debug: print why a move was cut short (Studio only; /dbg movelog on|off).
local logCuts = CombatConfig.Debug.Enabled and CombatConfig.Debug.LogMoveCuts and RunService:IsStudio()

function MovementService.setLogCuts(on: boolean)
	logCuts = on and RunService:IsStudio()
end

-- Height of the ground under `position`, or nil over a void.
function MovementService.groundY(position: Vector3): number?
	local hit =
		workspace:Raycast(position + Vector3.yAxis * 3, Vector3.yAxis * -Settings.GroundCheckDepth, worldParams())
	return if hit then hit.Position.Y else nil
end

-- Moves `model` (by its pivot) toward `destination` over `duration` seconds, on an arc of `height`.
-- Server-applied and checked: a character-sized box is swept along the flat path (stops WallPadding
-- before walls and CombatantPadding before other combatants, also at the arc top), and the landing
-- spot must have ground (it is pulled back toward the start until it does). The model keeps its
-- height above the ground.
-- Stops early if `token` is no longer current. onDone(position, completed) always runs when it ends
-- (completed = false if it was stopped early).
-- The swept box starts CastFloorClearance above the GROUND, whatever the mover's root height
-- (a low creature's root-relative box scraped the floor and stopped on steps and seams).
local function castCentre(start: Vector3, startGround: number?, extra: number): Vector3
	if startGround then
		local bottomToCentre = Settings.CastFloorClearance + Settings.CastSize.Y / 2
		return Vector3.new(start.X, startGround + bottomToCentre + extra, start.Z)
	end
	return start + Vector3.yAxis * (Settings.CastOffsetY + extra)
end

-- How far a move from `start` along flat `direction` gets before a wall (WallPadding short of it), over
-- the ground sweep and, for an arc, the sweep at `height` too. Returns the distance and the cut reason.
local function wallLimit(
	start: Vector3,
	startGround: number?,
	direction: Vector3,
	wanted: number,
	height: number,
	wallPadding: number? -- nil = Settings.WallPadding
): (number, string?)
	local distance = wanted
	local reason: string? = nil
	if wanted <= 0.01 then
		return distance, reason
	end
	local heights: { number } = { 0 }
	if height > 0 then
		table.insert(heights, height)
	end
	for _, extra in heights do
		local centre = castCentre(start, startGround, extra)
		local hit = workspace:Blockcast(
			CFrame.lookAt(centre, centre + direction),
			Settings.CastSize,
			direction * wanted,
			worldParams()
		)
		if hit then
			local allowed = math.max(0, hit.Distance - (wallPadding or Settings.WallPadding))
			if allowed < distance then
				distance = allowed
				reason = `wall {hit.Instance.Name} at {string.format("%.1f", hit.Distance)} (arc +{extra})`
			end
		end
	end
	return distance, reason
end

-- Pre-check for a planned move (creature leaps / charges): how far `model` could go along flat
-- `direction` before a wall, with the same sweep moveTo uses. Combatants are not counted.
function MovementService.wallClearance(model: Model, direction: Vector3, wanted: number, height: number): number
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return wanted
	end
	local start = model:GetPivot().Position
	local distance = wallLimit(start, MovementService.groundY(start), flat.Unit, wanted, height)
	return distance
end

function MovementService.moveTo(
	model: Model,
	destination: Vector3,
	duration: number,
	height: number,
	token: number,
	onDone: ((Vector3, boolean) -> ())?,
	passThrough: Model?, -- ONE combatant this move may pass through (the warrior's lunge); nil = none
	hang: number?, -- the arc's top flatness (CombatConfig MovementDef.Hang); nil = 2, a parabola
	combatantPadding: number?, -- MovementDef.CombatantPadding; nil = Settings.CombatantPadding
	wallPadding: number? -- a closer wall stop for this move (the AS4 latch); nil = Settings.WallPadding
)
	local root = getRoot(model)
	if not root then
		return
	end
	local start = model:GetPivot().Position
	local flat = Vector3.new(destination.X - start.X, 0, destination.Z - start.Z)
	local wanted = flat.Magnitude
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local direction = if wanted > 0.01 then flat.Unit elseif look.Magnitude > 0.01 then look.Unit else Vector3.zAxis

	local heights: { number } = { 0 }
	if height > 0 then
		table.insert(heights, height)
	end
	local startGround = MovementService.groundY(start)
	-- what cut the move short (debug line)
	local distance, reason = wallLimit(start, startGround, direction, wanted, height, wallPadding)
	-- Other combatants on the path: stop CombatantPadding short of the first one's front (a move's own
	-- small negative padding lands against it, as Titan Slam does).
	if wanted > 0.01 then
		local others = {}
		for _, tagged in QueryParams.combatants() do
			if tagged ~= model and tagged ~= passThrough then
				table.insert(others, tagged)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = others
		for _, extra in heights do
			local centre = castCentre(start, startGround, extra)
			local hit = workspace:Blockcast(
				CFrame.lookAt(centre, centre + direction),
				Settings.CastSize,
				direction * wanted,
				params
			)
			if hit then
				local allowed = math.clamp(hit.Distance - (combatantPadding or Settings.CombatantPadding), 0, wanted)
				if allowed < distance then
					distance = allowed
					local who = hit.Instance:FindFirstAncestorOfClass("Model")
					reason = `combatant {if who then who.Name else hit.Instance.Name} at {string.format(
						"%.1f",
						hit.Distance
					)}`
				end
			end
		end
	end

	-- Landing: keep the start height above the ground; never land over a void.
	local heightAboveGround = if startGround then start.Y - startGround else 0
	local finish = start
	local beforeGround = distance
	while distance > 0 do
		local candidate = start + direction * distance
		local ground = MovementService.groundY(candidate)
		if ground then
			finish = Vector3.new(candidate.X, ground + heightAboveGround, candidate.Z)
			break
		end
		distance = math.max(0, distance - 1)
	end
	if distance < beforeGround then
		reason = `no ground at {string.format("%.1f", beforeGround)} (pulled back)`
	end
	if logCuts and reason and distance < wanted - 0.5 then
		print(
			`[Move] {model.Name}: {string.format("%.1f", wanted)} -> {string.format("%.1f", distance)} studs: {reason}`
		)
	end

	local player = Players:GetPlayerFromCharacter(model)
	local physical = not root.Anchored
	if player and physical then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	MovementService.exempt(model, duration + Settings.ExemptGraceSeconds)

	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local alpha = if duration > 0 then math.clamp(elapsed / duration, 0, 1) else 1
		local stopped = not ActionState.isCurrent(model, token) or root.Parent == nil
		if not stopped then
			local rise = 1 - math.abs(2 * alpha - 1) ^ (hang or 2) -- (2: the old 4 a (1 - a))
			local position = start:Lerp(finish, alpha) + Vector3.yAxis * (height * rise)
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
			if onDone then
				onDone(model:GetPivot().Position, not stopped)
			end
		end
	end)
end

-- A short straight climb to `destination` (the caller already validated it, e.g. a ledge the
-- server found). Stops if `token` is no longer current. The server owns the body for the climb and
-- `settle` seconds after it (moveTo hands it back to the player before its onDone, so a climb chained
-- there ran on the player's physics: QUINN 12-05, the root popped 0.7-0.9 over the top, then settled).
-- While settling the root is never above `destination` (falling below it is left to physics).
-- `face` (optional): the climb looks along it (flat), e.g. into a wall's face.
-- `forward` > 0: rise straight up for `duration` at the start's XZ, then move flat onto the top over
-- `forward` (ARI 12-05: the diagonal scraped the feet through the wall); 0 = one straight line.
function MovementService.climbTo(
	model: Model,
	destination: Vector3,
	rise: number,
	token: number,
	settle: number?,
	forward: number?,
	face: Vector3?
)
	local start = model:GetPivot().Position
	local flatTime = forward or 0
	local duration = rise + flatTime
	local up = Vector3.new(start.X, destination.Y, start.Z) -- (the top of the straight rise)
	-- `face`: turn to look along it (flat) for the climb, square to the wall (QUINN 20b33a7)
	local facing = model:GetPivot().Rotation
	local flatFace = if face then Vector3.new(face.X, 0, face.Z) else Vector3.zero
	if flatFace.Magnitude > 0.01 then
		facing = CFrame.lookAt(Vector3.zero, flatFace.Unit)
	end
	local hold = settle or 0
	local root = getRoot(model)
	local player = Players:GetPlayerFromCharacter(model)
	local physical = root ~= nil and not root.Anchored
	if player and physical and root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	MovementService.exempt(model, duration + hold + Settings.ExemptGraceSeconds)
	local elapsed = 0
	local connection: RBXScriptConnection
	local function finish()
		connection:Disconnect()
		if player and physical and root and root.Parent then
			pcall(function()
				root:SetNetworkOwner(player)
			end)
		end
		MovementService.exempt(model, Settings.ExemptGraceSeconds)
	end
	connection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if not ActionState.isCurrent(model, token) or model.Parent == nil then
			finish()
			return
		end
		if elapsed <= duration or duration <= 0 then
			local position: Vector3
			if flatTime <= 0 then
				position = start:Lerp(destination, if duration > 0 then math.clamp(elapsed / duration, 0, 1) else 1)
			elseif elapsed < rise then
				position = start:Lerp(up, if rise > 0 then elapsed / rise else 1)
			else
				position = up:Lerp(destination, math.clamp((elapsed - rise) / flatTime, 0, 1))
			end
			model:PivotTo(facing + position)
			if root and physical then
				root.AssemblyLinearVelocity = Vector3.zero
			end
		elseif root and physical then
			-- settling: clamp the root to the standing height, no upward speed
			local pivot = model:GetPivot()
			if pivot.Position.Y > destination.Y then
				model:PivotTo(pivot - Vector3.yAxis * (pivot.Position.Y - destination.Y))
			end
			local v = root.AssemblyLinearVelocity
			if v.Y > 0 then
				root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
			end
		end
		if elapsed >= duration + hold then
			if duration > 0 and elapsed - dt < duration then
				model:PivotTo(facing + destination) -- (a long frame: still end exactly on the top)
			end
			finish()
		end
	end)
end

-- Moves `model` as an action's Movement says, along the flattened aim (dash / leap).
-- distanceCap: a per-cast ceiling on how far this move travels, under its config Distance. The
-- closing ring uses it to shorten a creature's leap or charge rather than cancel it (CreatureService).
function MovementService.perform(
	model: Model,
	def: MovementDef,
	aim: Vector3,
	token: number,
	target: Model?,
	distanceCap: number?
)
	-- ToTarget: aim at where the target stands NOW (the action's start), so moving during the tell
	-- dodges it; never further than Distance.
	local distance = def.Distance
	if def.ToTarget and target and target.Parent then
		local offset = target:GetPivot().Position - model:GetPivot().Position
		local flatOffset = Vector3.new(offset.X, 0, offset.Z)
		if flatOffset.Magnitude > 0.01 then
			aim = flatOffset.Unit
			distance = math.min(flatOffset.Magnitude, def.Distance)
		end
	end
	if distanceCap then
		distance = math.min(distance, distanceCap)
	end
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if def.Direction == "Backward" then
		-- Away from where the user faces (server facing; the client's aim is ignored here).
		local root = getRoot(model)
		if root then
			flat = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		end
	end
	if flat.Magnitude < 0.01 then
		local root = getRoot(model)
		if not root then
			return
		end
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flat.Magnitude < 0.01 then
		return
	end
	local direction = flat.Unit
	local function go()
		if ActionState.isCurrent(model, token) and model.Parent then
			local destination = model:GetPivot().Position + direction * distance
			-- A ToTarget move (W9 leap) may reach its target's spot: it never stops short on it.
			local passThrough = if def.ToTarget then target else nil
			MovementService.moveTo(
				model,
				destination,
				def.Duration,
				def.Height,
				token,
				nil,
				passThrough,
				def.Hang,
				def.CombatantPadding
			)
		end
	end
	local delay = def.StartDelay or 0
	if delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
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
		airborne[character] = nil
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

	-- Rising: one sample may not climb more than a normal jump is high. Falling is never flagged.
	local jumpHeight = if humanoid.UseJumpPower
		then humanoid.JumpPower ^ 2 / (2 * workspace.Gravity)
		else humanoid.JumpHeight
	local allowedRise = math.max(jumpHeight, 0) * Settings.VerticalTolerance + Settings.VerticalAllowanceStuds
	if delta.Y > allowedRise then
		detail = string.format("rose %.1f studs in %.2fs, allowed %.1f", delta.Y, dt, allowedRise)
	end

	-- In the air: no ground under the feet. Hovering or flying stays airborne too long; flying
	-- high is flagged at once unless the player is falling.
	local standHeight = humanoid.HipHeight + root.Size.Y / 2 + Settings.AirMargin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local below = workspace:Raycast(position, Vector3.yAxis * -Settings.MaxHeightAboveGround, params)
	if below and below.Distance <= standHeight then
		airborne[character] = nil
	else
		local record = airborne[character]
		if not record then
			record = { since = now }
			airborne[character] = record
		end
		local falling = delta.Y < -0.5
		if not below and not falling then
			detail = string.format("more than %d studs above the ground", Settings.MaxHeightAboveGround)
		elseif now - record.since > Settings.MaxAirborneSeconds then
			detail = string.format("airborne for %.1fs", now - record.since)
		end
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
		airborne[combatant.model] = nil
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
			local ok, err = pcall(function()
				local started = Perf.start()
				for _, player in Players:GetPlayers() do
					checkPlayer(player)
				end
				Perf.stop("MoveSanity", started)
			end)
			if not ok then
				warn(`[MoveSanity] tick failed: {err}`)
			end
		end
	end)
end

return MovementService

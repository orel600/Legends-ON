--!strict
-- Placeholder test input: sends INTENTS only (action id, unit aim, chosen lock-on target, start/stop).
-- The server times, validates and decides everything. Real controls are an open design question;
-- the bindings live in CombatConfig.Client (keyboard) and ControlsConfig (gamepad, touch buttons).
-- Keyboard, gamepad and touch all call the same intent functions below, so no new server trust.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ControlsConfig = require(ReplicatedStorage.Shared.Config.ControlsConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local Net = require(ReplicatedStorage.Shared.Net)
local TouchControls = require(script.Parent.TouchControls)
local TouchCameraDrag = require(script.Parent.TouchCameraDrag)
local ReadyFeedback = require(script.Parent.ReadyFeedback)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local AssassinFX = require(script.Parent.VFX.AssassinFX)

local ClientConfig = CombatConfig.Client
local Assist = ClientConfig.AttackAssist
local localPlayer = Players.LocalPlayer
-- A phone/tablet with no keyboard: no camera aiming, so the assist looks all around you.
local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local CombatInput = {}

local function aim(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else nil
end

local function ownRoot(): BasePart?
	local character = localPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- Nearest other combatant within `range` that matches `accept`, roughly in front of the camera.
local function pickTarget(range: number, needFacing: boolean, accept: (Model) -> boolean): Model?
	local root = ownRoot()
	local look = aim()
	if not root or not look then
		return nil
	end
	local best: Model? = nil
	local bestDistance = range
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if instance:IsA("Model") and instance ~= localPlayer.Character and accept(instance) then
			local offset = instance:GetPivot().Position - root.Position
			local distance = offset.Magnitude
			local facing = distance < 0.01 or offset.Unit:Dot(look) >= ClientConfig.LockOnMinFacingDot
			if distance <= bestDistance and (facing or not needFacing) then
				best, bestDistance = instance, distance
			end
		end
	end
	return best
end

local function isAlive(model: Model): boolean
	local state = model:GetAttribute(CombatConfig.ActionStateAttribute)
	return state ~= "Dead" and state ~= "Downed"
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else nil
end

local function ownHumanoid(): Humanoid?
	local character = localPlayer.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

-- Gauche 3 soft aim assist: the best living ENEMY (never another player) within Assist.Range,
-- nearest first with a penalty for being off to the side / behind. Mouse/keyboard: only inside a
-- cone around the camera; phone: all around.
local function assistTarget(): Model?
	local root = ownRoot()
	local look = aim()
	if not root or not look then
		return nil
	end
	local reference = flat(look) or flat(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	-- Asta 30.11: a monster in front of the CHARACTER (or where you walk) but outside the camera's
	-- cone was ignored. The cone now counts from whichever of those three it is closest to.
	local humanoid = ownHumanoid()
	local others = { flat(root.CFrame.LookVector), if humanoid then flat(humanoid.MoveDirection) else nil }
	local cone = if touchOnly then Assist.TouchConeDegrees else Assist.ConeDegrees
	local minDot = math.cos(math.rad(math.min(cone, 360) / 2))
	local best: Model? = nil
	local bestScore = math.huge
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		if
			instance:IsA("Model")
			and instance ~= localPlayer.Character
			and instance:GetAttribute(CombatConfig.TeamAttribute) ~= "Players"
			and Players:GetPlayerFromCharacter(instance) == nil
			and isAlive(instance)
		then
			local offset = instance:GetPivot().Position - root.Position
			local flatOffset = Vector3.new(offset.X, 0, offset.Z)
			local distance = flatOffset.Magnitude
			if distance <= Assist.Range and math.abs(offset.Y) <= Assist.Range then
				local dot = if distance < 0.5 then 1 else flatOffset.Unit:Dot(reference)
				for _, other in others do
					if other and distance >= 0.5 then
						dot = math.max(dot, flatOffset.Unit:Dot(other))
					end
				end
				if cone >= 360 or dot >= minDot then
					local score = distance * (1 + Assist.BehindPenalty * (1 - dot))
					if score < bestScore then
						best, bestScore = instance, score
					end
				end
			end
		end
	end
	return best
end

-- The aim an attack is sent with: toward the assisted enemy if there is one; otherwise the camera
-- (mouse/keyboard) or, on a phone, where you walk / face. The server still decides every hit.
local function attackAim(): Vector3?
	local look = aim()
	local root = ownRoot()
	if not look or not root then
		return look
	end
	if Assist.Enabled then
		local target = assistTarget()
		if target then
			local offset = target:GetPivot().Position - root.Position
			if offset.Magnitude > 0.01 then
				return offset.Unit
			end
		end
	end
	if touchOnly then
		-- Phone, no assist target: the joystick is the aim while you WALK. Standing still, it is the
		-- flattened CAMERA forward - the finger-dragged camera is the only aim a phone has, and the
		-- body's facing is just wherever the last walk left it (Orel 2.12: "you can't aim with the
		-- bow"). The body still turns to the aim (Assist.FaceAim), so the shot goes where you look.
		local humanoid = ownHumanoid()
		local move = if humanoid then flat(humanoid.MoveDirection) else nil
		return move or flat(look) or flat(root.CFrame.LookVector) or look
	end
	return look
end

-- A lock-on action's target (Chain Hook, Skyfall Blade, Death Mark): the monster the aim assist
-- picks if it is in reach, else the nearest one in front. Asta 3 (v123): the Tank's hook used only
-- the camera-facing pick, so with the camera turned away it did nothing - no swing, no cooldown -
-- even with a monster 2.8 studs away; on a phone the button looked dead.
local function lockOnTarget(range: number): Model?
	local root = ownRoot()
	local assisted = assistTarget()
	if assisted and root and (assisted:GetPivot().Position - root.Position).Magnitude <= range then
		return assisted
	end
	return pickTarget(range, true, function(model: Model): boolean
		return isAlive(model)
			and model:GetAttribute(CombatConfig.TeamAttribute) ~= "Players"
			and Players:GetPlayerFromCharacter(model) == nil
	end)
end

-- Turn your character to the aim at once (and hold it there through the swing), so the swing you
-- SEE goes where the server hits. Your own character's physics is yours, so this replicates.
local faceToken = 0
local facing = false
local restoreAutoRotate = true
local function faceToward(direction: Vector3, actionId: string)
	if not Assist.FaceAim then
		return
	end
	local root = ownRoot()
	local humanoid = ownHumanoid()
	local f = flat(direction)
	if not root or not humanoid or not f then
		return
	end
	local character = localPlayer.Character
	local state = if character then character:GetAttribute(CombatConfig.ActionStateAttribute) else nil
	if state ~= nil and state ~= "Idle" and state ~= "Windup" and state ~= "Recovery" and state ~= "Charging" then
		return -- stunned, grabbed, guarding...: the server will refuse, so don't turn either
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + f)
	faceToken += 1
	if faceToken == 1 or not facing then
		restoreAutoRotate = humanoid.AutoRotate -- keep shift-lock / camera scripts' own choice
	end
	facing = true
	humanoid.AutoRotate = false
	local token = faceToken
	local action = Actions.get(actionId)
	local seconds = (if action then action.Windup + action.Active else 0.25) + Assist.FaceHoldExtraSeconds
	task.delay(seconds, function()
		if faceToken == token then
			facing = false
			if humanoid.Parent then
				humanoid.AutoRotate = restoreAutoRotate
			end
		end
	end)
end

-- Nir 3.12: a basic swing steps you a little toward the assisted enemy (Assist.Step), stopping at
-- its edge, short of walls, and never off a ledge. Your own character's physics is yours, so this
-- replicates; the server still decides every hit from its own positions.
local stepToken = 0
local function stepToward(target: Model)
	local cfg = Assist.Step
	local root = ownRoot()
	local humanoid = ownHumanoid()
	local character = localPlayer.Character
	if not root or not humanoid or not character or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	local kit = character:GetAttribute("Kit")
	if type(kit) ~= "string" or not cfg.Classes[kit] then
		return
	end
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	if state ~= nil and state ~= "Idle" and state ~= "Windup" and state ~= "Recovery" then
		return -- stunned, grabbed, guarding...: no step
	end
	local offset = target:GetPivot().Position - root.Position
	local direction = flat(offset)
	if not direction then
		return
	end
	local size = target:GetExtentsSize()
	local radius = math.min(math.max(size.X, size.Z) / 2, 6)
	local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local step = math.min(distance - radius - cfg.EdgeGap, cfg.MaxStuds)
	if step < cfg.MinStuds then
		return
	end
	-- nothing in the way: a body-wide box swept from just above the floor to the chest (the enemy
	-- itself counts: stop short of it). Asta 3 on #150: single rays missed a low 1.2-stud fence and a
	-- pillar just off the line. Walkable slopes (hit facing mostly up) don't stop it; nor do stairs:
	-- a block whose top is at most MaxStepUp above the current level is climbed (the box restarts
	-- above it), anything taller stops the step. Non-solid parts (plants) are ignored.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	-- the floor you stand on: a ray straight down (the real floor, whatever the rig's HipHeight;
	-- root size + HipHeight is only the fallback)
	local standDepth = root.Size.Y / 2 + humanoid.HipHeight
	local ground = workspace:Raycast(root.Position, Vector3.new(0, -(standDepth + 1), 0), params)
	local level = if ground then ground.Position.Y else root.Position.Y - standDepth
	local top = root.Position.Y + 1
	local settled = false
	local lastHit: RaycastResult? = nil
	for _ = 1, cfg.MaxStairs + 1 do
		local bottom = level + cfg.FloorClearance
		if top - bottom < 0.5 then
			return -- climbed too high for this swing
		end
		local centre = Vector3.new(root.Position.X, (bottom + top) / 2, root.Position.Z)
		local box = Vector3.new(cfg.BodyWidth, top - bottom, 0.2)
		local from = CFrame.lookAt(centre, centre + direction)
		local hit = workspace:Blockcast(from, box, direction * (step + cfg.WallGap), params)
		if not hit or hit.Normal.Y >= 0.7 then
			settled = true
			break
		end
		-- the top of what we met, just past the contact; only the same part counts (a wall taller
		-- than the probe start would let it fall through to the floor behind)
		local probeAt = Vector3.new(hit.Position.X, top, hit.Position.Z) + direction * 0.2
		local probe = workspace:Raycast(probeAt, Vector3.new(0, -(top - bottom + 0.2), 0), params)
		lastHit = hit
		local rise = if probe and probe.Instance == hit.Instance then probe.Position.Y - level else math.huge
		if rise > cfg.MaxStepUp or rise < 0.05 then
			step = hit.Distance - cfg.WallGap
			if step < cfg.MinStuds then
				return
			end
			settled = true
			break
		end
		level += rise -- a stair: look again from on top of it
	end
	if not settled then
		-- more stairs than one swing climbs: step up to the last one met instead of not at all
		step = if lastHit then lastHit.Distance - cfg.WallGap else 0
		if step < cfg.MinStuds then
			return
		end
	end
	-- ground under the landing spot (no sliding off ledges)
	local below = humanoid.HipHeight + root.Size.Y / 2 + cfg.LedgeDrop
	if not workspace:Raycast(root.Position + direction * step, Vector3.new(0, -below, 0), params) then
		return
	end
	stepToken += 1
	local token = stepToken
	local moved = 0
	local started = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function()
		local done = math.min((os.clock() - started) / cfg.Seconds, 1)
		local want = step * (1 - (1 - done) * (1 - done)) -- quad out: a quick push that settles
		if stepToken ~= token or not root.Parent then
			done = 1
		elseif want > moved then
			root.CFrame += direction * (want - moved)
			moved = want
		end
		if done >= 1 and connection then
			connection:Disconnect()
		end
	end)
end

local function isDowned(model: Model): boolean
	return model:GetAttribute(CombatConfig.ActionStateAttribute) == "Downed"
end

-- The kit the server gave this character (read from its Kit attribute), or nil.
local function currentKit(): CombatConfig.KitDef?
	local character = localPlayer.Character
	local name = if character then character:GetAttribute("Kit") else nil
	return if type(name) == "string" then Kits.get(name) else nil
end

local function ownState(): string?
	local character = localPlayer.Character
	local state = if character then character:GetAttribute(CombatConfig.ActionStateAttribute) else nil
	return if type(state) == "string" then state else nil
end

function CombatInput.start()
	local attackRequest = Net.getEvent("AttackRequest")
	local chargeRequest = Net.getEvent("ChargeRequest")
	local guardRequest = Net.getEvent("GuardRequest")
	local reviveRequest = Net.getEvent("ReviveRequest")

	-- ---------- intents (the only place requests are sent from)
	local charging = false

	-- Gauche 3 input buffer: a press while you are still busy (mid-swing, recovery) is kept for
	-- Assist.BufferSeconds and runs the moment you are free, so mashing chains the combo instead of
	-- being silently dropped by the server. Only the LAST press is kept.
	local pending: { run: () -> (), at: number, ttl: number? }? = nil

	-- Only your own swing timeline is buffered; a press while guarding, charging, grabbing or stunned
	-- goes straight to the server as before (no surprise attack when a guard ends).
	local BUFFERABLE = { Windup = true, Active = true, Recovery = true }
	local function busy(): boolean
		local state = ownState()
		return state ~= nil and BUFFERABLE[state] == true
	end

	-- True when this action may cut your current state short (server CancelsOwnStates): no waiting.
	local function cancelsNow(actionId: string): boolean
		local action = Actions.get(actionId)
		local states = if action then action.CancelsOwnStates else nil
		local state = ownState()
		return states ~= nil and state ~= nil and table.find(states, state) ~= nil
	end

	-- Two requests never leave closer than MIN_GAP apart (a flush and a tap in the same frame sent
	-- both and the second was refused as "windup"): the later one waits as the buffered press.
	local MIN_GAP = 0.12
	local lastSent = -math.huge
	local flushPending: () -> ()
	local function runOrBuffer(actionId: string, run: () -> (), ttl: number?)
		local now = os.clock()
		if busy() and not cancelsNow(actionId) then
			pending = { run = run, at = now, ttl = ttl }
		elseif now - lastSent < MIN_GAP then
			pending = { run = run, at = now, ttl = ttl }
			task.delay(MIN_GAP - (now - lastSent), function()
				if not busy() then
					flushPending()
				end
			end)
		else
			pending = nil
			lastSent = now
			run()
		end
	end

	function flushPending()
		local entry = pending
		pending = nil
		if entry and os.clock() - entry.at <= (entry.ttl or Assist.BufferSeconds) then
			lastSent = os.clock()
			entry.run()
		end
	end

	local function watchState(character: Model)
		character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
			if character == localPlayer.Character and not busy() then
				flushPending()
			end
		end)
	end
	if localPlayer.Character then
		watchState(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(function(character: Model)
		pending = nil
		watchState(character)
	end)

	local function basic()
		local kit = currentKit()
		local actionId = if kit then kit.Bindings.Basic else ClientConfig.TestMouseAction
		-- A combo press mid-swing goes to the server at once; it waits there for the swing's end
		-- (AttackService buffer), no round trip per step (QUINN: AS1 stabs 0.4 s apart, not 0.25). The
		-- input-side prediction (whoosh, assist step) is skipped: the swing starts later, on the server.
		local action = Actions.get(actionId)
		if
			Assist.ServerComboBuffer
			and action
			and action.ComboNext
			and busy()
			and not cancelsNow(actionId)
			and os.clock() - lastSent >= MIN_GAP
		then
			local direction = attackAim()
			if direction then
				pending = nil
				lastSent = os.clock()
				faceToward(direction, actionId)
				attackRequest:FireServer(actionId, direction)
			end
			return
		end
		runOrBuffer(actionId, function()
			local direction = attackAim()
			if not direction then
				return
			end
			faceToward(direction, actionId)
			attackRequest:FireServer(actionId, direction)
			WarriorFX.predict(actionId) -- the rebuilt Warrior's whoosh on input (does nothing when off)
			AssassinFX.predict(actionId) -- the Assassin's own clip starts on input (cosmetic; off = nothing)
			local target = if Assist.Enabled then assistTarget() else nil
			if target and Assist.Step then
				stepToward(target)
			end
		end)
	end

	-- Holding Attack (touch button, mouse, F, gamepad) keeps attacking: no need to mash.
	local basicHeld = false
	local heavyHeld = false -- the phone 💥 button is down (a held Attack pauses, then carries on)
	local holdToken = 0
	local heldSince = 0
	local function basicPress()
		basic()
		basicHeld = true
		heldSince = os.clock()
		holdToken += 1
		local token = holdToken
		task.spawn(function()
			while true do
				task.wait(Assist.HoldRepeatSeconds)
				if not basicHeld or holdToken ~= token then
					return
				end
				if not currentKit() then
					basicHeld = false -- died / no kit: stop
					return
				end
				if not heavyHeld and not charging then
					basic() -- paused while a heavy is charging (Asta 3 on #175: it never came back)
				end
			end
		end)
	end
	local function basicRelease()
		-- After a real hold, drop the swing it left buffered (no extra swing after letting go);
		-- a quick tap keeps its buffered press (that is what makes combos chain).
		if basicHeld and os.clock() - heldSince > Assist.HoldRepeatSeconds then
			pending = nil
		end
		basicHeld = false
	end
	-- A release lost to alt-tab / the Roblox menu must not leave you swinging forever.
	UserInputService.WindowFocusReleased:Connect(basicRelease)

	local chargeToken = 0
	local chargeAction: string? = nil -- the action of the charge being held (nil = none)
	local chargeStartedAt = 0

	local function chargeRelease()
		local direction = attackAim()
		if charging and direction then
			charging = false
			if chargeAction then
				faceToward(direction, chargeAction)
			end
			chargeRequest:FireServer("Release", direction)
		end
	end

	-- Starts a held charge: the server times it. While held, the current aim goes up a few times a
	-- second; just after MaxSeconds we release by ourselves with the CURRENT aim (MAX 17.11: the
	-- server's auto-release used the aim from the start), the server's own release being the fallback.
	local function beginCharge(actionId: string, direction: Vector3)
		charging = true
		chargeAction = actionId
		chargeStartedAt = os.clock()
		chargeToken += 1
		local token = chargeToken
		chargeRequest:FireServer("Start", actionId, direction)
		AssassinFX.predictCharge(actionId)
		local action = Actions.get(actionId)
		local charge = if action then action.Charge else nil
		if charge then
			task.delay(charge.MaxSeconds + ClientConfig.ChargeAutoReleaseAfterMaxSeconds, function()
				if charging and chargeToken == token then
					chargeRelease()
				end
			end)
		end
		task.spawn(function()
			local interval = 1 / ClientConfig.ChargeAimUpdatesPerSecond
			while true do
				task.wait(interval)
				if not charging or chargeToken ~= token then
					return
				end
				local current = attackAim()
				if current then
					chargeRequest:FireServer("Aim", current)
				end
			end
		end)
	end

	local function chargeStart()
		local direction = attackAim()
		local kit = currentKit()
		if direction and kit then
			faceToward(direction, kit.Bindings.Charge)
			beginCharge(kit.Bindings.Charge, direction)
		end
	end

	-- Ready again by the server's replicated cooldown attribute (server time)?
	local function cooldownReady(actionId: string): boolean
		local character = localPlayer.Character
		local readyAt = if character
			then character:GetAttribute(CombatConfig.CooldownAttributePrefix .. actionId)
			else nil
		return type(readyAt) ~= "number" or workspace:GetServerTimeNow() >= readyAt
	end

	local function special()
		local direction = aim()
		local kit = currentKit()
		if not direction or not kit then
			return
		end
		local bindings = kit.Bindings
		-- A held special (the mage's Collapse): start the charge; the server times it, and a release
		-- under its ChargeSeconds runs the normal special (the cold) server-side. On cooldown: a tap.
		local hold = bindings.SpecialHold
		if hold and ownState() ~= "Grabbing" and cooldownReady(hold) then
			beginCharge(hold, direction)
			return
		end
		if bindings.Throw and ownState() == "Grabbing" then
			attackRequest:FireServer(bindings.Throw, direction)
		else
			local specialId = bindings.Special
			if ReadyFeedback.blocked(specialId) then
				ReadyFeedback.notReady(specialId, "Special") -- on cooldown: say so instead of nothing
				return
			end
			runOrBuffer(specialId, function()
				local action = Actions.get(specialId)
				local target = if action and action.LockOn then lockOnTarget(action.Range) else nil
				local specialAim = (if target then nil else attackAim()) or direction
				local root = ownRoot()
				if target and root then
					-- Asta 3 (v125): the hook grabbed a wolf behind you but you never turned to it.
					local offset = target:GetPivot().Position - root.Position
					local flat = Vector3.new(offset.X, 0, offset.Z)
					if flat.Magnitude > 0.01 then
						specialAim = flat.Unit
					end
				end
				faceToward(specialAim, specialId)
				attackRequest:FireServer(specialId, specialAim, target)
				AssassinFX.predict(specialId, target)
			end)
		end
	end

	local function specialRelease()
		local kit = currentKit()
		if kit and charging and chargeAction ~= nil and chargeAction == kit.Bindings.SpecialHold then
			-- a TAP (released before the hold's charge time) runs the normal special: on cooldown, say so
			local hold = Actions.get(chargeAction)
			local tap = hold ~= nil and hold.Charge ~= nil and os.clock() - chargeStartedAt < hold.Charge.MinSeconds
			if tap and kit.Bindings.Special and ReadyFeedback.blocked(kit.Bindings.Special) then
				ReadyFeedback.notReady(kit.Bindings.Special, "Special")
			end
			chargeRelease()
		end
	end

	local function escape()
		local direction = aim()
		local kit = currentKit()
		if not direction or not kit or not kit.Bindings.Escape then
			return
		end
		-- Escape: the server uses its own facing for "Back"; "AnyDirection" goes where you move.
		local character = localPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local move = if humanoid then humanoid.MoveDirection else Vector3.zero
		local escapeAim = if move.Magnitude > 0.1 then move.Unit else direction
		attackRequest:FireServer(kit.Bindings.Escape, escapeAim)
		AssassinFX.predict(kit.Bindings.Escape)
	end

	-- Gauche 4: the skill on button `slot` (server attribute SkillSlot1/2: a class skill or the
	-- equipped weapon's skill), or nil when there is none or it can't be used here (class skills
	-- stay out of the arena). The server re-checks all of it.
	local function slotInfo(slot: number): SkillSlots.SlotInfo?
		local info = SkillSlots.info(
			localPlayer:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. slot),
			localPlayer:GetAttribute("Gear_Weapon")
		)
		if not info then
			return nil
		end
		if not info.IsWeapon then
			local root = ownRoot()
			local kit = currentKit()
			local skill = SkillSlots.get(info.Id)
			if not root or not kit or not skill or skill.Class ~= kit.Name then
				return nil
			end
			if not SkillSlots.classSkillsHere(root.Position) then
				return nil
			end
		end
		return info
	end

	local function useSkill(slot: number)
		local info = slotInfo(slot)
		if not info or not currentKit() then
			return
		end
		local actionId = info.ActionId
		if ReadyFeedback.blocked(actionId) then
			ReadyFeedback.notReady(actionId, `Skill{slot}`)
			return
		end
		runOrBuffer(actionId, function()
			local action = Actions.get(actionId)
			local target: Model? = nil
			if action and action.LockOn then
				-- Lock-on skills (Skyfall Blade, Death Mark) go to the monster the assist picks.
				target = lockOnTarget(action.Range)
				if not target then
					return -- nothing in reach: no wasted cooldown
				end
			end
			local direction = if target
				then (function(): Vector3?
					local root = ownRoot()
					local offset = if root then (target :: Model):GetPivot().Position - root.Position else nil
					return if offset and offset.Magnitude > 0.01 then offset.Unit else attackAim()
				end)()
				else attackAim()
			if not direction then
				return
			end
			faceToward(direction, actionId)
			attackRequest:FireServer(actionId, direction, target)
			AssassinFX.predict(actionId, target)
		end)
	end

	local function guardStart()
		guardRequest:FireServer("Start")
	end

	local function guardStop()
		guardRequest:FireServer("Stop")
	end

	local function reviveStart()
		local target = pickTarget(CombatConfig.Downed.ReviveRange, false, isDowned)
		if target then
			reviveRequest:FireServer("Start", target)
		end
	end

	local function reviveStop()
		reviveRequest:FireServer("Stop")
	end

	-- intent -> { press, release? }: shared by the gamepad and touch buttons
	local intents: { [ControlsConfig.Intent]: TouchControls.Handler } = {
		Basic = { press = basicPress, release = basicRelease },
		Charge = { press = chargeStart, release = chargeRelease },
		Special = { press = special, release = specialRelease },
		Guard = { press = guardStart, release = guardStop },
		Escape = { press = escape },
		Revive = { press = reviveStart, release = reviveStop },
		Skill1 = {
			press = function()
				useSkill(1)
			end,
		},
		Skill2 = {
			press = function()
				useSkill(2)
			end,
		},
	}

	-- ---------- keyboard / mouse (unchanged keys)
	local bindings: { [Enum.KeyCode]: { Action: string, Mode: string } } = {}
	for _, binding in ClientConfig.TestBindings do
		bindings[binding.Key] = { Action = binding.Action, Mode = binding.Mode }
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		-- Gamepad
		local padIntent = ControlsConfig.Gamepad[input.KeyCode]
		if padIntent then
			intents[padIntent].press()
			return
		end
		local direction = aim()
		if not direction then
			return
		end
		local keys = ClientConfig.KitKeys
		local kit = currentKit()
		if kit then
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == keys.Basic then
				basicPress()
				return
			elseif input.KeyCode == keys.Charge then
				chargeStart()
				return
			elseif input.KeyCode == keys.Special then
				special()
				return
			elseif kit.Bindings.Escape and input.KeyCode == keys.Escape then
				escape()
				return
			end
			local slot = table.find(ClassSkillConfig.Keys, input.KeyCode)
			if slot then
				-- a skill key never falls through to a test binding (QUINN 12.03: an empty slot on R / T
				-- fired TestBackstab / TestLockOn)
				if slotInfo(slot) then
					useSkill(slot)
				end
				return
			end
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			basicPress()
			return
		end
		if input.KeyCode == ClientConfig.GuardKey then
			guardStart()
			return
		end
		if input.KeyCode == ClientConfig.ReviveKey then
			reviveStart()
			return
		end
		local binding = bindings[input.KeyCode]
		if not binding then
			return
		end
		if binding.Mode == "Charge" then
			beginCharge(binding.Action, direction)
		elseif binding.Mode == "LockOn" then
			local action = Actions.get(binding.Action)
			local target = if action then lockOnTarget(action.Range) else nil
			if target then
				local root = ownRoot()
				local offset = if root then target:GetPivot().Position - root.Position else nil
				local flat = if offset then Vector3.new(offset.X, 0, offset.Z) else nil
				if flat and flat.Magnitude > 0.01 then
					direction = flat.Unit
					faceToward(direction, binding.Action) -- the swing you see goes at the monster
				end
			end
			attackRequest:FireServer(binding.Action, direction, target)
			AssassinFX.predict(binding.Action, target)
		else
			attackRequest:FireServer(binding.Action, direction)
			AssassinFX.predict(binding.Action)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or (currentKit() and input.KeyCode == ClientConfig.KitKeys.Basic)
		then
			basicRelease()
		end
		local padIntent = ControlsConfig.Gamepad[input.KeyCode]
		if padIntent then
			local release = intents[padIntent].release
			if release then
				release()
			end
			return
		end
		if input.KeyCode == ClientConfig.GuardKey then
			guardStop()
		elseif input.KeyCode == ClientConfig.ReviveKey then
			reviveStop()
		elseif currentKit() and input.KeyCode == ClientConfig.KitKeys.Charge then
			chargeRelease()
		elseif currentKit() and input.KeyCode == ClientConfig.KitKeys.Special then
			specialRelease()
		else
			local binding = bindings[input.KeyCode]
			if binding and binding.Mode == "Charge" then
				chargeRelease()
			end
		end
	end)

	-- ---------- touch buttons (touch devices only)
	-- Touch: ONE Attack button (Nir 30.11: fewer buttons). Tap = attack (buffered, so tapping chains
	-- the combo); HOLD = keeps attacking, like the mouse; DRAG that same finger = turn the camera
	-- (Nir 3.12: holding Attack froze the view mid-fight). The heavy hit has its own 💥 button:
	-- hold to charge, lift to strike (Nir 3.12: the old slide-up from Attack was never found).
	local CameraDrag = ControlsConfig.Touch.CameraDrag
	local dragFrom: Vector2? = nil -- the offset the camera turn counts from (nil = still a tap)
	local function touchAttackPress()
		dragFrom = nil
		basicPress()
	end
	local function touchAttackDrag(offset: Vector2)
		if not dragFrom then
			if offset.Magnitude < CameraDrag.DeadZonePixels then
				return
			end
			dragFrom = offset -- start from here: no jump by the dead zone
			TouchCameraDrag.setDragging(true)
		end
		local from = dragFrom :: Vector2
		TouchCameraDrag.add(offset - from)
		dragFrom = offset
	end
	local function touchAttackRelease()
		dragFrom = nil
		TouchCameraDrag.setDragging(false)
		basicRelease()
	end
	-- The 💥 button: kept until the swing in progress ends (up to ~0.6 s), not the tap buffer's
	-- 0.35 s, since the finger is still down (Asta 3, 3.12: it expired mid-swing).
	local function touchHeavyPress()
		local kit = currentKit()
		if not kit then
			return
		end
		if ReadyFeedback.blocked(kit.Bindings.Charge) then
			ReadyFeedback.notReady(kit.Bindings.Charge, "Charge") -- on cooldown: say so instead of nothing
			return
		end
		heavyHeld = true -- a held Attack pauses its repeat until the heavy is out
		runOrBuffer(kit.Bindings.Charge, function()
			if heavyHeld then
				chargeStart()
			end
		end, Assist.ChargeBufferSeconds)
	end
	local function touchHeavyRelease()
		heavyHeld = false
		if charging then
			chargeRelease()
		else
			pending = nil -- lifted before the charge began: no surprise heavy later
		end
	end
	if UserInputService.TouchEnabled then
		TouchCameraDrag.start()
	end
	local touchIntents = table.clone(intents)
	touchIntents.Basic = { press = touchAttackPress, release = touchAttackRelease, drag = touchAttackDrag }
	touchIntents.Charge = { press = touchHeavyPress, release = touchHeavyRelease }

	TouchControls.start(touchIntents, function(intent: ControlsConfig.Intent): boolean
		local kit = currentKit()
		if not kit then
			return false
		elseif intent == "Escape" then
			return kit.Bindings.Escape ~= nil
		elseif intent == "Guard" then
			return kit.CanGuard ~= false
		elseif intent == "Skill1" then
			return slotInfo(1) ~= nil
		elseif intent == "Skill2" then
			return slotInfo(2) ~= nil
		elseif intent == "Revive" then
			-- Only while a Downed ally is within revive range (the server still checks it all).
			return pickTarget(CombatConfig.Downed.ReviveRange, false, isDowned) ~= nil
		end
		return true
	end, function(intent: ControlsConfig.Intent): string?
		local slot = if intent == "Skill1" then 1 elseif intent == "Skill2" then 2 else nil
		local info = if slot then slotInfo(slot) else nil
		return if info then info.Icon else nil
	end)
end

return CombatInput

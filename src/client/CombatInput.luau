--!strict
-- Placeholder test input: sends INTENTS only (action id, unit aim, chosen lock-on target, start/stop).
-- The server times, validates and decides everything. Real controls are an open design question;
-- the bindings live in CombatConfig.Client (keyboard) and ControlsConfig (gamepad, touch buttons).
-- Keyboard, gamepad and touch all call the same intent functions below, so no new server trust.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ControlsConfig = require(ReplicatedStorage.Shared.Config.ControlsConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local TouchControls = require(script.Parent.TouchControls)

local ClientConfig = CombatConfig.Client
local localPlayer = Players.LocalPlayer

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

	local function basic()
		local direction = aim()
		if not direction then
			return
		end
		local kit = currentKit()
		attackRequest:FireServer(if kit then kit.Bindings.Basic else ClientConfig.TestMouseAction, direction)
	end

	local chargeToken = 0
	local chargeAction: string? = nil -- the action of the charge being held (nil = none)

	local function chargeRelease()
		local direction = aim()
		if charging and direction then
			charging = false
			chargeRequest:FireServer("Release", direction)
		end
	end

	-- Starts a held charge: the server times it. While held, the current aim goes up a few times a
	-- second; just after MaxSeconds we release by ourselves with the CURRENT aim (MAX 17.11: the
	-- server's auto-release used the aim from the start), the server's own release being the fallback.
	local function beginCharge(actionId: string, direction: Vector3)
		charging = true
		chargeAction = actionId
		chargeToken += 1
		local token = chargeToken
		chargeRequest:FireServer("Start", actionId, direction)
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
				local current = aim()
				if current then
					chargeRequest:FireServer("Aim", current)
				end
			end
		end)
	end

	local function chargeStart()
		local direction = aim()
		local kit = currentKit()
		if direction and kit then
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
			local action = Actions.get(bindings.Special)
			local target = if action and action.LockOn then pickTarget(action.Range, true, isAlive) else nil
			attackRequest:FireServer(bindings.Special, direction, target)
		end
	end

	local function specialRelease()
		local kit = currentKit()
		if kit and charging and chargeAction ~= nil and chargeAction == kit.Bindings.SpecialHold then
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
		Basic = { press = basic },
		Charge = { press = chargeStart, release = chargeRelease },
		Special = { press = special, release = specialRelease },
		Guard = { press = guardStart, release = guardStop },
		Escape = { press = escape },
		Revive = { press = reviveStart, release = reviveStop },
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
				basic()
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
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			basic()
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
			local target = if action then pickTarget(action.Range, true, isAlive) else nil
			attackRequest:FireServer(binding.Action, direction, target)
		else
			attackRequest:FireServer(binding.Action, direction)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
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
	TouchControls.start(intents, function(intent: ControlsConfig.Intent): boolean
		local kit = currentKit()
		if not kit then
			return false
		elseif intent == "Escape" then
			return kit.Bindings.Escape ~= nil
		elseif intent == "Guard" then
			return kit.CanGuard ~= false
		elseif intent == "Revive" then
			-- Only while a Downed ally is within revive range (the server still checks it all).
			return pickTarget(CombatConfig.Downed.ReviveRange, false, isDowned) ~= nil
		end
		return true
	end)
end

return CombatInput

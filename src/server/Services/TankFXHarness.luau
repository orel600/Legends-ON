--!strict
-- Studio-only test bench for the rebuilt Tank effects (TankRune, TN1-TN8). "/dbg tfx ..." through CombatDebug,
-- which only runs in Studio. It plays real actions through the real server paths (AttackService, GuardService),
-- so what you see is what players get. Used to film the layer breakdown (with ReplicatedStorage "TankFXSolo").
--
--   /dbg tfx tn1          cuts 1-2-3 at the dummy (the third is the big slam)
--   /dbg tfx tn2          guard raised, the dummy's hit blocked after the parry window
--   /dbg tfx tn3          guard raised, the dummy's hit parried inside the window
--   /dbg tfx tn4          Earth Breaker: hold the charge, release
--   /dbg tfx tn5          Chain Hook on the dummy, then the throw while it is held
--   /dbg tfx tn6 | tn7 | tn8   Quake, Bulwark (the dummy then hits you: the thorns), Titan
--
-- You must be the Tank ("/dbg kit tank"). A dummy is spawned ahead of you when none is near. Cooldowns are
-- cleared before each move.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local GrabService = require(script.Parent.GrabService)
local GuardService = require(script.Parent.GuardService)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local NpcService = require(script.Parent.NpcService)

local Harness = {
	DummyType = "TrainingDummy",
	DummyDistance = 6,
	NearDummy = 14,
	DummyHealth = 1000000,
	DummyAction = "TestStrike",
	BlockedAfterWindowSeconds = 0.2,
	HoldBeforeThrow = 0.6,
}

local busy = false

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
end

local function toughen(dummy: Model)
	HealthService.setMaxHealth(dummy, Harness.DummyHealth)
	HealthService.setHealth(dummy, Harness.DummyHealth)
end

local function dummyFor(character: Model, root: BasePart): Model
	for _, model in NpcService.getAll() do
		if (model:GetPivot().Position - root.Position).Magnitude <= Harness.NearDummy then
			toughen(model)
			if typeof(model:GetAttribute("TFXHome")) ~= "CFrame" then
				model:SetAttribute("TFXHome", model:GetPivot())
			end
			return model
		end
	end
	local look = flat(root.CFrame.LookVector)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local front = root.Position + look * Harness.DummyDistance
	local hit = workspace:Raycast(front + Vector3.yAxis * 5, Vector3.yAxis * -50, params)
	local yaw = math.deg(math.atan2(look.X, look.Z)) + 180
	local dummy = NpcService.spawn(Harness.DummyType, if hit then hit.Position else front, NpcService.getFolder(), yaw)
	dummy:SetAttribute("TFXHome", dummy:GetPivot())
	toughen(dummy)
	return dummy
end

-- the dummy back home, Idle, facing you (a hook or a throw moves it)
local function resetDummy(dummy: Model)
	if GrabService.isHolding(dummy) then
		return
	end
	local home = dummy:GetAttribute("TFXHome")
	if typeof(home) == "CFrame" and (home.Position - dummy:GetPivot().Position).Magnitude > 1 then
		dummy:PivotTo(home)
	end
	toughen(dummy)
	if not ActionState.canAct(dummy) then
		ActionState.interrupt(dummy, "tfx harness reset", "Idle", 0)
	end
	ActionState.resetCooldowns(dummy)
end

local function seconds(actionId: string): number
	local action = Actions.get(actionId)
	return if action then action.Windup + action.Active + action.Recovery else 0.5
end

local function face(character: Model, dummy: Model)
	local at = character:GetPivot().Position
	local look = flat(dummy:GetPivot().Position - at)
	character:PivotTo(CFrame.lookAt(at, at + look))
end

local function cast(character: Model, dummy: Model, actionId: string, combo: number?): boolean
	print(`[TFX] {actionId}`)
	ActionState.resetCooldowns(character)
	local aim = flat(dummy:GetPivot().Position - character:GetPivot().Position)
	local action = Actions.get(actionId)
	local reason: string?
	if action and action.Charge then
		reason = AttackService.startCharge(character, actionId, aim)
		if not reason then
			task.wait(action.Charge.MaxSeconds + 0.05)
			reason = AttackService.releaseCharge(character, aim, "tfx harness")
		end
	else
		reason = AttackService.tryStartAction(character, actionId, aim, dummy, combo or 1)
	end
	if reason then
		warn(`[TFX] {actionId}: {reason}`)
		return false
	end
	return true
end

local function dummyHits(dummy: Model, character: Model)
	resetDummy(dummy)
	task.wait()
	local from, to = rootOf(dummy), rootOf(character)
	if not from or not to then
		return
	end
	local look = flat(to.Position - from.Position)
	dummy:PivotTo(CFrame.lookAt(dummy:GetPivot().Position, dummy:GetPivot().Position + look))
	local heroAt = character:GetPivot().Position
	character:PivotTo(CFrame.lookAt(heroAt, heroAt - look))
	local reason = AttackService.tryStartAction(dummy, Harness.DummyAction, look, character, 1)
	if reason then
		warn(`[TFX] the dummy could not swing: {reason}`)
	end
end

-- guard raised; the dummy's hit lands `landAfter` s after the guard is fully up. God mode is off for the hit.
local function guardedHit(character: Model, dummy: Model, landAfter: number)
	face(character, dummy)
	local combatant = HealthService.get(character)
	local wasGod = combatant ~= nil and combatant.invulnerable
	if wasGod then
		HealthService.setInvulnerable(character, false)
	end
	local profile = KitService.guardFor(character)
	local action = Actions.get(Harness.DummyAction)
	local windup = if action then action.Windup else 0
	local swingAt = profile.RaiseSeconds + landAfter - windup
	if swingAt < 0 then
		dummyHits(dummy, character)
		task.wait(-swingAt)
		GuardService.startGuard(character, nil)
	else
		local reason = GuardService.startGuard(character, nil)
		if reason then
			warn(`[TFX] guard: {reason}`)
		end
		task.wait(swingAt)
		dummyHits(dummy, character)
	end
	task.wait(windup + 0.9)
	GuardService.stopGuard(character)
	if wasGod and character.Parent then
		HealthService.setInvulnerable(character, true)
	end
end

local RUN: { [string]: (Model, Model) -> () } = {
	tn1 = function(character, dummy)
		for i, id in { "TankCombo1", "TankCombo2", "TankCombo3" } do
			if cast(character, dummy, id, i) then
				task.wait(seconds(id) + 0.05)
			end
		end
	end,
	tn2 = function(character, dummy)
		local profile = KitService.guardFor(character)
		guardedHit(character, dummy, profile.ParryWindowSeconds + Harness.BlockedAfterWindowSeconds)
	end,
	tn3 = function(character, dummy)
		local profile = KitService.guardFor(character)
		guardedHit(character, dummy, profile.ParryWindowSeconds * 0.5)
	end,
	tn4 = function(character, dummy)
		if cast(character, dummy, "TankEarthBreaker") then
			task.wait(seconds("TankEarthBreaker") + 0.1)
		end
	end,
	tn5 = function(character, dummy)
		if not cast(character, dummy, "TankHook") then
			return
		end
		local t0 = os.clock()
		while os.clock() - t0 < 3 and not GrabService.isHolding(character) do
			task.wait(0.05)
		end
		if GrabService.isHolding(character) then
			task.wait(Harness.HoldBeforeThrow)
			cast(character, dummy, "TankThrow")
			task.wait(seconds("TankThrow") + 0.4)
		else
			warn("[TFX] tn5: the hook caught nothing")
			task.wait(seconds("TankHook"))
		end
	end,
	tn6 = function(character, dummy)
		if cast(character, dummy, "ClassTankQuake") then
			task.wait(seconds("ClassTankQuake") + 0.1)
		end
	end,
	tn7 = function(character, dummy)
		if cast(character, dummy, "ClassTankBulwark") then
			task.wait(seconds("ClassTankBulwark") + 0.2)
			local combatant = HealthService.get(character)
			local wasGod = combatant ~= nil and combatant.invulnerable
			if wasGod then
				HealthService.setInvulnerable(character, false)
			end
			dummyHits(dummy, character)
			task.wait(1.0)
			if wasGod and character.Parent then
				HealthService.setInvulnerable(character, true)
			end
		end
	end,
	tn8 = function(character, dummy)
		if cast(character, dummy, "ClassTankTitan") then
			task.wait(seconds("ClassTankTitan") + 0.1)
		end
	end,
}

function Harness.run(_player: Player, character: Model, args: { string })
	if not RunService:IsStudio() then
		return
	end
	local root = rootOf(character)
	local which = string.lower(args[1] or "")
	if not root then
		return
	end
	if busy then
		warn("[TFX] busy")
		return
	end
	local fn = RUN[which]
	if not fn then
		warn("[TFX] usage: /dbg tfx tn1..tn8")
		return
	end
	busy = true
	task.spawn(function()
		local dummy = dummyFor(character, root)
		resetDummy(dummy)
		local ok, err = pcall(fn, character, dummy)
		if not ok then
			warn(`[TFX] {which}: {err}`)
		end
		busy = false
	end)
end

return Harness

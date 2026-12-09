--!strict
-- Studio-only test bench for the Archer effects (ArcherFX, AR1-AR8 style B). "/dbg arfx ..." through
-- CombatDebug, which only runs in Studio. It plays real actions through the real server path (AttackService),
-- so what you see is what players get. Used to film the layer breakdown (with ReplicatedStorage "ArcherFXSolo").
--
--   /dbg arfx ar1         shots 1-2-3 at the dummy (the third splits and detonates)
--   /dbg arfx ar2         Piercing Arrow: hold the charge, release
--   /dbg arfx ar4         Arrow Rain on the dummy
--   /dbg arfx ar5         Back Leap (trap + aerial shot)
--   /dbg arfx ar6 | ar7 | ar8   Fan Volley, Hunter's Mark, Arrow Storm
--
-- You must be the Archer ("/dbg kit archer"). A dummy is spawned ahead of you when none is near. Cooldowns are
-- cleared before each move.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local HealthService = require(script.Parent.HealthService)
local NpcService = require(script.Parent.NpcService)

local Harness = {
	DummyType = "TrainingDummy",
	DummyDistance = 10,
	NearDummy = 16,
	DummyHealth = 1000000,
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
			if typeof(model:GetAttribute("ARFXHome")) ~= "CFrame" then
				model:SetAttribute("ARFXHome", model:GetPivot())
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
	dummy:SetAttribute("ARFXHome", dummy:GetPivot())
	toughen(dummy)
	return dummy
end

-- the dummy back home, Idle, facing you (a hook or a throw moves it)
local function resetDummy(dummy: Model)
	local home = dummy:GetAttribute("ARFXHome")
	if typeof(home) == "CFrame" and (home.Position - dummy:GetPivot().Position).Magnitude > 1 then
		dummy:PivotTo(home)
	end
	toughen(dummy)
	if not ActionState.canAct(dummy) then
		ActionState.interrupt(dummy, "arfx harness reset", "Idle", 0)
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
	print(`[ARFX] {actionId}`)
	ActionState.resetCooldowns(character)
	local aim = flat(dummy:GetPivot().Position - character:GetPivot().Position)
	local action = Actions.get(actionId)
	local reason: string?
	if action and action.Charge then
		reason = AttackService.startCharge(character, actionId, aim)
		if not reason then
			task.wait(action.Charge.MaxSeconds + 0.05)
			reason = AttackService.releaseCharge(character, aim, "arfx harness")
		end
	else
		reason = AttackService.tryStartAction(character, actionId, aim, dummy, combo or 1)
	end
	if reason then
		warn(`[ARFX] {actionId}: {reason}`)
		return false
	end
	return true
end

local function one(id: string, extra: number?): (Model, Model) -> ()
	return function(character, dummy)
		face(character, dummy)
		if cast(character, dummy, id) then
			task.wait(seconds(id) + (extra or 0.1))
		end
	end
end

local RUN: { [string]: (Model, Model) -> () } = {
	ar1 = function(character, dummy)
		face(character, dummy)
		for i, id in { "ArcherShot1", "ArcherShot2", "ArcherShot3" } do
			if cast(character, dummy, id, i) then
				task.wait(seconds(id) + 0.05)
			end
		end
	end,
	ar2 = one("ArcherPierce", 0.3),
	ar4 = one("ArcherSpecial", 0.5),
	ar5 = one("ArcherEscape", 0.5),
	ar6 = one("ClassArcherFan", 0.3),
	ar7 = one("ClassArcherMark", 0.5),
	ar8 = one("ClassArcherStorm", 0.5),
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
		warn("[ARFX] busy")
		return
	end
	local fn = RUN[which]
	if not fn then
		warn("[ARFX] usage: /dbg arfx ar1 | ar2 | ar4 | ar5 | ar6 | ar7 | ar8")
		return
	end
	busy = true
	task.spawn(function()
		local dummy = dummyFor(character, root)
		resetDummy(dummy)
		local ok, err = pcall(fn, character, dummy)
		if not ok then
			warn(`[ARFX] {which}: {err}`)
		end
		busy = false
	end)
end

return Harness

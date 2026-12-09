--!strict
-- Studio-only test bench for the rebuilt Mage effects (MageRune, 12-09). "/dbg mfx ..." through
-- CombatDebug, which only runs in Studio. It plays real actions through the real server path
-- (AttackService), so what you see is what players get:
--
--   /dbg mfx mg1 .. mg9      one move at the dummy (mg1 = combo steps 1 and 2; charged moves are held
--                            and released); cooldowns are cleared first
--   /dbg mfx all             every move in turn, a gap between them
--
-- You must be the Mage ("/dbg kit mage"). A dummy is spawned ahead of you when none is near.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local HealthService = require(script.Parent.HealthService)
local NpcService = require(script.Parent.NpcService)

local Harness = {
	DummyType = "TrainingDummy",
	DummyDistance = 9, -- the sample's target distance (FallbackTargetStuds 8.6)
	NearDummy = 14,
	DummyHealth = 1000000,
	ChargeHoldSeconds = 0.9, -- held past the charge's minimum
	GapSeconds = 1.5,
}

local MOVES: { [string]: { string } } = {
	mg1 = { "MageCombo1", "MageCombo2" },
	mg2 = { "MageWall" },
	mg3 = { "MageCold" },
	mg4 = { "MageCollapse" },
	mg5 = { "MageBlink" },
	mg6 = { "ClassMageMissiles" },
	mg7 = { "ClassMageWell" },
	mg8 = { "ClassMageMeteor" },
	mg9 = { "ClassMagePrison" },
}
local ORDER = { "mg1", "mg2", "mg3", "mg4", "mg5", "mg6", "mg7", "mg8", "mg9" }

local busy = false

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis
end

local function dummyFor(character: Model, root: BasePart): Model
	for _, model in NpcService.getAll() do
		if (model:GetPivot().Position - root.Position).Magnitude <= Harness.NearDummy then
			HealthService.setMaxHealth(model, Harness.DummyHealth)
			HealthService.setHealth(model, Harness.DummyHealth)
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
	HealthService.setMaxHealth(dummy, Harness.DummyHealth)
	HealthService.setHealth(dummy, Harness.DummyHealth)
	return dummy
end

local function seconds(actionId: string): number
	local action = Actions.get(actionId)
	return if action then action.Windup + action.Active + action.Recovery else 0.5
end

local function play(character: Model, root: BasePart, dummy: Model, actionId: string)
	print(`[MFX] {actionId}`)
	ActionState.resetCooldowns(character)
	local aim = flat(dummy:GetPivot().Position - root.Position)
	local action = Actions.get(actionId)
	local reason: string?
	if action and action.Charge then
		reason = AttackService.startCharge(character, actionId, aim)
		if not reason then
			task.wait(math.max(action.Charge.MinSeconds + 0.05, Harness.ChargeHoldSeconds))
			reason = AttackService.releaseCharge(character, aim, "mfx harness")
		end
	else
		reason = AttackService.tryStartAction(character, actionId, aim, dummy, 1)
	end
	if reason then
		warn(`[MFX] {actionId}: {reason}`)
		return
	end
	task.wait(seconds(actionId) + 0.1)
end

function Harness.run(_player: Player, character: Model, args: { string })
	local root = rootOf(character)
	local which = string.lower(args[1] or "")
	if not root then
		return
	end
	if busy then
		warn("[MFX] busy")
		return
	end
	local list: { string } = if which == "all" then ORDER elseif MOVES[which] then { which } else {}
	if #list == 0 then
		warn("[MFX] usage: /dbg mfx mg1..mg9 | all")
		return
	end
	busy = true
	task.spawn(function()
		local dummy = dummyFor(character, root)
		for i, key in list do
			for _, actionId in MOVES[key] do
				play(character, root, dummy, actionId)
			end
			if i < #list then
				task.wait(Harness.GapSeconds)
			end
		end
		busy = false
	end)
end

return Harness

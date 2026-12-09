--!strict
-- Studio-only test bench for the rebuilt Assassin effects (AssassinRune, 12-09). "/dbg afx ..." through
-- CombatDebug, which only runs in Studio. It plays real actions through the real server path
-- (AttackService), so what you see is what players get:
--
--   /dbg afx as1 .. as7      one move at the dummy (as1 = the four stabs; as5 = the step, then a stab for the ambush; charged moves are held
--                            and released); cooldowns are cleared first
--   /dbg afx all             every move in turn, a gap between them
--
-- You must be the Assassin ("/dbg kit assassin"). A dummy is spawned ahead of you when none is near.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local HealthService = require(script.Parent.HealthService)
local NpcService = require(script.Parent.NpcService)

local Harness = {
	DummyType = "TrainingDummy",
	DummyDistance = 7, -- about the sample's target distance (4.5 - 8.7 units of 1.15 studs)
	NearDummy = 14,
	DummyHealth = 1000000,
	ChargeHoldSeconds = 0.9, -- held past the charge's minimum
	GapSeconds = 1.5,
	AmbushEndBehind = 2.5, -- as5: where the step ends, studs past the dummy (the stab reaches 5)
}

local MOVES: { [string]: { string } } = {
	as1 = { "AssassinStab1", "AssassinStab2", "AssassinStab3", "AssassinStab4" },
	as2 = { "AssassinBackstab" },
	as3 = { "AssassinSmoke" },
	as4 = { "AssassinDash" },
	as5 = { "ClassAssassinStep", "AssassinStab1" },
	as6 = { "ClassAssassinVenom" },
	as7 = { "ClassAssassinReaper" },
}
local ORDER = { "as1", "as2", "as3", "as4", "as5", "as6", "as7" }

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
	print(`[AFX] {actionId}`)
	ActionState.resetCooldowns(character)
	local aim = flat(dummy:GetPivot().Position - root.Position)
	local action = Actions.get(actionId)
	local reason: string?
	if action and action.Charge then
		reason = AttackService.startCharge(character, actionId, aim)
		if not reason then
			task.wait(math.max(action.Charge.MinSeconds + 0.05, Harness.ChargeHoldSeconds))
			reason = AttackService.releaseCharge(character, aim, "afx harness")
		end
	else
		reason = AttackService.tryStartAction(character, actionId, aim, dummy, 1)
	end
	if reason then
		warn(`[AFX] {actionId}: {reason}`)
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
		warn("[AFX] busy")
		return
	end
	local list: { string } = if which == "all" then ORDER elseif MOVES[which] then { which } else {}
	if #list == 0 then
		warn("[AFX] usage: /dbg afx as1..as7 | all")
		return
	end
	busy = true
	task.spawn(function()
		local dummy = dummyFor(character, root)
		for i, key in list do
			if key == "as5" then
				-- the step dashes a fixed Lunge.Distance through the target; start far enough back that it ends
				-- inside the stab's range behind the dummy, then turn to it before the ambush stab (a player turns
				-- round the same way). Positions only: no damage, range or timing changes.
				local lunge = Actions.get("ClassAssassinStep")
				local dashLen = if lunge and (lunge :: any).Lunge then (lunge :: any).Lunge.Distance else 14
				local d = dummy:GetPivot().Position
				local back = flat(root.Position - d)
				local start = d + back * (dashLen - Harness.AmbushEndBehind)
				character:PivotTo(CFrame.lookAt(start, start - back))
				task.wait(0.1)
				play(character, root, dummy, "ClassAssassinStep")
				local at = character:GetPivot().Position
				character:PivotTo(CFrame.lookAt(at, at + flat(dummy:GetPivot().Position - at)))
				task.wait(0.05)
				play(character, root, dummy, "AssassinStab1")
			else
				for _, actionId in MOVES[key] do
					play(character, root, dummy, actionId)
				end
			end
			if i < #list then
				task.wait(Harness.GapSeconds)
			end
		end
		busy = false
	end)
end

return Harness

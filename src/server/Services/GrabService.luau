--!strict
-- Grab primitive: the SERVER holds the target in front of the holder (target root anchored and
-- placed every frame), state Grabbed / Grabbing. Released on: timeout (HoldSeconds), the holder
-- taking a big enough hit (an ally frees you), any interrupt of either side (stun, Downed, death),
-- or either model leaving. Data comes from the action's Grab table.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)

type GrabDef = CombatConfig.GrabDef

type Grab = {
	holder: Model,
	target: Model,
	targetRoot: BasePart,
	def: GrabDef,
	holderToken: number,
	targetToken: number,
	wasAnchored: boolean,
	connection: RBXScriptConnection?,
	released: boolean,
}

local GrabService = {}

local byHolder: { [Model]: Grab } = {}
local byTarget: { [Model]: Grab } = {}

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function release(grab: Grab, reason: string)
	if grab.released then
		return
	end
	grab.released = true
	if grab.connection then
		grab.connection:Disconnect()
	end
	byHolder[grab.holder] = nil
	byTarget[grab.target] = nil

	if grab.targetRoot.Parent then
		grab.targetRoot.Anchored = grab.wasAnchored
	end
	grab.target:SetAttribute(CombatConfig.GrabbedByAttribute, nil)
	MovementService.exempt(grab.target, CombatConfig.Movement.ExemptGraceSeconds)

	ActionState.finish(grab.target, grab.targetToken, "released")
	if ActionState.isCurrent(grab.holder, grab.holderToken) then
		local token = ActionState.begin(grab.holder, "Recovery", grab.def.ReleaseRecovery, "grab released")
		ActionState.after(grab.holder, token, grab.def.ReleaseRecovery, "Idle")
	end
	CombatLog.line(grab.holder, grab.target, "grab", 0, `released:{reason}`)
end

-- Starts holding `target`. Returns false (nothing changes) if either side cannot take part.
function GrabService.grab(holder: Model, target: Model, def: GrabDef): boolean
	if byHolder[holder] or byTarget[holder] or byTarget[target] then
		return false
	end
	local targetCombatant = HealthService.get(target)
	local holderRoot = getRoot(holder)
	local targetRoot = getRoot(target)
	if not targetCombatant or not targetCombatant.alive or targetCombatant.downed then
		return false
	end
	if not holderRoot or not targetRoot then
		return false
	end

	local grab: Grab = {
		holder = holder,
		target = target,
		targetRoot = targetRoot,
		def = def,
		holderToken = 0,
		targetToken = 0,
		wasAnchored = targetRoot.Anchored,
		connection = nil,
		released = false,
	}
	-- Registered first, so the interrupts below are recognised as this grab's own.
	byHolder[holder] = grab
	byTarget[target] = grab
	grab.targetToken = ActionState.interrupt(target, "grabbed", "Grabbed", ActionState.FOREVER)
	grab.holderToken = ActionState.begin(holder, "Grabbing", ActionState.FOREVER, "grab")
	target:SetAttribute(CombatConfig.GrabbedByAttribute, holder.Name)

	targetRoot.Anchored = true
	MovementService.exempt(target, def.HoldSeconds + CombatConfig.Movement.ExemptGraceSeconds)
	grab.connection = RunService.Heartbeat:Connect(function()
		if holderRoot.Parent == nil or targetRoot.Parent == nil then
			release(grab, "model gone")
			return
		end
		target:PivotTo(holderRoot.CFrame * CFrame.new(0, 0, -def.HoldDistance) * CFrame.Angles(0, math.pi, 0))
	end)
	task.delay(def.HoldSeconds, function()
		release(grab, "timeout")
	end)
	CombatLog.line(holder, target, "grab", 0, "grabbed")
	return true
end

function GrabService.isGrabbed(model: Model): boolean
	return byTarget[model] ~= nil
end

function GrabService.start()
	ActionState.onInterrupt(function(model: Model, cause: string)
		local asHolder = byHolder[model]
		if asHolder and cause ~= "grab" then
			release(asHolder, `holder {cause}`)
		end
		local asTarget = byTarget[model]
		if asTarget and cause ~= "grabbed" then
			release(asTarget, `target {cause}`)
		end
	end)
	HealthService.onDamaged(function(combatant: HealthService.Combatant, amount: number)
		local grab = byHolder[combatant.model]
		if grab and amount >= grab.def.BreakOnHolderDamage then
			release(grab, "holder hit")
		end
	end)
	HealthService.onRemoved(function(combatant: HealthService.Combatant)
		local asHolder = byHolder[combatant.model]
		if asHolder then
			release(asHolder, "holder removed")
		end
		local asTarget = byTarget[combatant.model]
		if asTarget then
			release(asTarget, "target removed")
		end
	end)
end

return GrabService

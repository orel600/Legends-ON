--!strict
-- Downed and revive (players only; NPCs always die). At 0 HP a player goes Downed instead of dying:
-- can't act or move, takes no damage, and bleeds out after BleedoutSeconds. An ally revives by
-- holding "revive" (ReviveRequest Start/Stop) within ReviveRange for ReviveSeconds; the server
-- re-checks range, the reviver's state and the target every CheckSeconds.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ActionState = require(script.Parent.ActionState)
local CombatLog = require(script.Parent.CombatLog)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local Remotes = require(script.Parent.Remotes)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)

local Settings = CombatConfig.Downed

type Combatant = HealthService.Combatant
type SavedMovement = { walkSpeed: number, jumpPower: number, jumpHeight: number, root: BasePart?, wasAnchored: boolean }
type Revive = { target: Model, token: number }

local DownedService = {}

local downedSince: { [Model]: number } = {} -- unique stamp per Downed period
local savedMovement: { [Model]: SavedMovement } = {}
local revives: { [Model]: Revive } = {} -- reviver -> revive in progress
local stampCounter = 0

-- Is someone mid-channel on this player right now?
local function beingRevived(model: Model): boolean
	for _, revive in revives do
		if revive.target == model then
			return true
		end
	end
	return false
end

-- While Downed the SERVER holds the position: the root is put on the ground and anchored, so a
-- client WalkSpeed override cannot crawl. WalkSpeed/Jump are zeroed too. Undone on revive or death.
local function freeze(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local found = model:FindFirstChild("HumanoidRootPart")
	local root = if found and found:IsA("BasePart") then found else nil
	savedMovement[model] = {
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
		root = root,
		wasAnchored = if root then root.Anchored else false,
	}
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	if root then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = CollectionService:GetTagged(CombatConfig.Tag)
		local ground = workspace:Raycast(root.Position, Vector3.yAxis * -CombatConfig.Movement.GroundCheckDepth, params)
		if ground then
			local standY = ground.Position.Y + humanoid.HipHeight + root.Size.Y / 2
			model:PivotTo(root.CFrame.Rotation + Vector3.new(root.Position.X, standY, root.Position.Z))
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
	end
end

local function unfreeze(model: Model)
	local saved = savedMovement[model]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if saved and humanoid then
		-- Heroes get their current normal speed (stat points may have changed while downed).
		humanoid.WalkSpeed = if game:GetService("Players"):GetPlayerFromCharacter(model)
			then KitService.walkSpeed(model)
			else saved.walkSpeed
		humanoid.JumpPower = saved.jumpPower
		humanoid.JumpHeight = saved.jumpHeight
	end
	if saved and saved.root and saved.root.Parent then
		saved.root.Anchored = saved.wasAnchored
	end
	savedMovement[model] = nil
end

-- Out in the open world with no standing player close enough to help, waiting out the full
-- bleedout is just a frozen screen: go down for a short beat, then respawn in town.
local function bleedoutFor(model: Model): number
	local player = Players:GetPlayerFromCharacter(model)
	if not player or not WorldZones.isOverworld(player:GetAttribute("Zone")) then
		return Settings.BleedoutSeconds -- arena runs keep the normal rules (wave-end revive)
	end
	local here = model:GetPivot().Position
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local ally = if character and character ~= model then HealthService.get(character) else nil
		if
			ally
			and ally.alive
			and not ally.downed
			and ((character :: Model):GetPivot().Position - here).Magnitude <= Settings.SoloAllyRange
		then
			return Settings.BleedoutSeconds
		end
	end
	return Settings.SoloBleedoutSeconds
end

local function onDowned(combatant: Combatant)
	local model = combatant.model
	stampCounter += 1
	local stamp = stampCounter
	downedSince[model] = stamp
	freeze(model)
	local bleedout = bleedoutFor(model)
	-- the downed player's own bar counts this down (Asta 3.12: "DOWNED", then 9 s with no word)
	model:SetAttribute("DownedEndsAt", workspace:GetServerTimeNow() + bleedout)
	CombatLog.line(nil, model, "downed", 0, `downed (bleedout {bleedout}s)`)
	-- The solo bleedout out in the world (SoloBleedoutSeconds) is as short as a revive channel
	-- (ReviveSeconds), and the ally check happens ONCE, when you go down: with a teammate just
	-- outside SoloAllyRange at that moment, they could run over, start reviving, and you still died
	-- mid-channel, every time (code review, 2.12). So when the timer comes up and a rescue is
	-- actually in progress, it gets the time it needs instead of dying under the reviver's hands.
	-- Nothing else changes: with no revive running, the bleedout is exactly as long as before.
	local function bleedOut()
		if downedSince[model] ~= stamp then
			return -- revived, or already dead
		end
		if beingRevived(model) then
			CombatLog.line(nil, model, "downed", 0, "bleedout held: a revive is in progress")
			task.delay(Settings.ReviveSeconds, bleedOut)
			return
		end
		downedSince[model] = nil
		CombatLog.line(nil, model, "downed", 0, "bled out")
		HealthService.kill(model, nil)
	end
	task.delay(bleedout, bleedOut)
end

-- Ends Downed right now with `fraction` (default ReviveHealthFraction) of max health.
-- Returns false if not Downed.
function DownedService.reviveNow(model: Model, fraction: number?): boolean
	local combatant = HealthService.get(model)
	if not combatant or not downedSince[model] then
		return false
	end
	if not HealthService.reviveFromDowned(model, combatant.maxHealth * (fraction or Settings.ReviveHealthFraction)) then
		return false
	end
	downedSince[model] = nil
	unfreeze(model)
	ActionState.begin(model, "Idle", 0, "revived")
	-- A short grace so a revived player is not chain-hit while standing up.
	if not combatant.invulnerable then
		HealthService.setInvulnerable(model, true)
		task.delay(Settings.ReviveGraceSeconds, function()
			HealthService.setInvulnerable(model, false)
		end)
	end
	return true
end

local function inReach(reviver: Model, target: Model): boolean
	return (reviver:GetPivot().Position - target:GetPivot().Position).Magnitude <= Settings.ReviveRange
end

function DownedService.startRevive(reviver: Model, target: Model): string?
	if reviver == target then
		return "cannot revive yourself"
	end
	local ok, reason = ActionState.canAct(reviver)
	if not ok then
		return reason
	end
	local targetCombatant = HealthService.get(target)
	if not targetCombatant or not targetCombatant.player or not downedSince[target] then
		return "target not downed"
	end
	if not inReach(reviver, target) then
		return "target out of revive range"
	end

	local stamp = downedSince[target]
	local token = ActionState.begin(reviver, "Reviving", ActionState.FOREVER, "revive")
	revives[reviver] = { target = target, token = token }
	task.spawn(function()
		local elapsed = 0
		while elapsed < Settings.ReviveSeconds do
			elapsed += task.wait(Settings.CheckSeconds)
			local reason: string? = nil
			if not ActionState.isCurrent(reviver, token) then
				reason = "reviver interrupted"
			elseif downedSince[target] ~= stamp then
				reason = "target no longer downed"
			elseif not inReach(reviver, target) then
				reason = "out of range"
			end
			if reason then
				revives[reviver] = nil
				ActionState.finish(reviver, token, "revive broken")
				CombatLog.line(reviver, target, "revive", 0, `rejected:{reason}`)
				return
			end
		end
		revives[reviver] = nil
		ActionState.finish(reviver, token, "revive done")
		if DownedService.reviveNow(target) then
			CombatLog.line(reviver, target, "revive", 0, "revived")
		end
	end)
	return nil
end

function DownedService.stopRevive(reviver: Model)
	local revive = revives[reviver]
	if revive then
		revives[reviver] = nil
		ActionState.finish(reviver, revive.token, "revive stopped")
	end
end

local function validateRequest(phase: any, ...: any): boolean
	local count = select("#", ...)
	if phase == "Stop" then
		return count == 0
	end
	local target = ...
	return phase == "Start" and count == 1 and typeof(target) == "Instance" and (target :: Instance):IsA("Model")
end

function DownedService.start()
	HealthService.setDownedInterceptor(function(combatant: Combatant): boolean
		return Settings.Enabled and combatant.player ~= nil
	end)
	HealthService.onDowned(onDowned)
	HealthService.onDied(function(combatant: Combatant)
		downedSince[combatant.model] = nil
		unfreeze(combatant.model) -- let the body fall (root un-anchored)
	end)
	HealthService.onRemoved(function(combatant: Combatant)
		downedSince[combatant.model] = nil
		savedMovement[combatant.model] = nil
		revives[combatant.model] = nil
	end)
	Remotes.onEvent("ReviveRequest", validateRequest, function(player: Player, phase: any, target: any)
		local character = player.Character
		if not character then
			return
		end
		if phase == "Start" then
			local reason = DownedService.startRevive(character, target :: Model)
			if reason then
				CombatLog.line(character, target, "revive", 0, `rejected:{reason}`)
			end
		else
			DownedService.stopRevive(character)
		end
	end)
end

return DownedService

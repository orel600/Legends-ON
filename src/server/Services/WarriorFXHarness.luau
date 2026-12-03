--!strict
-- Studio-only test bench for the rebuilt Warrior effects (Phase 3 of Orel's brief, 3.12.2026).
-- "/dbg wfx ..." through CombatDebug, which only runs in Studio. It plays real actions through the
-- real server paths (AttackService, GuardService), so what you see is what players get:
--
--   /dbg wfx demo [off]         Orel's demo: the new effects AND his Warrior hero model (HeroVisuals,
--                               ARI's clips v2), no gear looks over him, music low; respawns you
--   /dbg wfx new | old          the new effects (WarriorFX) or the legacy ones, this Studio session
--   /dbg wfx speed 1 | 0.25     effect playback speed (effects only: gameplay keeps its timing)
--   /dbg wfx log on | off       client output: particles, lights and sounds per effect (on by default)
--   /dbg wfx side               turn around in place, the dummy with you (films the other side)
--   /dbg wfx combo              cuts 1-2-3 (the finisher) on the dummy in front of you
--   /dbg wfx guard              raise your guard for 1.5 s
--   /dbg wfx blocked            the dummy hits your raised guard (after the parry window)
--   /dbg wfx parry              the dummy hits you inside the parry window
--   /dbg wfx special            Q3: Piercing Lunge (or Rising Cut, with that pick)
--   /dbg wfx charge             Q2: hold and release the charge (Whirlwind or Overhead Break)
--   /dbg wfx whirl | cry | skyfall   the class skills (cooldowns apply; level is not checked)
--   /dbg wfx all                combo, guard, blocked, parry, then special, charge and the skills
--   /dbg wfx wn1 <slash> <impact>   the WN1 pilot's systems (slash flipbook|beam|mesh, impact
--                                   flipbook|particles|mesh; "reset" = the config's pick)
--   /dbg wfx wn1 samples        every WN1 sample in turn, one combo each, its name on screen
--   /dbg wfx layers a | b | reset   the layers over WN2-WN6 / Cry / Skyfall: rings by Mesh (a) or
--                                   by particles plus the Lunge Beam streak (b)
--   /dbg wfx layers samples     every action in sample A, then in sample B, the name on screen
--
-- You must be the Warrior ("/dbg kit warrior"). A dummy is spawned in front of you when none is near.
-- The switches are ReplicatedStorage attributes, which WarriorFX reads only in Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local GuardService = require(script.Parent.GuardService)
local LayersCfg = require(ReplicatedStorage.Shared.Config.WarriorLayersConfig)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local NpcService = require(script.Parent.NpcService)

local Harness = {
	DummyType = "TrainingDummy",
	DummyDistance = 5, -- inside the Warrior combo's reach
	DummyAngle = 40, -- degrees to the right of where you face
	NearDummy = 8, -- an NPC this close is reused
	ComboAction = "WarriorCombo1", -- the server chains it into 2 and 3
	DummyAction = "TestStrike", -- what the dummy swings at you
	GuardSeconds = 1.5,
	DummyHealth = 1000000, -- the harness dummy never dies mid-run (QUINN 12.03: B's Skyfall killed it)
	BlockedAfterWindowSeconds = 0.2, -- blocked: the hit lands this long after the parry window
	GapSeconds = 1.2, -- between the steps of "all"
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

-- Alive, at full and very high health (the harness dummy must survive every sample).
local function toughen(dummy: Model)
	local combatant = HealthService.get(dummy)
	if combatant and not combatant.alive then
		HealthService.revive(dummy)
	end
	HealthService.setMaxHealth(dummy, Harness.DummyHealth)
	HealthService.setHealth(dummy, Harness.DummyHealth)
end

local function dummyFor(character: Model, root: BasePart): Model
	local best: Model? = nil
	local bestDistance = Harness.NearDummy
	for _, model in NpcService.getAll() do
		local distance = (model:GetPivot().Position - root.Position).Magnitude
		if distance <= bestDistance then
			best, bestDistance = model, distance
		end
	end
	if best then
		toughen(best)
		if typeof(best:GetAttribute("WFXHome")) ~= "CFrame" then
			best:SetAttribute("WFXHome", best:GetPivot()) -- dummyHits puts it back here
		end
		return best
	end
	-- to the front-right, not straight ahead: the default camera behind you then sees both of you
	-- (QUINN 3.12: straight ahead, the dummy hid the hero during Whirl / Cry)
	local look = flat((root.CFrame * CFrame.Angles(0, -math.rad(Harness.DummyAngle), 0)).LookVector)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local front = root.Position + look * Harness.DummyDistance
	local hit = workspace:Raycast(front + Vector3.yAxis * 5, Vector3.yAxis * -50, params)
	local yaw = math.deg(math.atan2(look.X, look.Z)) + 180 -- facing you
	local dummy = NpcService.spawn(Harness.DummyType, if hit then hit.Position else front, NpcService.getFolder(), yaw)
	dummy:SetAttribute("WFXHome", dummy:GetPivot()) -- dummyHits puts it back here
	toughen(dummy)
	return dummy
end

local function seconds(actionId: string): number
	local action = Actions.get(actionId)
	return if action then action.Windup + action.Active + action.Recovery else 0.5
end

-- The dummy faces you and uses its action on you (the CombatDebug "dummyattack" path).
local function dummyHits(dummy: Model, character: Model)
	local from, to = rootOf(dummy), rootOf(character)
	if not from or not to then
		return
	end
	-- QUINN 12.03: in the layer samples' B pass the dummy never swung. A's parry (and the hero's own
	-- hits since) left it stunned / busy / knocked away, so reset it first: back home, Idle, no cooldowns.
	local home = dummy:GetAttribute("WFXHome")
	if typeof(home) ~= "CFrame" then
		dummy:SetAttribute("WFXHome", dummy:GetPivot())
	elseif (home.Position - dummy:GetPivot().Position).Magnitude > 1 then
		dummy:PivotTo(home)
	end
	toughen(dummy)
	if not ActionState.canAct(dummy) then
		ActionState.interrupt(dummy, "wfx harness reset", "Idle", 0)
	end
	ActionState.resetCooldowns(dummy)
	task.wait() -- one frame, so the revive / Idle settle before the swing
	from = rootOf(dummy) or from
	local look = flat(to.Position - from.Position)
	dummy:PivotTo(CFrame.lookAt(dummy:GetPivot().Position, dummy:GetPivot().Position + look))
	-- the hero faces the dummy right at the swing (QUINN 12.03: after B's Skyfall / lunge, and the
	-- dummy's move home, the blocked hit landed outside the guard arc)
	local heroAt = character:GetPivot().Position
	character:PivotTo(CFrame.lookAt(heroAt, heroAt - look))
	local reason =
		AttackService.tryStartAction(dummy, Harness.DummyAction, (to.Position - from.Position).Unit, character, 1)
	if reason then
		warn(`[WFX] the dummy could not swing: {reason}`)
	end
end

-- The sample's name at the top of the screen while it plays (for the side-by-side film).
local function label(player: Player, text: string?)
	local gui = player:FindFirstChild("PlayerGui")
	local old = gui and gui:FindFirstChild("WFXSampleLabel")
	if old then
		old:Destroy()
	end
	if not gui or not text then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "WFXSampleLabel"
	screen.ResetOnSpawn = false
	local box = Instance.new("TextLabel")
	box.Size = UDim2.new(0.6, 0, 0, 44)
	box.Position = UDim2.new(0.2, 0, 0, 70)
	box.BackgroundColor3 = Color3.new(0, 0, 0)
	box.BackgroundTransparency = 0.4
	box.TextColor3 = Color3.new(1, 1, 1)
	box.TextScaled = true
	box.Font = Enum.Font.GothamBold
	box.Text = text
	box.Parent = screen
	screen.Parent = gui
end

local function combo(character: Model, root: BasePart, dummy: Model)
	print("[WFX] combo: every cut to the finisher")
	local stepId = Harness.ComboAction
	for step = 1, 6 do -- (3 cuts, or 4 with that pick; the finisher ends it)
		local aim = flat(dummy:GetPivot().Position - root.Position)
		local reason = AttackService.tryStartAction(character, Harness.ComboAction, aim, nil, 1)
		if reason then
			warn(`[WFX] cut {step}: {reason}`)
			return
		end
		task.wait(seconds(stepId) + 0.05)
		local action = Actions.get(stepId)
		if not action or not action.ComboNext then
			return
		end
		stepId = action.ComboNext
	end
end

-- Every WN1 sample (WarriorLayersConfig.WN1Samples): one full combo each, its name on screen.
local function samples(player: Player, character: Model, root: BasePart, dummy: Model)
	for i, pair in LayersCfg.WN1Samples do
		ReplicatedStorage:SetAttribute("WN1Slash", pair[1])
		ReplicatedStorage:SetAttribute("WN1Impact", pair[2])
		local name = if pair[1] == "Flipbook"
			then "Flipbook (the concept frames)"
			else `Slash: {pair[1]}   Impact: {pair[2]}`
		label(player, `WN1 sample {i}/{#LayersCfg.WN1Samples}   {name}`)
		print(`[WFX] wn1 sample {i}: slash {pair[1]}, impact {pair[2]}`)
		task.wait(0.6)
		combo(character, root, dummy)
		task.wait(Harness.GapSeconds + 0.6)
	end
	label(player, nil)
	ReplicatedStorage:SetAttribute("WN1Slash", nil)
	ReplicatedStorage:SetAttribute("WN1Impact", nil)
end

local function guard(character: Model)
	print("[WFX] guard")
	local reason = GuardService.startGuard(character, nil)
	if reason then
		warn(`[WFX] guard: {reason}`)
		return
	end
	task.wait(Harness.GuardSeconds)
	GuardService.stopGuard(character)
end

-- Raise the guard, then have the dummy's hit land at `landAfter` seconds past the raise. You face
-- the dummy first (a guard only blocks from the front), and god mode is off for the hit (an
-- invulnerable target rejects it before the guard sees it); both come back as they were.
local function guardedHit(character: Model, dummy: Model, landAfter: number, label: string)
	print(`[WFX] {label}`)
	local root, other = rootOf(character), rootOf(dummy)
	if root and other then
		local look = flat(other.Position - root.Position)
		if look.Magnitude > 0.01 then
			local pivot = character:GetPivot().Position
			character:PivotTo(CFrame.lookAt(pivot, pivot + look))
		end
	end
	local combatant = HealthService.get(character)
	local wasGod = combatant ~= nil and combatant.invulnerable
	if wasGod then
		HealthService.setInvulnerable(character, false)
	end
	local profile = KitService.guardFor(character)
	local action = Actions.get(Harness.DummyAction)
	local windup = if action then action.Windup else 0
	local swingAt = profile.RaiseSeconds + landAfter - windup -- seconds after the guard press
	if swingAt < 0 then
		dummyHits(dummy, character)
		task.wait(-swingAt)
		local reason = GuardService.startGuard(character, nil)
		if reason then
			warn(`[WFX] {label}: guard {reason}`)
		end
	else
		local reason = GuardService.startGuard(character, nil)
		if reason then
			warn(`[WFX] {label}: guard {reason}`)
			return
		end
		task.wait(swingAt)
		dummyHits(dummy, character)
	end
	task.wait(windup + 0.6)
	GuardService.stopGuard(character)
	if wasGod and character.Parent then
		HealthService.setInvulnerable(character, true)
	end
end

-- One action at the dummy (Skyfall locks on to it). Waits the action's length.
local function cast(character: Model, root: BasePart, dummy: Model, actionId: string)
	print(`[WFX] {actionId}`)
	local aim = flat(dummy:GetPivot().Position - root.Position)
	local reason = AttackService.tryStartAction(character, actionId, aim, dummy, 1)
	if reason then
		warn(`[WFX] {actionId}: {reason}`)
		return
	end
	task.wait(seconds(actionId) + 0.1)
end

local function charge(character: Model, root: BasePart, dummy: Model)
	print("[WFX] WarriorCharge (hold, release)")
	local action = Actions.get("WarriorCharge")
	local aim = flat(dummy:GetPivot().Position - root.Position)
	local reason = AttackService.startCharge(character, "WarriorCharge", aim)
	if reason or not action or not action.Charge then
		warn(`[WFX] charge: {reason or "no charge action"}`)
		return
	end
	task.wait(action.Charge.MinSeconds + 0.05)
	AttackService.releaseCharge(character, aim, "wfx harness")
	task.wait(seconds("WarriorCharge") + 0.1)
end

local SKILLS: { [string]: string } =
	{ whirl = "ClassWarriorWhirl", cry = "ClassWarriorCry", skyfall = "ClassWarriorSkyfall" }
local SKILL_ORDER = { "whirl", "cry", "skyfall" } -- "all" runs them in this order

local function blocked(character: Model, dummy: Model)
	local profile = KitService.guardFor(character)
	guardedHit(character, dummy, profile.ParryWindowSeconds + Harness.BlockedAfterWindowSeconds, "blocked")
end

local function parry(character: Model, dummy: Model)
	local profile = KitService.guardFor(character)
	guardedHit(character, dummy, profile.ParryWindowSeconds * 0.5, "parry")
end

function Harness.run(player: Player, character: Model, args: { string })
	if not RunService:IsStudio() then
		return
	end
	local sub = string.lower(args[1] or "")
	if sub == "demo" then
		local on = string.lower(args[2] or "") ~= "off"
		-- off clears the overrides: the configs decide again (not "forced off")
		ReplicatedStorage:SetAttribute("WarriorFXUseNew", if on then true else nil)
		ReplicatedStorage:SetAttribute("HeroVisuals_Warrior", if on then true else nil)
		-- the demo look: the bare approved hero (no gear over him), the music low under the effects
		ReplicatedStorage:SetAttribute("WarriorDemo", if on then true else nil)
		if ReplicatedStorage:GetAttribute("WarriorFXLog") == nil then
			ReplicatedStorage:SetAttribute("WarriorFXLog", true)
		end
		if KitService.getKitName(player) ~= "Warrior" then
			warn("[WFX] demo: be the Warrior too (/dbg kit warrior), then /dbg wfx demo again")
		end
		print(`[WFX] demo {if on then "ON: new effects + hero model; respawning" else "OFF; respawning"}`)
		player:LoadCharacterAsync() -- the hero model is chosen at spawn
		return
	elseif sub == "new" or sub == "old" then
		ReplicatedStorage:SetAttribute("WarriorFXUseNew", sub == "new")
		print(`[WFX] {if sub == "new" then "new (WarriorFX)" else "legacy"} effects`)
		return
	elseif sub == "speed" then
		local value = tonumber(args[2])
		if value and value > 0 and value <= 1 then
			ReplicatedStorage:SetAttribute("WarriorFXTimeScale", value)
			print(`[WFX] effect speed {value}x`)
		else
			warn("[WFX] usage: /dbg wfx speed 1|0.25")
		end
		return
	elseif sub == "side" then
		-- the hero turns 180 degrees in place and a near dummy swings round with him, so the same
		-- camera now films the strike going to the other side of the screen (QA: the mirrored sheets)
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local turn = CFrame.new(root.Position) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-root.Position)
		for _, model in NpcService.getAll() do
			if (model:GetPivot().Position - root.Position).Magnitude <= Harness.NearDummy then
				model:PivotTo(turn * model:GetPivot())
			end
		end
		character:PivotTo(turn * character:GetPivot())
		print("[WFX] side: turned around")
		return
	elseif sub == "wn1" and string.lower(args[2] or "") ~= "samples" then
		local slash, impact = string.lower(args[2] or ""), string.lower(args[3] or "")
		local proper = { flipbook = "Flipbook", beam = "Beam", mesh = "Mesh", particles = "Particles" }
		if slash == "reset" then
			ReplicatedStorage:SetAttribute("WN1Slash", nil)
			ReplicatedStorage:SetAttribute("WN1Impact", nil)
			print("[WFX] wn1: the config's pick")
		elseif proper[slash] and proper[slash] ~= "Particles" then
			ReplicatedStorage:SetAttribute("WN1Slash", proper[slash])
			ReplicatedStorage:SetAttribute(
				"WN1Impact",
				if proper[impact] and impact ~= "beam" then proper[impact] else nil
			)
			print(`[WFX] wn1: slash {proper[slash]}, impact {proper[impact] or "(config)"}`)
		else
			warn("[WFX] usage: /dbg wfx wn1 flipbook|beam|mesh [flipbook|particles|mesh] | reset | samples")
		end
		return
	elseif sub == "layers" and string.lower(args[2] or "") ~= "samples" then
		local pick = string.upper(args[2] or "")
		if pick == "A" or pick == "B" then
			ReplicatedStorage:SetAttribute("LayerSample", pick)
			print(`[WFX] layers: sample {pick}`)
		elseif pick == "RESET" then
			ReplicatedStorage:SetAttribute("LayerSample", nil)
			print("[WFX] layers: the config's sample")
		else
			warn("[WFX] usage: /dbg wfx layers a|b|reset|samples")
		end
		return
	elseif sub == "log" then
		ReplicatedStorage:SetAttribute("WarriorFXLog", string.lower(args[2] or "") ~= "off")
		print(`[WFX] log {ReplicatedStorage:GetAttribute("WarriorFXLog")}`)
		return
	end
	if sub == "wn1" then
		sub = "wn1samples"
	elseif sub == "layers" then
		sub = "layersamples"
	end
	local valid = sub == "wn1samples"
		or sub == "layersamples"
		or sub == "combo"
		or sub == "guard"
		or sub == "blocked"
		or sub == "parry"
		or sub == "special"
		or sub == "charge"
		or SKILLS[sub] ~= nil
		or sub == "all"
	if not valid then
		warn(
			"[WFX] usage: /dbg wfx demo [off] | side | new|old | speed 1|0.25 | log on|off | combo | guard | blocked | parry"
				.. " | special | charge | whirl | cry | skyfall | all"
		)
		return
	end
	if KitService.getKitName(player) ~= "Warrior" then
		warn("[WFX] be the Warrior first: /dbg kit warrior")
		return
	end
	local root = rootOf(character)
	if not root then
		return
	end
	if busy then
		warn("[WFX] still running the last one")
		return
	end
	if ReplicatedStorage:GetAttribute("WarriorFXLog") == nil then
		ReplicatedStorage:SetAttribute("WarriorFXLog", true)
	end
	local mode = if ReplicatedStorage:GetAttribute("WarriorFXUseNew") == true then "new" else "legacy"
	print(`[WFX] {sub}, {mode} effects (counts print in the client output)`)
	local dummy = dummyFor(character, root)
	busy = true
	task.spawn(function()
		local ok, err = pcall(function()
			if sub == "wn1samples" then
				samples(player, character, root, dummy)
			end
			if sub == "layersamples" then
				-- every layered action in sample A, then B (skill cooldowns apply: a skill still cooling
				-- down prints its reason and the run goes on)
				for _, pick in { "A", "B" } do
					if pick == "B" then
						task.wait(Harness.GapSeconds) -- let A's last parry stun run out (dummyHits also resets)
						toughen(dummy)
					end
					ReplicatedStorage:SetAttribute("LayerSample", pick)
					for _, step in LayersCfg.LayerActions do
						label(player, `Layers sample {pick}: {step}`)
						print(`[WFX] layers {pick}: {step}`)
						if step == "combo" then
							combo(character, root, dummy)
						elseif step == "special" then
							cast(character, root, dummy, "WarriorSpecial")
						elseif step == "charge" then
							charge(character, root, dummy)
						elseif step == "blocked" then
							blocked(character, dummy)
						elseif step == "parry" then
							parry(character, dummy)
						elseif SKILLS[step] then
							cast(character, root, dummy, SKILLS[step])
						end
						task.wait(Harness.GapSeconds)
					end
				end
				label(player, nil)
				ReplicatedStorage:SetAttribute("LayerSample", nil)
			end
			if sub == "combo" or sub == "all" then
				combo(character, root, dummy)
			end
			if sub == "all" then
				task.wait(Harness.GapSeconds)
			end
			if sub == "guard" or sub == "all" then
				guard(character)
			end
			if sub == "all" then
				task.wait(Harness.GapSeconds)
			end
			if sub == "blocked" or sub == "all" then
				blocked(character, dummy)
			end
			if sub == "all" then
				task.wait(Harness.GapSeconds)
			end
			if sub == "parry" or sub == "all" then
				parry(character, dummy)
			end
			if sub == "special" or sub == "all" then
				if sub == "all" then
					task.wait(Harness.GapSeconds)
				end
				cast(character, root, dummy, "WarriorSpecial")
			end
			if sub == "charge" or sub == "all" then
				if sub == "all" then
					task.wait(Harness.GapSeconds)
				end
				charge(character, root, dummy)
			end
			for _, word in SKILL_ORDER do
				local actionId = SKILLS[word]
				if sub == word or sub == "all" then
					if sub == "all" then
						task.wait(Harness.GapSeconds)
					end
					cast(character, root, dummy, actionId)
				end
			end
		end)
		busy = false
		if not ok then
			warn(`[WFX] {err}`)
		end
	end)
end

return Harness

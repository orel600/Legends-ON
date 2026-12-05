--!strict
-- Epic boss and pack-leader fights (BossFightConfig, "Magna 8"). Server only: it decides every
-- pause, rage and hit; clients only show them (client BossFightFx, CombatEvent kind Config.Event).
-- Works on the creatures other services already make, read by attribute:
--   WildBoss   = the hourly world boss (WorldBossService) and Gnarlhorn (WildEliteService)
--   PackLeader = a crowned pack leader (WildPackService)
--   * intro / war cry the first time a player comes close (a short pause + roar)
--   * bosses: rage at half health (faster, harder, powers sooner) + the telegraphed Cataclysm
--   * leaders: the telegraphed Leader Slam
--   * the slow-motion death: tells the clients, keeps the body a little longer
-- Every hit goes through HealthService.applyDamage (the elite / pack damage modifiers apply).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossFightConfig = require(ReplicatedStorage.Shared.Config.BossFightConfig)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local ActionState = require(script.Parent.ActionState)
local CreatureService = require(script.Parent.CreatureService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)

local Cfg = BossFightConfig
local ROAR_ATTRIBUTE: string = WildEliteConfig.Boss.Visual.RoarAttribute
local TELL_TAG = "WildTell" -- client WildEliteFx grows the fill; BossFightFx shows "MOVE!"
local GNARLHORN_COLOR = Color3.fromRGB(150, 255, 110) -- its aura (WildEliteService.wakeBoss)

local BossFightService = {}

type BossState = {
	model: Model,
	introDone: boolean,
	enraged: boolean,
	nextCataclysm: number, -- os.clock(); math.huge until enraged
}
type LeaderState = {
	model: Model,
	cried: boolean,
	nextSlam: number,
}

local bosses: { [Model]: BossState } = {}
local leaders: { [Model]: LeaderState } = {}
local fxFolder: Folder
local liveTells: { [Model]: { [Part]: boolean } } = {} -- cleared at once when their owner dies

-- ── helpers ────────────────────────────────────────────────────────────

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function isAlive(model: Model): boolean
	if model.Parent == nil then
		return false
	end
	local combatant = HealthService.get(model)
	return combatant ~= nil and combatant.alive
end

local function ground(position: Vector3): Vector3
	local y = MovementService.groundY(position)
	return Vector3.new(position.X, if y then y else position.Y, position.Z)
end

-- Living players within `range` (flat distance) of `position`.
local function playersNear(position: Vector3, range: number): { Player }
	local near = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = rootOf(character)
		local combatant = character and HealthService.get(character)
		if root and combatant and combatant.alive then
			local d = root.Position - position
			if Vector3.new(d.X, 0, d.Z).Magnitude <= range then
				table.insert(near, player)
			end
		end
	end
	return near
end

local function fireNear(position: Vector3, range: number, payload: { [string]: any })
	for _, player in Players:GetPlayers() do
		local root = rootOf(player.Character)
		if root and (root.Position - position).Magnitude <= range then
			Remotes.fireClient("CombatEvent", player, Cfg.Event, payload)
		end
	end
end

-- Bumps the roar attribute: the boss animators pose / play their roar, WildSounds roars.
local function roar(model: Model)
	local current = model:GetAttribute(ROAR_ATTRIBUTE)
	model:SetAttribute(ROAR_ATTRIBUTE, (if type(current) == "number" then current else 0) + 100)
	-- 4.12: a client that adopts the model just after (Asta: the intro roar never played) still roars
	model:SetAttribute(Cfg.RoarAtAttribute, workspace:GetServerTimeNow())
end

local function bossColor(model: Model): Color3
	if model:GetAttribute("WorldBoss") == true then
		local c = workspace:GetAttribute("WorldBossColor")
		if typeof(c) == "Color3" then
			return c
		end
	end
	return GNARLHORN_COLOR
end

local function nameOf(model: Model, fallback: string): string
	for _, key in { "BossName", "TierName", "DisplayName" } do
		local value = model:GetAttribute(key)
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	return fallback
end

-- A glowing ground circle (the shared "something is coming" tell, WildEliteService style).
local function disc(at: Vector3, radius: number, color: Color3, seconds: number): Part
	local p = Instance.new("Part")
	p.Name = "Tell"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.16, radius * 2, radius * 2)
	p.CFrame = CFrame.new(at + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.55
	p:SetAttribute("TellSeconds", seconds)
	p.Parent = fxFolder
	CollectionService:AddTag(p, TELL_TAG)
	return p
end

-- Damages every player within `radius` (flat) and 8 studs of height of `center`.
local function hitArea(attacker: Model, center: Vector3, radius: number, damage: number, actionId: string)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = rootOf(character)
		if character and root then
			local d = root.Position - center
			if Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) <= 8 then
				HealthService.applyDamage(character, damage, {
					attacker = attacker,
					actionId = actionId,
					guardable = false,
				})
			end
		end
	end
end

-- A telegraphed ground slam around `model`: it stands still, the circle fills, then the hit.
local function groundSlam(
	model: Model,
	radius: number,
	tellSeconds: number,
	damage: number,
	actionId: string,
	color: Color3,
	big: boolean
)
	local root = rootOf(model)
	if not root then
		return
	end
	CreatureService.pause(model, tellSeconds + 0.35)
	if big then
		-- 4.12: clients play the boss's windup clip (ZoneMonsterAnimator), timed to land with the hit
		local clips = ZoneMonsterConfig.BossClips
		local count = model:GetAttribute(clips.TellAttribute)
		model:SetAttribute(clips.TellSecondsAttribute, tellSeconds)
		model:SetAttribute(clips.TellAttribute, (if type(count) == "number" then count else 0) + 1)
	end
	local at = ground(root.Position)
	local tell = disc(at, radius, color, tellSeconds)
	local mine = liveTells[model] or {}
	liveTells[model] = mine
	mine[tell] = true
	task.delay(tellSeconds, function()
		mine[tell] = nil
		tell:Destroy()
		if not isAlive(model) or CreatureService.isFrozen() then
			return -- dead, or a story freeze began during the warning
		end
		hitArea(model, at, radius, damage, actionId)
		fireNear(at, Cfg.Death.AudienceRange, { kind = "Impact", at = at, radius = radius, color = color, big = big })
	end)
end

local function idle(model: Model): boolean
	return ActionState.get(model) == "Idle"
end

-- ── bosses ─────────────────────────────────────────────────────────────

local function enrage(state: BossState)
	local model = state.model
	state.enraged = true
	local E = Cfg.Enrage
	model:SetAttribute(Cfg.EnragedAttribute, true)
	local speed = model:GetAttribute("SpeedScale")
	if type(speed) ~= "number" then
		local typeId = model:GetAttribute("Creature")
		local def = if type(typeId) == "string" then WaveConfig.CreatureTypes[typeId] else nil
		speed = if def then def.MoveSpeedScale else 1
	end
	model:SetAttribute("SpeedScale", (speed :: number) * E.SpeedScale)
	local damage = model:GetAttribute("EliteDamageScale")
	model:SetAttribute("EliteDamageScale", (if type(damage) == "number" then damage else 1) * E.DamageScale)
	CreatureService.pause(model, E.PauseSeconds)
	roar(model)
	state.nextCataclysm = os.clock() + E.PauseSeconds + Cfg.Cataclysm.FirstDelaySeconds
	local root = rootOf(model)
	if root then
		fireNear(root.Position, Cfg.Death.AudienceRange, {
			kind = "Enrage",
			model = model,
			name = nameOf(model, "The boss"),
			color = E.Color,
			pause = E.PauseSeconds,
		})
	end
	print(`[BossFight] {nameOf(model, "boss")} enraged`)
end

-- Asta 4.12 (PR 237): a boss that ran home after its leash is back at full health; it calms down
-- too (undoes enrage()'s speed and damage), so the next fight starts fresh.
local function calm(state: BossState)
	if not state.enraged then
		return
	end
	local model = state.model
	local E = Cfg.Enrage
	state.enraged = false
	state.nextCataclysm = math.huge
	model:SetAttribute(Cfg.EnragedAttribute, nil)
	local speed = model:GetAttribute("SpeedScale")
	if type(speed) == "number" and E.SpeedScale ~= 0 then
		model:SetAttribute("SpeedScale", speed / E.SpeedScale)
	end
	local damage = model:GetAttribute("EliteDamageScale")
	if type(damage) == "number" and E.DamageScale ~= 0 then
		model:SetAttribute("EliteDamageScale", damage / E.DamageScale)
	end
	print(`[BossFight] {nameOf(model, "boss")} calmed (back home at full health)`)
end

local function updateBoss(state: BossState, now: number)
	local model = state.model
	local root = rootOf(model)
	if not root then
		return
	end
	if not state.introDone then
		if #playersNear(root.Position, Cfg.Intro.Range) == 0 then
			return
		end
		state.introDone = true
		CreatureService.pause(model, Cfg.Intro.PauseSeconds)
		roar(model)
		fireNear(root.Position, Cfg.Intro.AudienceRange, {
			kind = "Intro",
			model = model,
			name = nameOf(model, "The boss"),
			color = bossColor(model),
			world = model:GetAttribute("WorldBoss") == true,
		})
		return
	end
	local combatant = HealthService.get(model)
	if not state.enraged and combatant and combatant.health <= combatant.maxHealth * Cfg.Enrage.AtFraction then
		enrage(state)
		return
	end
	local C = Cfg.Cataclysm
	if state.enraged and now >= state.nextCataclysm and idle(model) then
		if #playersNear(root.Position, C.Radius + 4) == 0 then
			state.nextCataclysm = now + 1 -- nobody to hit: look again soon
			return
		end
		state.nextCataclysm = now + C.Cooldown
		groundSlam(model, C.Radius, C.TellSeconds, C.Damage, C.ActionId, Cfg.Enrage.Color, true)
	end
end

-- ── leaders ────────────────────────────────────────────────────────────

local function tierColor(model: Model): Color3
	local c = model:GetAttribute("TierColor")
	return if typeof(c) == "Color3" then c else Color3.fromRGB(255, 200, 80)
end

local function updateLeader(state: LeaderState, now: number)
	local model = state.model
	local root = rootOf(model)
	if not root or not CreatureService.hasTarget(model) then
		return
	end
	if not state.cried then
		if #playersNear(root.Position, Cfg.WarCry.Range) == 0 then
			return
		end
		state.cried = true
		state.nextSlam = now + Cfg.WarCry.PauseSeconds + Cfg.LeaderSlam.FirstDelaySeconds
		CreatureService.pause(model, Cfg.WarCry.PauseSeconds)
		roar(model)
		fireNear(root.Position, Cfg.WarCry.AudienceRange, {
			kind = "WarCry",
			model = model,
			name = nameOf(model, "Pack Leader"),
			color = tierColor(model),
		})
		return
	end
	local S = Cfg.LeaderSlam
	if now >= state.nextSlam and idle(model) and #playersNear(root.Position, S.TriggerRange) > 0 then
		state.nextSlam = now + S.Cooldown
		groundSlam(model, S.Radius, S.TellSeconds, S.Damage, S.ActionId, tierColor(model), false)
	end
end

-- ── tick ───────────────────────────────────────────────────────────────

local function tick()
	local now = os.clock()
	local folder = workspace:FindFirstChild("Creatures")
	if folder then
		for _, model in folder:GetChildren() do
			if not model:IsA("Model") or bosses[model] or leaders[model] then
				continue
			end
			if model:GetAttribute("WildBoss") == true and isAlive(model) then
				local D = Cfg.Death
				model:SetAttribute("DeathSeconds", D.BossDeathSeconds)
				model:SetAttribute("CorpseFadeDelay", D.BossCorpseFadeDelay)
				model:SetAttribute("CorpseSeconds", D.BossCorpseSeconds)
				bosses[model] = { model = model, introDone = false, enraged = false, nextCataclysm = math.huge }
			elseif model:GetAttribute("PackLeader") == true and isAlive(model) then
				model:SetAttribute("DeathSeconds", Cfg.Death.LeaderDeathSeconds)
				model:SetAttribute("CorpseFadeDelay", Cfg.Death.LeaderDeathSeconds)
				leaders[model] = { model = model, cried = false, nextSlam = 0 }
			end
		end
	end
	if CreatureService.isFrozen() then
		return
	end
	for model, state in bosses do
		if not isAlive(model) then
			bosses[model] = nil
		else
			updateBoss(state, now)
		end
	end
	for model, state in leaders do
		if not isAlive(model) then
			leaders[model] = nil
		else
			updateLeader(state, now)
		end
	end
end

local function onDied(target: HealthService.Combatant, _info: HealthService.DamageInfo?)
	local model = target.model
	if target.team ~= "Creatures" then
		return
	end
	-- its circles go with it (Asta 2.12: a cut-short Cataclysm left "MOVE!" over VICTORY)
	local tells = liveTells[model]
	if tells then
		liveTells[model] = nil
		for tell in tells do
			tell:Destroy()
		end
	end
	local root = rootOf(model)
	local at = if root then root.Position else model:GetPivot().Position
	if model:GetAttribute("WildBoss") == true then
		bosses[model] = nil
		fireNear(at, Cfg.Death.AudienceRange, {
			kind = "Death",
			model = model,
			at = at,
			name = nameOf(model, "The boss"),
			color = bossColor(model),
		})
	elseif model:GetAttribute("PackLeader") == true then
		leaders[model] = nil
		fireNear(at, Cfg.Death.LeaderAudienceRange, {
			kind = "LeaderDeath",
			model = model,
			at = at,
			color = tierColor(model),
		})
	end
end

-- Studio only (Asta's retest): workspace attribute Test_BossFight =
--   "leaders"   -> prints every living pack leader (name, tier, position) and outlines them gold
--   "killleader" -> kills the living pack leader nearest to the first player (its death burst)
--   "hurtleader" -> drops that leader to 40% health (keeps it fighting: watch its slams)
local function testHooks()
	if not game:GetService("RunService"):IsStudio() then
		return
	end
	local function nearestLeader(): Model?
		local player = Players:GetPlayers()[1]
		local root = player and rootOf(player.Character)
		local best: Model?, bestDistance = nil, math.huge
		for model in leaders do
			local r = rootOf(model)
			if r and isAlive(model) then
				local d = if root then (r.Position - root.Position).Magnitude else 0
				if d < bestDistance then
					best, bestDistance = model, d
				end
			end
		end
		return best
	end
	workspace:GetAttributeChangedSignal("Test_BossFight"):Connect(function()
		local value = workspace:GetAttribute("Test_BossFight")
		if type(value) ~= "string" then
			return
		end
		workspace:SetAttribute("Test_BossFight", nil)
		if value == "leaders" then
			for model in leaders do
				local r = rootOf(model)
				print(`[BossFight] leader {nameOf(model, "?")} at {if r then tostring(r.Position) else "?"}`)
				if not model:FindFirstChild("TestOutline") then
					local h = Instance.new("Highlight")
					h.Name = "TestOutline"
					h.FillTransparency = 1
					h.OutlineColor = Color3.fromRGB(255, 210, 60)
					h.Parent = model
				end
			end
			return
		end
		local leader = nearestLeader()
		if not leader then
			print("[BossFight] no living pack leader (wake a camp first)")
			return
		end
		local combatant = HealthService.get(leader)
		if value == "killleader" then
			print(`[BossFight] killing {nameOf(leader, "?")}`)
			HealthService.kill(leader)
		elseif value == "hurtleader" and combatant then
			HealthService.setHealth(leader, combatant.maxHealth * 0.4)
		end
	end)
end

-- Call after CreatureService, WildEliteService and WildPackService.
function BossFightService.start()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "BossFightFx"
	fxFolder.Parent = workspace
	HealthService.onDied(onDied)
	CreatureService.onReturnedHome(function(model: Model)
		local state = bosses[model]
		if state then
			calm(state)
		end
	end)
	testHooks()
	task.spawn(function()
		while true do
			task.wait(Cfg.TickSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`BossFightService: tick failed: {err}`)
			end
		end
	end)
end

return BossFightService

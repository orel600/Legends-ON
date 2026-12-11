--!strict
-- Combat sound effects, client only. Listens to the server's existing CombatEvents and plays a 3D
-- sound at the attacker (or the hit point). Never sends anything to the server.
-- Each event's candidate ids are preloaded in order; the first that loads is used, none = silent.
-- Per-event cooldown, a cap on live sounds, a random pitch per play. Data: Shared.Config.SoundConfig.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)
local HeroPose = require(script.Parent.HeroPose)
local WarriorFX = require(script.Parent.VFX.WarriorFX)
local TankFX = require(script.Parent.VFX.TankFX)
local AssassinFX = require(script.Parent.VFX.AssassinFX)
local ArcherFX = require(script.Parent.VFX.ArcherFX)
local MageFX = require(script.Parent.VFX.MageFX)
local MageInferno = require(script.Parent.VFX.MageInferno)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)

local SoundFX = {}

local group: SoundGroup
local templates: { [string]: Sound } = {} -- event -> a loaded template (missing = not ready / silent)
local variants: { [string]: { Sound } } = {} -- event -> our own extra takes that loaded (SoundDef.Variants)
local lastVariant: { [string]: Sound } = {} -- event -> the take played last (never twice in a row)
local maxDurations: { [string]: number } = {} -- event -> cut-off for the id that loaded
local lastPlayed: { [string]: number } = {}
local live = 0

type Flight = { origin: Vector3, velocity: Vector3, started: number, lifetime: number, sounded: boolean }
local arrows: { [number]: Flight } = {}

local function makeSound(event: string, id: number): Sound
	local def = SoundConfig.Events[event]
	local sound = Instance.new("Sound")
	sound.Name = event
	sound.SoundId = `rbxassetid://{id}`
	local override = def.Overrides and def.Overrides[id]
	local custom = if def.Custom then CustomAudioIds.get(def.Custom) else nil
	sound.Volume = if custom == id
		then def.CustomVolume or def.Volume
		elseif override and override.Volume then override.Volume
		else def.Volume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = SoundConfig.RollOffMinDistance
	sound.RollOffMaxDistance = def.RollOffMaxDistance
	sound.SoundGroup = group
	return sound
end

-- Try the candidates in order; keep the first that loads. Failures stay quiet.
local function resolve(event: string)
	local def0 = SoundConfig.Events[event]
	local candidates = table.clone(def0.Ids)
	local custom = if def0.Custom then CustomAudioIds.get(def0.Custom) else nil
	if custom then
		table.insert(candidates, 1, custom) -- our own file first; the library ids stay the fallback
	end
	for index, id in candidates do
		local sound = makeSound(event, id)
		local loaded = false
		pcall(function()
			ContentProvider:PreloadAsync({ sound }, function(_, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Success then
					loaded = true
				end
			end)
		end)
		if loaded and index < #candidates then
			-- PreloadAsync can say Success for a sound Roblox then refuses (403: an upload the game
			-- may not use - Asta 3, v126 arrow hit went silent). Trust it only once it really loaded.
			sound.Parent = group
			local deadline = os.clock() + SoundConfig.LoadTimeout
			while not (sound.IsLoaded and sound.TimeLength > 0) and os.clock() < deadline do
				task.wait(0.1)
			end
			loaded = sound.IsLoaded and sound.TimeLength > 0 -- (the last candidate keeps the old rule:
			-- a slow phone never loses its only sound)
		end
		if loaded then
			local def = SoundConfig.Events[event]
			local override = def.Overrides and def.Overrides[id]
			local maxDuration = if override and override.MaxDuration then override.MaxDuration else def.MaxDuration
			if maxDuration then
				maxDurations[event] = maxDuration
			end
			if id == custom then
				sound:SetAttribute("Custom", true)
			end
			sound.Parent = group
			templates[event] = sound
			return
		end
		sound:Destroy()
	end
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

-- Load our extra takes of an event (SoundDef.Variants). Only takes that REALLY load join the pool
-- (a 403 upload reports Success to PreloadAsync but never loads - v126 arrow).
local function resolveVariants(event: string)
	local def = SoundConfig.Events[event]
	for _, take in def.Variants or {} do
		local id = CustomAudioIds.get(take.Name)
		if not id then
			continue
		end
		local sound = makeSound(event, id)
		sound.Volume = take.Volume or def.CustomVolume or def.Volume
		sound:SetAttribute("Custom", true)
		sound.Parent = group
		pcall(function()
			ContentProvider:PreloadAsync({ sound })
		end)
		local deadline = os.clock() + SoundConfig.LoadTimeout
		while not (sound.IsLoaded and sound.TimeLength > 0) and os.clock() < deadline do
			task.wait(0.1)
		end
		if sound.IsLoaded and sound.TimeLength > 0 then
			local list = variants[event] or {}
			table.insert(list, sound)
			variants[event] = list
		else
			sound:Destroy()
		end
	end
end

-- The take to play: one of our own takes (the main custom file + variants), never the same one twice
-- in a row; the library placeholder only when none of ours loaded.
local function pickTemplate(event: string): Sound?
	local template = templates[event]
	local extra = variants[event]
	if not extra or #extra == 0 then
		return template
	end
	local pool = table.clone(extra)
	if template and template:GetAttribute("Custom") then
		table.insert(pool, template)
	end
	if #pool > 1 then
		local index = table.find(pool, lastVariant[event])
		if index then
			table.remove(pool, index)
		end
	end
	local pick = pool[math.random(#pool)]
	lastVariant[event] = pick
	return pick
end

-- `at`: a part (the sound follows it) or a world position.
local function play(event: string, at: BasePart | Vector3)
	local def = SoundConfig.Events[event]
	if not (templates[event] or variants[event]) or not def or live >= SoundConfig.MaxSimultaneous then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[event] or -math.huge) < def.Cooldown then
		return
	end
	-- Pick only once it WILL play (Asta 3, 3.12: picks skipped by the cooldown burned the rotation
	-- and the tank heard the same take five times in a row).
	local template = pickTemplate(event)
	if not template then
		return
	end
	lastPlayed[event] = now

	local sound = template:Clone()
	local range = if sound:GetAttribute("Custom") and def.CustomPitch then def.CustomPitch else def.PlaybackSpeed
	sound.PlaybackSpeed = range[1] + math.random() * (range[2] - range[1])
	local holder: Instance
	if typeof(at) == "Vector3" then
		local attachment = Instance.new("Attachment")
		attachment.Name = "SoundFXPoint"
		attachment.WorldPosition = at
		attachment.Parent = workspace.Terrain
		holder = attachment
		sound.Parent = attachment
	else
		holder = sound
		sound.Parent = at
	end
	live += 1
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		live -= 1
		holder:Destroy()
	end
	sound.Ended:Once(finish)
	local length = math.max(sound.TimeLength / sound.PlaybackSpeed, 0)
	local maxDuration = maxDurations[event] or def.MaxDuration -- (variant-only events: no template set it)
	if maxDuration and (length == 0 or length > maxDuration) then
		-- Too long: fade out and stop at MaxDuration.
		local fade = def.FadeOut or 0.25
		task.delay(math.max(maxDuration - fade, 0), function()
			if not done then
				TweenService:Create(sound, TweenInfo.new(fade), { Volume = 0 }):Play()
			end
		end)
		task.delay(maxDuration, finish)
	else
		-- Safety net: a sound that never ends (removed part, failed play) is still cleaned up.
		task.delay(length + 1, finish)
	end
	sound:Play()
end

local function ruleFor(actionId: string): SoundConfig.ActionRule?
	for _, rule in SoundConfig.ActionRules do
		if string.match(actionId, rule.Pattern) then
			return rule
		end
	end
	return nil
end

local function onAttack(payload: { [string]: any })
	local attacker, actionId = payload.attacker, payload.actionId
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") or type(actionId) ~= "string" then
		return
	end
	if WarriorFX.owns(attacker, actionId) then
		return -- WarriorFX plays this swing
	end
	if TankFX.owns(attacker, actionId) then
		return -- TankFX plays this move's clip
	end
	if AssassinFX.owns(attacker, actionId) then
		return -- AssassinFX plays the sample's own sound
	end
	if ArcherFX.owns(attacker, actionId) then
		return -- ArcherFX plays this move's picked sounds
	end
	if MageFX.ownsSound(attacker, actionId) or MageInferno.owns(attacker, actionId) then
		return -- MageFX plays this move's picked sounds
	end
	local rule = ruleFor(actionId)
	local action = Actions.get(actionId)
	if not rule or rule.Sound == "" or not action then
		return
	end
	local event = if rule.FinisherSound and action.ComboNext == nil then rule.FinisherSound else rule.Sound
	local function fire()
		local root = rootOf(attacker)
		if root and attacker.Parent then
			play(event, root)
		end
	end
	if rule.AtStrike and action.Windup > 0 then
		task.delay(action.Windup, fire)
	else
		fire()
	end
end

local function projectileSound(actionId: unknown): string?
	if type(actionId) ~= "string" then
		return nil
	end
	for _, rule in SoundConfig.ProjectileRules do
		if string.match(actionId, rule.Pattern) then
			return rule.Sound
		end
	end
	return nil
end

local function onProjectile(payload: { [string]: any })
	if ArcherFX.ownsProjectile(payload) then
		return -- ArcherFX plays the picked release sound
	end
	local event = projectileSound(payload.actionId)
	local origin, direction, speed = payload.origin, payload.direction, payload.speed
	if not event or typeof(origin) ~= "Vector3" then
		return
	end
	play(event, origin)
	if
		event == "ArrowRelease"
		and type(payload.id) == "number"
		and typeof(direction) == "Vector3"
		and type(speed) == "number"
		and type(payload.lifetime) == "number"
	then
		arrows[payload.id] = {
			origin = origin,
			velocity = direction.Unit * speed,
			started = os.clock(),
			lifetime = payload.lifetime,
			sounded = false,
		}
		local id = payload.id
		task.delay(payload.lifetime + 1, function()
			arrows[id] = nil -- ran out of range: the server sends no end
		end)
	end
end

local function arrowPoint(flight: Flight): Vector3
	local t = math.clamp(os.clock() - flight.started, 0, flight.lifetime)
	return flight.origin + flight.velocity * t
end

local function onProjectileEnd(payload: { [string]: any })
	local flight = if type(payload.id) == "number" then arrows[payload.id] else nil
	if not flight then
		return
	end
	arrows[payload.id] = nil
	if not flight.sounded then -- stopped on a wall / the floor: its hit sound was not played yet
		play("ArrowHit", arrowPoint(flight))
	end
end

-- A damage hit: an archer arrow at that spot owns it (ArrowHit, once per arrow); otherwise the
-- generic HitConfirm. The server's Hit arrives before the arrow's ProjectileEnd.
local function onHit(position: Vector3, actionId: string?, lingering: boolean)
	local radius = SoundConfig.ArrowHitMatchRadius
	for _, flight in arrows do
		if (arrowPoint(flight) - position).Magnitude <= radius then
			if not flight.sounded then
				flight.sounded = true
				play("ArrowHit", position)
			end
			return
		end
	end
	if actionId and not lingering then
		for _, rule in SoundConfig.HitRules do
			if string.match(actionId, rule.Pattern) and templates[rule.Sound] then
				play(rule.Sound, position)
				return
			end
		end
	end
	play("HitConfirm", position)
end

-- The hit monster's pain voice, the third layer of a hit (SoundConfig.MonsterVoice). Players, NPCs
-- and anything without a "Creature" attribute stay quiet.
local voiceLast: { [Model]: number } = {}
local function monsterVoice(target: Model, lingering: boolean)
	if lingering then
		return
	end
	local typeId = target:GetAttribute("Creature")
	if type(typeId) ~= "string" then
		return
	end
	local rules = SoundConfig.MonsterVoice
	if rules.Silent[typeId] then
		return
	end
	local look = target:GetAttribute(ZoneMonsterConfig.MonsterAttribute)
	local event = (if type(look) == "string" then rules.ByLook[look] else nil) or rules.ByType[typeId] or rules.Default
	local now = os.clock()
	local last = voiceLast[target]
	if last and now - last < rules.PerMonsterCooldown then
		return
	end
	if last and now - last < rules.QuietReset and math.random() > rules.Chance then
		return
	end
	local root = rootOf(target)
	if not root then
		return
	end
	if not last then
		target.Destroying:Once(function()
			voiceLast[target] = nil
		end)
	end
	voiceLast[target] = now
	play(event, root)
end

function SoundFX.start()
	group = Instance.new("SoundGroup")
	group.Name = "CombatSFX"
	group.Volume = SoundConfig.MasterVolume
	local squeeze = SoundConfig.Compressor
	local compressor = Instance.new("CompressorSoundEffect")
	compressor.Threshold = squeeze.Threshold
	compressor.Ratio = squeeze.Ratio
	compressor.Attack = squeeze.Attack
	compressor.Release = squeeze.Release
	compressor.GainMakeup = squeeze.GainMakeup
	compressor.Parent = group
	group.Parent = SoundService
	for event in SoundConfig.Events do
		task.spawn(resolve, event)
		task.spawn(resolveVariants, event)
	end

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" then
			return
		end
		if kind == "AttackStarted" then
			onAttack(payload)
		elseif kind == "Projectile" then
			onProjectile(payload)
		elseif kind == "ProjectileEnd" then
			onProjectileEnd(payload)
		elseif kind == "Hit" then
			local target = payload.target
			if typeof(target) == "Instance" and target:IsA("Model") then
				-- The voice layers on top of WHOEVER plays the impact (class FX or the rules below).
				local model = target :: Model
				local lingering = payload.lingering == true
				HeroPose.atImpact(payload, function()
					monsterVoice(model, lingering)
				end)
			end
			if
				WarriorFX.ownsHit(payload)
				or TankFX.ownsHit(payload)
				or AssassinFX.ownsHit(payload)
				or ArcherFX.ownsHit(payload)
				or MageFX.ownsSound(payload.attacker, payload.actionId)
				or MageInferno.owns(payload.attacker, payload.actionId)
			then
				return -- WarriorFX / TankFX / AssassinFX / ArcherFX / MageFX play this impact
			end
			if typeof(target) == "Instance" and target:IsA("Model") then
				local root = rootOf(target)
				if root then
					local actionId = if type(payload.actionId) == "string" then payload.actionId else nil
					HeroPose.atImpact(payload, function() -- with the blade (HeroPose.ImpactAt)
						onHit(root.Position, actionId, payload.lingering == true)
					end)
				end
			end
		end
	end)
end

return SoundFX

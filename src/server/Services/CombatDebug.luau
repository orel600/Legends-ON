--!strict
-- Studio-only test commands, typed in chat: "/dbg <command> [args]". See CombatConfig.Debug.
-- Does nothing on live servers, whatever the config says. Commands act on the sender, or on NPCs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local SelectChoices = require(ReplicatedStorage.Shared.SelectChoices)
local TankKitConfig = require(ReplicatedStorage.Shared.Config.TankKitConfig)
local ActionState = require(script.Parent.ActionState)
local AttackService = require(script.Parent.AttackService)
local DownedService = require(script.Parent.DownedService)
local GuardService = require(script.Parent.GuardService)
local HealthService = require(script.Parent.HealthService)
local HitQuery = require(script.Parent.HitQuery)
local KitService = require(script.Parent.KitService)
local MovementService = require(script.Parent.MovementService)
local NpcService = require(script.Parent.NpcService)
local Perf = require(script.Parent.Perf)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local ClassSkillService = require(script.Parent.ClassSkillService)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WaveDirector = require(script.Parent.WaveDirector)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local GearService = require(script.Parent.GearService)
local CritService = require(script.Parent.CritService)
local PlayerData = require(script.Parent.PlayerData)

local Debug = CombatConfig.Debug
local DEBUG_WILD_ROOM = 999 -- /dbg wild: a leash region round you (wild ids are FirstRoomId and up)
local TANK_OPTIONS: { [string]: { string } } = TankKitConfig.Options :: any

local CombatDebug = {}

local godPlayers: { [Player]: boolean } = {} -- /dbg god survives a new character

local loopGeneration = 0 -- bumping it stops every running dummy loop

-- "/dbg pathlog <word>": the word as "off", "all" or a real creature type id, whatever its
-- case (QUINN typed "w10" and it watched nothing, silently). nil + a reason = no such type.
local function creatureFilter(word: string): (string?, string?)
	local lower = string.lower(word)
	if lower == "off" or lower == "all" then
		return lower, nil
	end
	for typeId in WaveConfig.CreatureTypes :: { [string]: any } do
		if string.lower(typeId) == lower then
			return typeId, nil
		end
	end
	return nil, `no creature type is called "{word}"`
end

local function finite(text: string?): number?
	local value = if text then tonumber(text) else nil
	if value and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

local function getRoot(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

local function groundBelow(position: Vector3, ignore: Instance): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore }
	local result = workspace:Raycast(position + Vector3.yAxis * 5, Vector3.yAxis * -50, params)
	return if result then result.Position else position
end

local function nearestNpc(position: Vector3): Model?
	local best: Model? = nil
	local bestDistance = math.huge
	for _, model in NpcService.getAll() do
		local distance = (model:GetPivot().Position - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = model, distance
		end
	end
	return best
end

-- Turns the NPC to face the character, then has it use the action on them.
local function npcUse(npc: Model, character: Model, actionId: string)
	local npcRoot, targetRoot = getRoot(npc), getRoot(character)
	if not npcRoot or not targetRoot then
		return
	end
	local flat = Vector3.new(targetRoot.Position.X - npcRoot.Position.X, 0, targetRoot.Position.Z - npcRoot.Position.Z)
	if flat.Magnitude > 0.01 and ActionState.get(npc) == "Idle" then
		local pivot = npc:GetPivot()
		npc:PivotTo(CFrame.lookAt(pivot.Position, pivot.Position + flat))
	end
	local aim = (targetRoot.Position - npcRoot.Position).Unit
	local reason = AttackService.tryStartAction(npc, actionId, aim, character, 1)
	if reason then
		print(`[Debug] {npc.Name} could not use {actionId}: {reason}`)
	end
end

-- Case-insensitive match of a tank pick name ("chainlength" -> "ChainLength"), or nil.
local function findPick(text: string?): string?
	if not text then
		return nil
	end
	for pick in TANK_OPTIONS do
		if string.lower(pick) == string.lower(text) then
			return pick
		end
	end
	return nil
end

-- Case-insensitive match of an allowed value for a pick, or nil.
local function findOption(pick: string, text: string?): string?
	if not text then
		return nil
	end
	for _, option in TANK_OPTIONS[pick] do
		if string.lower(option) == string.lower(text) then
			return option
		end
	end
	return nil
end

-- A non-tank kit name from text ("warrior" -> "Warrior"), or nil. The tank keeps its own syntax.
local function otherKitName(text: string?): string?
	if not text then
		return nil
	end
	for _, name in { "Warrior", "Archer", "Mage", "Assassin" } do
		if string.lower(name) == string.lower(text) and Kits.optionsFor(name) ~= nil then
			return name
		end
	end
	return nil
end

local function run(player: Player, text: string)
	local args = string.split(text, " ")
	local command = string.lower(args[2] or "")
	local character = player.Character
	local root = if character then getRoot(character) else nil
	if not character or not root then
		warn("[Debug] no character")
		return
	end

	if command == "dummy" then
		local front = root.Position + root.CFrame.LookVector * Debug.DummySpawnDistance
		local look = root.CFrame.LookVector
		local yaw = math.deg(math.atan2(look.X, look.Z)) + 180 -- face the player
		NpcService.spawn(Debug.DummyType, groundBelow(front, character), NpcService.getFolder(), yaw)
		print(`[Debug] {player.Name}: spawned {Debug.DummyType}`)
	elseif command == "hp" then
		local value = finite(args[3])
		if value then
			HealthService.setHealth(character, value)
			print(`[Debug] {player.Name}: hp {value}`)
		end
	elseif command == "dummyhp" then
		local value = finite(args[3])
		if value then
			for _, model in NpcService.getAll() do
				HealthService.setHealth(model, value)
			end
			print(`[Debug] {player.Name}: all NPC hp {value}`)
		end
	elseif command == "god" then
		local combatant = HealthService.get(character)
		if combatant then
			HealthService.setInvulnerable(character, not combatant.invulnerable)
			-- Remembered per player: a new character (respawn, a won run, kit change) keeps it.
			if combatant.invulnerable then
				godPlayers[player] = true
			else
				godPlayers[player] = nil
			end
			print(`[Debug] {player.Name}: god mode {combatant.invulnerable}`)
		end
	elseif command == "tp" then
		local x, y, z = finite(args[3]), finite(args[4]), finite(args[5])
		if x and y and z then
			MovementService.exempt(character, CombatConfig.Movement.ExemptGraceSeconds)
			character:PivotTo(CFrame.new(x, y, z))
			print(`[Debug] {player.Name}: teleported to {x} {y} {z}`)
		end
	elseif command == "stun" then
		local seconds = finite(args[3])
		if seconds then
			ActionState.stun(character, math.clamp(seconds, 0, Debug.MaxStunSeconds))
			print(`[Debug] {player.Name}: stunned {seconds}s`)
		end
	elseif command == "revive" then
		print(`[Debug] {player.Name}: revive {DownedService.reviveNow(character)}`)
	elseif command == "dummyguard" then
		for _, model in NpcService.getAll() do
			if GuardService.isGuarding(model) then
				GuardService.stopGuard(model)
			else
				GuardService.startGuard(model, nil)
			end
		end
		print(`[Debug] {player.Name}: toggled NPC guard`)
	elseif command == "dummyattack" then
		local actionId = args[3] or ""
		local npc = nearestNpc(root.Position)
		if npc and Actions.get(actionId) then
			npcUse(npc, character, actionId)
		else
			warn("[Debug] usage: /dbg dummyattack <ActionId> (needs an NPC)")
		end
	elseif command == "dummyloop" then
		local actionId = args[3] or ""
		local interval = finite(args[4])
		local npc = nearestNpc(root.Position)
		if npc and Actions.get(actionId) and interval then
			interval = math.max(interval, Debug.MinLoopSeconds)
			local generation = loopGeneration
			task.spawn(function()
				while generation == loopGeneration and npc.Parent and character.Parent do
					npcUse(npc, character, actionId)
					task.wait(interval)
				end
			end)
			print(`[Debug] {npc.Name} uses {actionId} on {player.Name} every {interval}s (/dbg dummystop)`)
		else
			warn("[Debug] usage: /dbg dummyloop <ActionId> <seconds> (needs an NPC)")
		end
	elseif command == "ping" then
		local ms = finite(args[3])
		if string.lower(args[3] or "") == "off" then
			GuardService.setFakePing(player, nil)
			print(`[Debug] {player.Name}: fake ping off`)
		elseif ms then
			ms = math.clamp(ms, 0, Debug.MaxFakePingMs)
			GuardService.setFakePing(player, ms / 1000)
			print(`[Debug] {player.Name}: fake ping {ms} ms (guard rewind = min(ping, cap))`)
		end
	elseif command == "stage" then
		local action = string.lower(args[3] or "")
		if action == "start" then
			local stage = finite(args[4]) -- optional: /dbg stage start 2
			print(`[Debug] stage start: {WaveDirector.startRun(if stage then math.floor(stage) else nil)}`)
		elseif action == "stop" then
			WaveDirector.stopRun()
		else
			warn("[Debug] usage: /dbg stage start [stage]|stop")
		end
	elseif command == "wave" then
		local n = finite(args[3])
		if n then
			WaveDirector.skipTo(math.floor(n))
			print(`[Debug] skipping to wave {math.floor(n)} (needs a running stage)`)
		end
	elseif command == "killall" then
		CreatureService.clearAll()
		print("[Debug] all arena creatures removed")
	elseif command == "movelog" then
		local on = string.lower(args[3] or "on") ~= "off"
		MovementService.setLogCuts(on)
		print(`[Debug] move-cut log: {if on then "on" else "off"}`)
	elseif command == "pathlog" then
		local which, problem = creatureFilter(args[3] or "W10")
		if which then
			print(`[Debug] path timing log: watching {CreatureService.setPathLog(which)}`)
		else
			warn(`[Debug] pathlog: {problem}; nothing changed`)
		end
	elseif command == "perf" then
		local on = string.lower(args[3] or "on") ~= "off"
		Perf.setEnabled(on)
		print(`[Debug] perf report: {if on then "on" else "off"}`)
	elseif command == "players" then
		local n = finite(args[3])
		local count = if n then math.clamp(math.floor(n), 1, 8) else nil
		WaveDirector.setPlayerCountOverride(count)
		print(`[Debug] wave player count: {if count then count else "real"} (from the next wave start)`)
	elseif command == "freeze" then
		WaveDirector.setFrozen(not WaveDirector.isFrozen())
		print(`[Debug] director + creatures frozen: {WaveDirector.isFrozen()}`)
	elseif command == "spawn" then
		local typeId = string.upper(args[3] or "")
		if typeId == "W5HALF" then
			typeId = "W5Half"
		end
		local count = math.clamp(math.floor(finite(args[4]) or 1), 1, 20)
		if WaveConfig.CreatureTypes[typeId] then
			print(`[Debug] spawned {WaveDirector.forceSpawn(typeId, count)} x {typeId}`)
		else
			warn("[Debug] usage: /dbg spawn <W1..W19|W5Half> [count]")
		end
	elseif command == "room" then
		local n = finite(args[3])
		if n and n >= 1 and n <= ArenaService.ROOM_COUNT then
			MovementService.exempt(character, CombatConfig.Movement.ExemptGraceSeconds)
			character:PivotTo(ArenaService.playerStart(math.floor(n)))
			print(`[Debug] {player.Name}: teleported to room {math.floor(n)}`)
		end
	elseif command == "models" then
		local value = string.lower(args[3] or "")
		if value ~= "on" and value ~= "off" then
			warn("[Debug] usage: /dbg models on|off")
			return
		end
		ReplicatedStorage:SetAttribute("ModelsEnabled", value == "on")
		CreatureService.refreshModels()
		for _, other in Players:GetPlayers() do
			task.spawn(function()
				other:LoadCharacterAsync() -- characters get (or lose) their real model on respawn
			end)
		end
		print(`[Debug] real models {value} (players respawning)`)
	elseif command == "shapes" then
		local value = string.lower(args[3] or "")
		HitQuery.setShowShapes(
			if value == "on" then true elseif value == "off" then false else not HitQuery.isShowingShapes()
		)
		print(`[Debug] hit-shape overlay: {HitQuery.isShowingShapes()}`)
	elseif command == "run" and string.lower(args[3] or "") == "pullall" then
		local value = string.lower(args[4] or "")
		if value == "true" or value == "false" then
			ReplicatedStorage:SetAttribute("Run_PullAllPlayersIntoRun", value == "true")
			print(`[Debug] PullAllPlayersIntoRun = {value} (applies to the next run)`)
		else
			warn("[Debug] usage: /dbg run pullall true|false")
		end
	elseif command == "select" then
		local pickText = string.lower(args[3] or "")
		if pickText == "show" or pickText == "" then
			local c = SelectChoices.get()
			print(
				`[Debug] select picks: WhenChoose={c.WhenChoose} Duplicates={c.Duplicates}`
					.. ` WhereSwitch={c.WhereSwitch} Remember={c.Remember}`
			)
			return
		end
		local pick: string? = nil
		for name in SelectChoices.Options do
			if string.lower(name) == pickText then
				pick = name
			end
		end
		if not pick then
			warn("[Debug] usage: /dbg select show | /dbg select <WhenChoose|Duplicates|WhereSwitch|Remember> <value>")
			return
		end
		local options = SelectChoices.Options[pick]
		local value: string? = nil
		for _, option in options do
			if string.lower(option) == string.lower(args[4] or "") then
				value = option
			end
		end
		if not value then
			warn(`[Debug] {pick} must be one of: {table.concat(options, ", ")}`)
			return
		end
		-- Replicates; server and clients read it through SelectChoices (Studio only).
		ReplicatedStorage:SetAttribute(SelectChoices.AttributePrefix .. pick, value)
		print(`[Debug] select {pick} = {value}`)
	elseif command == "kit" and otherKitName(args[3]) ~= nil and args[4] ~= nil then
		-- "/dbg kit <warrior|archer|...> show" | "/dbg kit <kit> <Pick> <value>" (the tank keeps "/dbg kit <Pick>")
		local kitName = otherKitName(args[3]) :: string
		local options = Kits.optionsFor(kitName) :: { [string]: { string } }
		if string.lower(args[4]) == "show" then
			local c = Kits.choicesFor(kitName)
			local parts = {}
			for pickName in options do
				table.insert(parts, `{pickName}={c[pickName]}`)
			end
			table.sort(parts)
			print(`[Debug] {kitName} picks: {table.concat(parts, " ")}`)
			return
		end
		local pick: string? = nil
		for name in options do
			if string.lower(name) == string.lower(args[4]) then
				pick = name
			end
		end
		if not pick then
			local names = {}
			for name in options do
				table.insert(names, name)
			end
			warn(`[Debug] usage: /dbg kit {string.lower(kitName)} show | <{table.concat(names, "|")}> <value>`)
			return
		end
		local value: string? = nil
		for _, option in options[pick] do
			if string.lower(option) == string.lower(args[5] or "") then
				value = option
			end
		end
		if not value then
			warn(`[Debug] {pick} must be one of: {table.concat(options[pick], ", ")}`)
			return
		end
		ReplicatedStorage:SetAttribute((Kits.attributePrefixFor(kitName) :: string) .. pick, value)
		Kits.rebuild()
		KitService.respawnAll(kitName)
		print(`[Debug] {kitName} {pick} = {value} ({kitName} players respawning)`)
	elseif command == "lag" then
		local value = string.lower(args[3] or "")
		local ms = finite(args[3])
		if value == "off" or ms == 0 then
			player:SetAttribute("FakeLagMs", nil)
			print(`[Debug] {player.Name}: fake lag off`)
		elseif ms and ms > 0 then
			ms = math.min(ms, Debug.MaxFakePingMs)
			player:SetAttribute("FakeLagMs", ms)
			print(`[Debug] {player.Name}: action requests delayed {ms} ms (Studio only)`)
		else
			warn("[Debug] usage: /dbg lag <ms> | lag off")
		end
	elseif command == "kit" and string.lower(args[3] or "") == "show" then
		local choices = Kits.tankChoices()
		print(
			`[Debug] tank picks: ChainLength={choices.ChainLength} Combo={choices.Combo}`
				.. ` EarthBreaker={choices.EarthBreaker} HookMode={choices.HookMode} Guard={choices.Guard}`
		)
	elseif command == "kit" and findPick(args[3]) then
		local pick = findPick(args[3]) :: string
		local value = findOption(pick, args[4])
		if not value then
			warn(`[Debug] {pick} must be one of: {table.concat(TANK_OPTIONS[pick], ", ")}`)
			return
		end
		-- The attribute replicates; server and clients rebuild the tank kit from it (Studio only).
		ReplicatedStorage:SetAttribute(Kits.ChoiceAttributePrefix .. pick, value)
		Kits.rebuild()
		KitService.respawnAll("Tank")
		print(`[Debug] tank {pick} = {value} (tank players respawning)`)
	elseif command == "kit" then
		local name = args[3] or ""
		local kitName = if string.lower(name) == "none" then "" else name:sub(1, 1):upper() .. name:sub(2):lower()
		if KitService.setKit(player, kitName) then
			print(`[Debug] {player.Name}: kit "{kitName}" (respawning)`)
		else
			warn(`[Debug] unknown kit "{name}"`)
		end
	elseif command == "skill" then
		ClassSkillService.debug(player, { table.unpack(args, 3) })
	elseif command == "kill" then
		-- QA: the nearest monster (or every one within 60 studs with "all") dies through the NORMAL
		-- path: a lethal hit from you (Hit event, kill burst, boss death, loot). Use nosave first.
		local all = string.lower(args[3] or "") == "all"
		local targets: { { model: Model, d: number } } = {}
		local folders: { Instance? } = { workspace:FindFirstChild(CreatureService.FOLDER_NAME), NpcService.getFolder() }
		for _, folder in folders do
			for _, m in if folder then folder:GetChildren() else {} do
				local c = if m:IsA("Model") then HealthService.get(m) else nil
				if c and c.alive and c.player == nil and c.team ~= "Players" then
					local d = (m:GetPivot().Position - root.Position).Magnitude
					if d <= 60 then
						table.insert(targets, { model = m :: Model, d = d })
					end
				end
			end
		end
		table.sort(targets, function(a, b)
			return a.d < b.d
		end)
		local killed = 0
		for i, t in targets do
			if i > 1 and not all then
				break
			end
			local c = HealthService.get(t.model)
			if c then
				HealthService.setHealth(t.model, 1)
				HealthService.applyDamage(t.model, c.maxHealth * 10 + 1e5, {
					attacker = character,
					attackerPlayer = player,
					guardable = false,
					ignoresGuard = true,
				})
				killed += 1
			end
		end
		print(`[Debug] {player.Name}: killed {killed} through the normal death path`)
	elseif command == "wake" then
		-- QA: wake a boss now. "/dbg wake" = Gnarlhorn (forest lair, next tick), "/dbg wake <Id>" = that
		-- hourly world boss (Mossback, Hoarfang, Cindervault, ...). Same hooks as StudioTestHooks.
		local id = args[3]
		if id and string.lower(id) ~= "gnarlhorn" then
			workspace:SetAttribute("Test_WorldBoss", id:sub(1, 1):upper() .. id:sub(2):lower())
			print(`[Debug] world boss {id} called (it comes after the short warning)`)
		else
			workspace:SetAttribute("Test_WakeBoss", true)
			print("[Debug] Gnarlhorn wakes on the next tick (if it is waiting)")
		end
	elseif command == "leap" or command == "charge" then
		-- QA: the nearest creature that has a leap (or charge) does it at you now: its danger disc / lane.
		local best: Model? = nil
		local bestD = 80
		local folder = workspace:FindFirstChild(CreatureService.FOLDER_NAME)
		for _, m in if folder then folder:GetChildren() else {} do
			local typeId = m:GetAttribute("Creature")
			local actionId = if type(typeId) == "string"
				then (if command == "leap" then `{typeId}_Leap` else `{typeId}_Charge`)
				else nil
			if m:IsA("Model") and actionId and Actions.get(actionId) then
				local d = (m:GetPivot().Position - root.Position).Magnitude
				if d < bestD then
					best, bestD = m, d
				end
			end
		end
		if not best then
			warn(`[Debug] no creature with a {command} within 80 studs (try /dbg wild W13)`)
			return
		end
		local typeId = best:GetAttribute("Creature") :: string
		local actionId = if command == "leap" then `{typeId}_Leap` else `{typeId}_Charge`
		ActionState.startCooldown(best, actionId, 0)
		local from = best:GetPivot().Position
		local flat = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
		local aim = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
		local reason = AttackService.tryStartAction(best, actionId, aim, character, 1)
		print(`[Debug] {best.Name} {actionId} -> {reason or "STARTED"}`)
	elseif command == "crit" then
		if CritService.forceNext(player) then
			print(`[Debug] {player.Name}: your next aimed hit on a monster is a CRIT`)
		end
	elseif command == "wild" then
		-- QA: open-world creatures right here (crits, gear powers, kill bursts work on them), with a
		-- leash region round you. /dbg wild <W1..W19> [n]
		local typeId = string.upper(args[3] or "")
		if not WaveConfig.CreatureTypes[typeId] then
			warn("[Debug] usage: /dbg wild <W1..W19> [count]")
			return
		end
		local count = math.clamp(math.floor(finite(args[4]) or 2), 1, 8)
		local ground = groundBelow(root.Position, character)
		ArenaService.setRegion(DEBUG_WILD_ROOM, ground, 45, 40)
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local ahead = ground + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis) * 12
		local spawned = 0
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local spot = groundBelow(ahead + Vector3.new(math.cos(a), 0, math.sin(a)) * 3, character)
			if CreatureService.spawn(typeId, spot, WildConfig.Wave, WildConfig.RunId, 1, DEBUG_WILD_ROOM) then
				spawned += 1
			end
		end
		print(`[Debug] {player.Name}: {spawned} x {typeId} as wild creatures 12 studs ahead (room {DEBUG_WILD_ROOM})`)
	elseif command == "nosave" then
		-- QA: nothing of this session is written to your save from now on (rewards, coins, gear)
		if PlayerData.setNoSave(player) then
			print(`[Debug] {player.Name}: NO-SAVE mode on for this session (rejoin to end it)`)
		else
			warn("[Debug] nosave: your data is not loaded yet")
		end
	elseif command == "gear" then
		local sub = string.lower(args[3] or "")
		if sub == "equip" and args[4] then
			-- case-insensitive item id; session only (turns no-save mode on)
			local wanted = string.lower(args[4])
			local found: string? = nil
			for id in GearConfig.Items :: { [string]: any } do
				if string.lower(id) == wanted then
					found = id
				end
			end
			print(`[Debug] {GearService.debugEquip(player, found or args[4])}`)
		elseif sub == "list" then
			local powers = {}
			for id, item in GearConfig.Items :: { [string]: any } do
				if
					item.BurnShare
					or item.FreezeEvery
					or item.LifeSteal
					or item.ChainEvery
					or item.BiteEvery
					or item.SplashShare
					or item.BreakBlast
				then
					table.insert(powers, `{id} ({item.Slot})`)
				end
			end
			table.sort(powers)
			print(`[Debug] gear with powers: {table.concat(powers, ", ")}`)
		else
			warn("[Debug] gear equip <id> | gear list")
		end
	elseif command == "dummystop" then
		loopGeneration += 1
		print("[Debug] dummy loops stopped")
	else
		warn(
			"[Debug] commands: dummy | hp <n> | dummyhp <n> | god | tp <x> <y> <z> | stun <s> | revive"
				.. " | dummyguard | dummyattack <action> | dummyloop <action> <s> | dummystop | ping <ms>|off | kit <name>|none"
				.. " | kit show | kit <ChainLength|Combo|EarthBreaker|HookMode|Guard> <value>"
				.. " | stage start|stop | wave <n> | killall | freeze | spawn <W1..W10> [n] | room <n>"
				.. " | skill list|set|use|state|arena|weapon|level|force | nosave | gear equip <id> | gear list"
				.. " | kill [all] | crit | wild <W1..W19> [n] | wake [boss id] | leap | charge"
		)
	end
end

function CombatDebug.start()
	if not (RunService:IsStudio() and Debug.Enabled) then
		return
	end
	HealthService.onSpawned(function(combatant: HealthService.Combatant)
		local owner = combatant.player
		if owner and godPlayers[owner] and not combatant.invulnerable then
			HealthService.setInvulnerable(combatant.model, true)
			print(`[Debug] {owner.Name}: god mode kept on the new character`)
		end
	end)
	Players.PlayerRemoving:Connect(function(leaving: Player)
		godPlayers[leaving] = nil
	end)
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local command = Instance.new("TextChatCommand")
		command.Name = "CombatDebugCommand"
		command.PrimaryAlias = Debug.CommandAlias
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then
				run(player, text)
			end
		end)
		command.Parent = TextChatService
	else
		Players.PlayerAdded:Connect(function(player: Player)
			player.Chatted:Connect(function(text: string)
				if string.sub(text, 1, #Debug.CommandAlias) == Debug.CommandAlias then
					run(player, text)
				end
			end)
		end)
	end
	print(`[Debug] combat debug commands on ({Debug.CommandAlias})`)
end

return CombatDebug

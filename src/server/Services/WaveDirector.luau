--!strict
-- Stage 1 wave director: ONE per server, server-authoritative, one loop.
--   Run: Idle -> Pause (before each wave) -> Wave -> ... -> Won; Lost -> retry -> Pause.
--   Rooms: each wave belongs to a room (WaveConfig.Waves[n].Room); the gate into a new room opens
--   at the pause before its first wave (every 3 waves). Players start/respawn in the current room.
--   Spawning: spawn groups -> per-player-count counts -> queued with their delays; at most
--   MaxSpawnsPerTick every SpawnTickSeconds, never above the alive cap, never within
--   MinSpawnDistanceFromPlayer of a living player, always on the ground of the wave's room.
--   Health scales per SpawnGroup (HealthScalePerExtraPlayer); player count is fixed at wave start.
--   Wave end = no creature of the wave alive AND nothing queued AND every group delay elapsed.
--   Wave end, in order: Downed players are revived (bleedout stopped), heal (+20%, full after the
--   room's last wave 3/6/9), next room unlocked, pause (25 s before a new room, else 15 s).
--   Wave start: the gate behind closes at a room's first wave; the active room's own archways are
--   sealed for the whole wave (ArenaService.sealRoom), so the fight stays inside the room box;
--   everyone outside the active room - or standing in one of its doorways - is brought to its entry;
--   the Dead (no auto-respawn mid-run, they spectate) come back there at DeadReturnHealthPercent;
--   cooldowns reset.
--   Fall: below FallDepth or outside the arena -> PlayerFallDamage and back to the room entry.
--   Lose = nobody living (all Downed or Dead), OR the wave running past WaveTimeoutSeconds (boss or
--   not: a timeout pays nothing and clears nothing), checked every tick in waves AND pauses, except
--   for a
--   short grace after anything that respawns players (run start, retry, wave start, skip) -> retry from the last milestone (first wave of its room: 1/4/7/10) or wave 1 (RetryMode).
--   Stages (WaveConfig.Stages): stage 1 = waves 1-10, stage 2 = waves 11-20. Each stage has its own
--   lobby pad; a run starts at the first wave of the pad's stage. Clearing a stage's last wave goes
--   straight on to the next stage (gate opens, full heal, a longer pause) when the party may enter it
--   (MinPlayers, ignored in Studio); otherwise the run is won -> back to the lobby.
--   Stage 2's pad: everyone on it must have cleared stage 1 (saved Stage1Clears, or this server).
-- State for clients: ReplicatedStorage attributes Stage_* + StageEvent announcements.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSelectConfig = require(ReplicatedStorage.Shared.Config.CharacterSelectConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local SelectChoices = require(ReplicatedStorage.Shared.SelectChoices)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local ActionState = require(script.Parent.ActionState)
local ArenaService = require(script.Parent.ArenaService)
local CreatureService = require(script.Parent.CreatureService)
local DownedService = require(script.Parent.DownedService)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local MovementService = require(script.Parent.MovementService)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local DifficultyService = require(script.Parent.DifficultyService)
local BalanceService = require(script.Parent.BalanceService)
local PartyService = require(script.Parent.PartyService)
local PartyConfig = require(ReplicatedStorage.Shared.Config.PartyConfig)

type StageState = "Idle" | "Pause" | "Wave" | "Lost" | "Won"
type Pending = { typeId: string, dueAt: number, tag: string, healthScale: number, speedScale: number? }

local Limits = WaveConfig.Limits
local Between = WaveConfig.BetweenWaves
local RunSettings = WaveConfig.Run
local WAVE_COUNT = #WaveConfig.Waves
local STAGES = WaveConfig.Stages

-- The stage (index into WaveConfig.Stages) wave n belongs to.
-- A stage players can't enter yet (WaveConfig Stage.ComingSoon), with its player-facing line.
local function comingSoon(stageIndex: number): string?
	local stage = STAGES[stageIndex]
	if stage and stage.ComingSoon then
		return (string.gsub(WaveConfig.ComingSoonMessage, "{name}", stage.Name))
	end
	return nil
end

local function stageOf(n: number): number
	for index, stage in STAGES do
		if n >= stage.FirstWave and n <= stage.LastWave then
			return index
		end
	end
	return 1
end
local TICK = 0.25

local WaveDirector = {}

local state: StageState = "Idle"
local pads: { BasePart } = {} -- pads[i] starts stage i
local padStage = 1 -- the stage of the pad the countdown runs on
local clearedHere: { [Player]: { [number]: boolean } } = {} -- stages cleared in this server (not saved)
local roster: { [Player]: boolean }? = nil -- PartyOnly: who the starting pad's run is for
local partyWaitSince = 0 -- when the pad began waiting for party members still in the lobby (0 = not)
local countdownEndsAt = 0 -- 0 = no countdown running
local participants: { [Player]: boolean } = {} -- who is in the run (used when PullAllPlayersIntoRun is off)

-- The players a run concerns: everyone in the server (PullAllPlayersIntoRun, the one-server
-- design), or only those who were on the pad when it started.
-- PullAllPlayersIntoRun in force: the config, or (Studio only) the "/dbg run pullall" override.
local function pullAll(): boolean
	if RunService:IsStudio() then
		local override = ReplicatedStorage:GetAttribute("Run_PullAllPlayersIntoRun")
		if type(override) == "boolean" then
			return override
		end
	end
	return RunSettings.PullAllPlayersIntoRun
end

local function runPlayers(): { Player }
	if pullAll() then
		return Players:GetPlayers()
	end
	local list = {}
	for _, player in Players:GetPlayers() do
		if participants[player] then
			table.insert(list, player)
		end
	end
	return list
end
-- Player attribute InRun: true while this player takes part in a run. Clients use it (RunView)
-- so the arena's HUD, music, darkness and class lock only reach the run's own players.
local function markInRun(on: boolean)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("InRun", if on and table.find(runPlayers(), player) then true else nil)
	end
end
local padCount = 0
local padSince: { [Player]: number } = {} -- when each player stepped on the pad (first come keeps a class)
local runId = 0
local wave = 0 -- the current (or upcoming, during Pause) wave
local unlockedRoom = 1
local pauseEndsAt = 0
local waveStartedAt = 0
local lostAt = 0
local graceUntil = 0 -- no fail check before this (players respawning after run start / retry / wave start)
local wonAt = 0
local runStartedAt = 0 -- for the run time on a win (retries count, it is the whole run)
local lastMilestone = 1
local playerCount = 1
local playerCountOverride: number? = nil -- Studio /dbg players: scale waves as if n players
local pending: { Pending } = {}
local lastSpawnTick = 0
local ready: { [Player]: boolean } = {}
local frozen = false

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Run events go to the run's players only (others in town / the open world never see them).
local function announce(kind: string, payload: { [string]: any })
	for _, player in runPlayers() do
		Remotes.fireClient("StageEvent", player, kind, payload)
	end
end

local function publish()
	ReplicatedStorage:SetAttribute("Stage_State", state)
	ReplicatedStorage:SetAttribute("Stage_Wave", wave)
	ReplicatedStorage:SetAttribute("Stage_WaveCount", WAVE_COUNT)
	-- Stage the wave belongs to (HUD: "Stage 2 - Wave 3/10"); in the lobby, the stage of the active pad.
	local stageIndex = if wave > 0 then stageOf(wave) else padStage
	local stage = STAGES[stageIndex]
	ReplicatedStorage:SetAttribute("Stage_Number", stageIndex)
	ReplicatedStorage:SetAttribute("Stage_Name", stage.Name)
	ReplicatedStorage:SetAttribute("Stage_FirstWave", stage.FirstWave)
	ReplicatedStorage:SetAttribute("Stage_LastWave", stage.LastWave)
	ReplicatedStorage:SetAttribute("Stage_Room", if wave > 0 then WaveConfig.Waves[wave].Room else 0)
	ReplicatedStorage:SetAttribute(
		"Stage_Alive",
		if state == "Wave" then CreatureService.aliveCount(runId, wave) + #pending else 0
	)
	ReplicatedStorage:SetAttribute("Stage_PauseEndsAt", pauseEndsAt)
	ReplicatedStorage:SetAttribute("Stage_CountdownEndsAt", countdownEndsAt)
	ReplicatedStorage:SetAttribute("Stage_PadCount", padCount)
end

-- Is this player's living character standing on (or just above) a start pad (any stage, or only
-- stage `stageIndex`'s)?
function WaveDirector.isOnPad(player: Player, stageIndex: number?): boolean
	if stageIndex then
		return WaveDirector.padOf(player) == stageIndex
	end
	return WaveDirector.padOf(player) ~= nil
end

-- The stage whose pad this player stands on, or nil.
function WaveDirector.padOf(player: Player): number?
	for index, pad in pads do
		if WaveDirector.isOnPadPart(player, pad) then
			return index
		end
	end
	return nil
end

function WaveDirector.isOnPadPart(player: Player, pad: BasePart?): boolean
	local character = player.Character
	if not pad or not character then
		return false
	end
	local offset = pad.CFrame:PointToObjectSpace(character:GetPivot().Position)
	local half = pad.Size / 2
	return math.abs(offset.X) <= half.X
		and math.abs(offset.Z) <= half.Z
		and offset.Y >= 0
		and offset.Y <= CharacterSelectConfig.PadHeight
end

-- Has this player cleared stage `stageIndex` (saved: Stage1Clears; or in this server)?
local function hasCleared(player: Player, stageIndex: number): boolean
	local here = clearedHere[player]
	if here and here[stageIndex] then
		return true
	end
	return RewardService.clears(player, stageIndex) > 0 -- saved Stage<n>Clears (stage 1 counts Nightmare too)
end

-- Why the players on stage `stageIndex`'s pad may not start it (player-facing), or nil. Stage 1 is
-- always open. Later stages: at least MinPlayers, and everyone has cleared the stage before.
-- Studio skips both (solo tests).
local function stageBlock(stageIndex: number, onPad: { Player }): string?
	local soon = comingSoon(stageIndex) -- checked first and in Studio too (Nir 5.12)
	if soon then
		return soon
	end
	if stageIndex <= 1 or RunService:IsStudio() then
		return nil
	end
	local stage = STAGES[stageIndex]
	if #onPad < stage.MinPlayers and not BalanceService.soloAllowed() then
		return `{stage.Name} needs at least {stage.MinPlayers} players on its pad`
	end
	local previous = STAGES[stageIndex - 1]
	for _, player in onPad do
		if not hasCleared(player, stageIndex - 1) then
			return `{player.DisplayName} must clear {previous.Name} first`
		end
	end
	return nil
end

-- Lobby countdown: runs while at least one living player stands on the pad. Re-checked every tick,
-- so someone leaving, dying or quitting is noticed at once; an empty pad cancels it. When it ends
-- the run starts (every player already has a class: KitService falls back to DefaultKit).
local function padTick()
	-- Who stands on which pad. Only one pad counts down at a time: the one somebody stepped on first
	-- (a running countdown keeps its pad while anyone is on it).
	local byPad: { [number]: { Player } } = {}
	local firstAt: { [number]: number } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local combatant = if character then HealthService.get(character) else nil
		local index = if combatant and combatant.alive and not combatant.downed then WaveDirector.padOf(player) else nil
		player:SetAttribute("OnPad", index or 0) -- UI: ready = standing on a stage pad (its stage, 0 = none)
		if index then
			local list = byPad[index] or {}
			byPad[index] = list
			table.insert(list, player)
			padSince[player] = padSince[player] or now()
			firstAt[index] = math.min(firstAt[index] or math.huge, padSince[player])
		else
			padSince[player] = nil
			player:SetAttribute("PadBlocked", nil)
		end
	end
	local active: number? = if countdownEndsAt > 0 and byPad[padStage] then padStage else nil
	if not active then
		for index, since in firstAt do
			if active == nil or since < firstAt[active] then
				active = index
			end
		end
	end
	if active and active ~= padStage then
		countdownEndsAt = 0 -- another pad took over
	end
	padStage = active or 1
	for index, list in byPad do
		if index ~= active then
			for _, player in list do
				player:SetAttribute("PadBlocked", `{STAGES[padStage].Name}'s pad is starting: join it or wait`)
			end
		end
	end
	local onPad: { Player } = if active then byPad[active] else {}
	-- PartyOnly: the pad belongs to the party of whoever stepped on first; the rest wait.
	roster = nil
	if active and PartyConfig.Mode == "PartyOnly" and #onPad > 0 then
		local first = onPad[1]
		for _, player in onPad do
			if (padSince[player] or 0) < (padSince[first] or 0) then
				first = player
			end
		end
		local kept: { Player } = {}
		local set: { [Player]: boolean } = {}
		for _, player in onPad do
			if PartyService.sameParty(first, player) then
				table.insert(kept, player)
				set[player] = true
			else
				player:SetAttribute("PadBlocked", `{first.DisplayName}'s party has this pad: wait for the next run`)
			end
		end
		onPad = kept
		roster = set
	end
	local count = #onPad
	padCount = count

	-- Duplicates = Forbidden is enforced HERE (everyone gets DefaultKit on join, so it cannot be
	-- refused earlier): the first player on the pad keeps a class; later ones with the same class
	-- are told to step off and pick another, and the countdown cannot start until that is solved.
	local blocked = false
	if SelectChoices.get().Duplicates == "Forbidden" then
		table.sort(onPad, function(a: Player, b: Player): boolean
			return (padSince[a] or 0) < (padSince[b] or 0)
		end)
		local taken: { [string]: Player } = {}
		for _, player in onPad do
			local class = KitService.getKitName(player)
			local holder = taken[class]
			if holder then
				blocked = true
				player:SetAttribute(
					"PadBlocked",
					`{holder.DisplayName} already plays {class}: step off and pick another class`
				)
			else
				taken[class] = player
				player:SetAttribute("PadBlocked", nil)
			end
		end
	else
		for _, player in onPad do
			player:SetAttribute("PadBlocked", nil)
		end
	end
	local reason = if active and not blocked then stageBlock(active, onPad) else nil
	if reason then
		blocked = true
		for _, player in onPad do
			player:SetAttribute("PadBlocked", reason)
		end
	end
	-- Ready-up: a party on the pad waits (up to WaitForPartySeconds) for its members still in the lobby.
	local missing: Player? = nil
	if active and not blocked then
		for _, player in onPad do
			for _, member in PartyService.members(player) do
				if member.Parent and not WaveDirector.isOnPad(member, active) then
					missing = member
				end
			end
		end
	end
	if missing then
		if partyWaitSince == 0 then
			partyWaitSince = now()
		end
		local left = math.ceil(PartyConfig.WaitForPartySeconds - (now() - partyWaitSince))
		if left > 0 then
			blocked = true
			for _, player in onPad do
				player:SetAttribute("PadBlocked", `Waiting for {missing.DisplayName} (your party) - {left}s`)
			end
		end
	else
		partyWaitSince = 0
	end

	if count == 0 then
		-- Pad empty: forget the party wait, so the next group gets its full WaitForPartySeconds.
		-- Without this the latch kept the timestamp of the first wait that ran out (it is only
		-- cleared above when nobody is missing), so every later run read a long-expired deadline
		-- and waited for nobody: ready-up worked exactly once per server (code review, 2.12).
		partyWaitSince = 0
	end
	if count == 0 or blocked then
		countdownEndsAt = 0
	elseif countdownEndsAt == 0 then
		countdownEndsAt = now() + CharacterSelectConfig.PadCountdownSeconds
	elseif now() >= countdownEndsAt then
		countdownEndsAt = 0
		padCount = 0
		partyWaitSince = 0 -- this run is going: the next one waits for its own party from scratch
		WaveDirector.startRun(padStage)
	end
end

local function characterOf(player: Player): Model?
	local character = player.Character
	local combatant = if character then HealthService.get(character) else nil
	return if character and combatant and combatant.alive then character else nil
end

local function isStanding(player: Player): boolean
	local character = characterOf(player)
	local combatant = if character then HealthService.get(character) else nil
	return combatant ~= nil and not combatant.downed
end

-- Waits (briefly) until a fresh character is registered as a combatant.
local function waitForCombatant(character: Model): HealthService.Combatant?
	local deadline = os.clock() + 5
	while os.clock() < deadline and character.Parent do
		local combatant = HealthService.get(character)
		if combatant then
			return combatant
		end
		task.wait(0.1)
	end
	return nil
end

-- Gives every player without a living character (the Dead) a new one in the active room, at
-- `healthFraction` of max health (1 = full). Runs in the background, one task per player.
local function respawnMissing(room: number, healthFraction: number)
	for _, player in runPlayers() do
		if not characterOf(player) then
			task.spawn(function()
				player:LoadCharacterAsync()
				local character = player.Character
				if character then
					MovementService.exempt(character, 2)
					character:PivotTo(ArenaService.playerStart(room))
					local combatant = waitForCombatant(character)
					-- Place again once the character has settled (Roblox's own spawn placement can run late).
					if character.Parent then
						MovementService.exempt(character, 2)
						character:PivotTo(ArenaService.playerStart(room))
					end
					if combatant and healthFraction < 1 then
						HealthService.setHealth(character, combatant.maxHealth * healthFraction)
					end
				end
			end)
		end
	end
end

-- Room soft-lock: anyone outside the active room is brought to its entry point. Anyone standing in
-- one of its doorways comes along, so the wave shutters never close on a player.
local function gatherInRoom(room: number)
	for _, player in runPlayers() do
		local character = characterOf(player)
		local position = if character then character:GetPivot().Position else nil
		if
			character
			and position
			and (not ArenaService.isInRoom(room, position, Limits.FallDepth) or ArenaService.inDoorway(room, position))
		then
			MovementService.exempt(character, 2)
			character:PivotTo(ArenaService.playerStart(room))
		end
	end
end

-- Fall rule: a player below the fall depth or outside the arena takes PlayerFallDamage and is put
-- back at the active room's entry (server-applied, so the movement check is told).
local function recoverFallen(room: number)
	for _, player in runPlayers() do
		local character = characterOf(player)
		if character and not ArenaService.isInArena(character:GetPivot().Position, Limits.FallDepth) then
			MovementService.exempt(character, 2)
			character:PivotTo(ArenaService.playerStart(room))
			HealthService.applyDamage(character, Limits.PlayerFallDamage, { actionId = "Fall", guardable = false })
			print(`[Wave] {player.Name} fell; recovered to room {room}`)
		end
	end
end

local function teleportAll(room: number)
	for _, player in runPlayers() do
		local character = characterOf(player)
		if character then
			MovementService.exempt(character, 2)
			character:PivotTo(ArenaService.playerStart(room))
		end
	end
end

local function healAll(fraction: number)
	for _, player in runPlayers() do
		local character = characterOf(player)
		local combatant = if character then HealthService.get(character) else nil
		if character and combatant and not combatant.downed then
			HealthService.heal(character, combatant.maxHealth * fraction)
		end
	end
end

local function beginPause(nextWave: number)
	state = "Pause"
	ArenaService.sealRoom(nil) -- between waves the archways are open: the party walks to the next room
	wave = nextWave
	table.clear(ready)
	local room = WaveConfig.Waves[nextWave].Room
	local transition = nextWave > 1 and room ~= WaveConfig.Waves[nextWave - 1].Room
	pauseEndsAt = now() + (if transition then Between.RoomTransitionPauseSeconds else Between.PauseSeconds)
	if room > unlockedRoom then
		for r = unlockedRoom + 1, room do
			ArenaService.setRoomOpen(r, true)
		end
		unlockedRoom = room
		announce("RoomUnlocked", { room = room })
	end
	publish()
end

local function startWave()
	local data = WaveConfig.Waves[wave]
	state = "Wave"
	waveStartedAt = now()
	playerCount = playerCountOverride or math.max(1, #runPlayers()) -- fixed for this wave
	CreatureService.setPlayerCount(playerCount) -- per-player-count AI rules (the flyer dive gap)
	local waveStage = stageOf(wave)
	BalanceService.setWave(waveStage, playerCount) -- BalanceConfig: damage to players this wave
	if data.IsMilestone then
		lastMilestone = wave
	end

	-- Wave start rules: everyone is pulled into the active room, the Dead come back there at
	-- DeadReturnHealthPercent, cooldowns reset.
	graceUntil = now() + RunSettings.LoseGraceSeconds
	gatherInRoom(data.Room)
	respawnMissing(data.Room, Between.DeadReturnHealthPercent)
	ArenaService.applyRoomLook(data.Room) -- the room's own lighting / fog (RoomLookConfig)
	-- The passage closes behind: the first wave of a room shuts the gate the players came through.
	if wave > 1 and WaveConfig.Waves[wave - 1].Room ~= data.Room then
		ArenaService.setRoomOpen(data.Room, false)
	end
	-- And the room's own archways shut for the wave (DANA archer-kite-fix-options option 1). The
	-- corridor strip outside the room box is where no creature can target anyone (selectTarget gates
	-- on isInRoom), which is how stage 1 was beaten without taking a hit; a sealed room has no such
	-- strip. They open again the moment the wave ends (beginPause / waveCleared / loseRun / finishRun).
	ArenaService.sealRoom(data.Room)
	for _, player in runPlayers() do
		local character = characterOf(player)
		if character and Between.ResetCooldownsOnWaveStart then
			ActionState.resetCooldowns(character)
		end
	end

	table.clear(pending)
	local summary = {}
	for _, group in data.SpawnGroups do
		if group.OnlyIfMixed and not WaveConfig.MixedWaves then
			continue
		end
		local counts = group.CountByPlayers
		local count = BalanceService.count(counts[math.min(playerCount, #counts)], waveStage, playerCount)
		local def = WaveConfig.CreatureTypes[group.Type]
		local scale = 1 + group.HealthScalePerExtraPlayer * (playerCount - 1)
		local healths = group.MaxHealthByPlayers
		if healths and playerCount <= #healths then
			scale = healths[playerCount] / def.MaxHealth -- explicit health for this player count
		end
		scale *= DifficultyService.healthScale() -- Nightmare: tougher creatures (HubConfig.Difficulty)
		scale *= BalanceService.healthScale(waveStage, playerCount) -- BalanceConfig (stage, party size, solo)
		local speeds = group.MoveSpeedScaleByPlayers
		local speed = if speeds and #speeds > 0 then speeds[math.min(playerCount, #speeds)] else nil
		for _ = 1, count do
			table.insert(pending, {
				typeId = group.Type,
				dueAt = waveStartedAt + group.DelaySeconds,
				tag = group.SpawnPointTag,
				healthScale = scale,
				speedScale = speed,
			})
		end
		table.insert(summary, `{group.Type}x{count} hp={math.round(def.MaxHealth * scale)}`)
	end
	print(`[Wave] {wave}/{WAVE_COUNT} start: room {data.Room}, players {playerCount}, {table.concat(summary, ", ")}`)
	announce("WaveStarted", { wave = wave })
	publish()
end

local function tooCloseToPlayers(position: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local character = characterOf(player)
		if character and (character:GetPivot().Position - position).Magnitude < Limits.MinSpawnDistanceFromPlayer then
			return true
		end
	end
	return false
end

-- How far the nearest player is from `position` (huge when nobody is alive).
local function nearestPlayerDistance(position: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local character = characterOf(player)
		if character then
			best = math.min(best, (character:GetPivot().Position - position).Magnitude)
		end
	end
	return best
end

-- A ground point for a spawn tag in a room. It prefers a spot at least MinSpawnDistanceFromPlayer
-- from everyone, and when no candidate manages that it returns the FARTHEST one it found rather
-- than nil - because nil used to mean "this creature never spawns while you stand there", which in
-- wave 26 meant a wave that produced nothing for 274.9 s and nearly lost the run (QUINN 2.12).
-- Spawning a creature closer than we would like is a worse fight; spawning none is a soft-lock.
-- nil now means only "there is no ground under any candidate", which is a config error.
local function pickSpawn(tag: string, room: number): Vector3?
	local points = WaveConfig.SpawnPoints[tag]
	if not points or #points == 0 then
		warn(`WaveDirector: no spawn points for tag "{tag}"`)
		return nil
	end
	local center = ArenaService.roomCenter(room)
	local start = math.random(1, #points)
	local fallback: Vector3? = nil
	local fallbackDistance = -1
	for i = 0, #points - 1 do
		local point = points[(start + i - 1) % #points + 1]
		for _ = 1, 3 do
			local angle = math.random() * math.pi * 2
			local radius = math.random() * point.Radius
			local candidate = center + point.Offset + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			-- groundY looks from 3 above its point down GroundCheckDepth (30): from y+15 it covers the floor and
			-- every platform (tops up to 8).
			local ground = MovementService.groundY(candidate + Vector3.yAxis * 15)
			if ground then
				local spot = Vector3.new(candidate.X, ground, candidate.Z)
				if not tooCloseToPlayers(spot) then
					return spot
				end
				-- Keep the least bad one, in case every candidate is crowded.
				local distance = nearestPlayerDistance(spot)
				if distance > fallbackDistance then
					fallback, fallbackDistance = spot, distance
				end
			end
		end
	end
	if fallback then
		warn(
			`[Wave] no clear spawn for "{tag}" in room {room}: using the farthest spot found `
				.. `({math.round(fallbackDistance)} studs from the nearest player, wanted {Limits.MinSpawnDistanceFromPlayer})`
		)
	end
	return fallback
end

local function spawnTick()
	local t = now()
	if t - lastSpawnTick < Limits.SpawnTickSeconds then
		return
	end
	lastSpawnTick = t
	local data = WaveConfig.Waves[wave]
	local cap = data.MaxAliveOverride or Limits.MaxAliveTotal
	local spawned = 0
	local index = 1
	-- Tags that found no ground at all this tick. A failure is per TAG - one crowded or misconfigured
	-- spawn ring says nothing about the others - so the rest of the queue carries on. It used to
	-- `break`, which meant one unspawnable creature froze everything queued behind it (QUINN 2.12:
	-- the W22 behind a blocked W25 never spawned either).
	local noGround: { [string]: boolean } = {}
	while index <= #pending and spawned < Limits.MaxSpawnsPerTick do
		local entry = pending[index]
		if entry.dueAt > t or CreatureService.aliveCount() >= cap or noGround[entry.tag] then
			index += 1
			continue
		end
		local spot = pickSpawn(entry.tag, data.Room)
		if not spot then
			noGround[entry.tag] = true -- no ground under this tag's points: skip its entries this tick
			index += 1
			continue
		end
		CreatureService.spawn(entry.typeId, spot, wave, runId, entry.healthScale, data.Room, entry.speedScale)
		table.remove(pending, index)
		spawned += 1
	end
end

local function finishRun()
	CreatureService.clearAll()
	table.clear(pending)
	ArenaService.closeAllGates()
	ArenaService.sealRoom(nil)
	ArenaService.setDark(false)
	Players.CharacterAutoLoads = true
	state = "Idle"
	wave = 0
	publish()
	for _, player in runPlayers() do
		task.spawn(function()
			player:LoadCharacterAsync()
		end)
	end
	markInRun(false)
end

local function waveCleared()
	ArenaService.sealRoom(nil) -- the wave is over: the room's archways open again
	local duration = now() - waveStartedAt
	print(`[Wave] {wave}/{WAVE_COUNT} cleared in {string.format("%.1f", duration)}s`)
	local coins = RewardService.onWaveCleared(runPlayers(), runId, wave)
	announce("WaveCleared", { wave = wave, coins = coins })
	-- Order (doc): revive the Downed (stops their bleedout), then heal, then the pause.
	if Between.ReviveDownedAtWaveEnd then
		for _, player in runPlayers() do
			local character = characterOf(player)
			if character then
				DownedService.reviveNow(character, CombatConfig.Downed.WaveEndReviveHealthFraction)
			end
		end
	end
	-- solo (one player at wave start) has its own full-heal list (stage1-solo-balance: + after wave 8)
	local fullHeals = if playerCount == 1 then Between.SoloFullHealAfterWaves else Between.FullHealAfterWaves
	healAll(if table.find(fullHeals, wave) then 1 else Between.HealPercentPerWave)
	for _, player in runPlayers() do
		KitService.refillAmmo(player) -- limited arrows come back between waves
	end
	local stageIndex = stageOf(wave)
	local stage = STAGES[stageIndex]
	if wave >= stage.LastWave or wave >= WAVE_COUNT then
		for _, player in runPlayers() do
			local here = clearedHere[player] or {}
			clearedHere[player] = here
			here[stageIndex] = true
		end
		if stageIndex == 1 then
			RewardService.onStageWon(runPlayers(), now() - runStartedAt)
		else
			RewardService.onStageCleared(runPlayers(), now() - runStartedAt, stageIndex)
		end
		-- Straight on to the next stage when the party may enter it (Studio: always, for solo tests).
		local nextStage = STAGES[stageIndex + 1]
		local enough = nextStage ~= nil
			and not nextStage.ComingSoon
			and (#runPlayers() >= nextStage.MinPlayers or RunService:IsStudio() or BalanceService.soloAllowed())
		if nextStage and enough and RunSettings.ContinueToNextStage then
			print(`[Wave] {stage.Name} cleared; on to {nextStage.Name}`)
			announce("StageCleared", { stage = stageIndex, name = stage.Name, nextName = nextStage.Name })
			runStartedAt = now() -- each stage's own time
			beginPause(nextStage.FirstWave)
			pauseEndsAt = now() + RunSettings.StageTransitionPauseSeconds
			publish()
			return
		end
		state = "Won"
		wonAt = now()
		announce("RunWon", {
			stage = stageIndex,
			name = stage.Name,
			-- why the run did not go on (shown under the banner), nil when there is no next stage
			nextLocked = if nextStage and nextStage.ComingSoon
				then comingSoon(stageIndex + 1)
				elseif nextStage then `{nextStage.Name} needs at least {nextStage.MinPlayers} players`
				else nil,
		})
		publish()
		return
	end
	beginPause(wave + 1)
end

local function retry()
	CreatureService.clearAll()
	table.clear(pending)
	local retryWave = if RunSettings.RetryMode == "Milestone" then lastMilestone else STAGES[stageOf(wave)].FirstWave
	local room = WaveConfig.Waves[retryWave].Room
	ArenaService.closeAllGates()
	for r = 2, room do
		ArenaService.setRoomOpen(r, true)
	end
	unlockedRoom = room
	-- Everyone comes back at full health in the retry room.
	for _, player in runPlayers() do
		task.spawn(function()
			player:LoadCharacterAsync()
			local character = player.Character
			if character then
				MovementService.exempt(character, 2)
				character:PivotTo(ArenaService.playerStart(room))
				task.wait(0.5) -- place again once Roblox's own spawn placement has run
				if character.Parent then
					MovementService.exempt(character, 2)
					character:PivotTo(ArenaService.playerStart(room))
				end
			end
		end)
	end
	graceUntil = now() + RunSettings.LoseGraceSeconds
	print(`[Wave] retry from wave {retryWave} ({RunSettings.RetryMode})`)
	beginPause(retryWave)
end

-- The run is lost (the retry follows after LoseDelaySeconds).
local function loseRun(t: number)
	state = "Lost"
	lostAt = t
	ArenaService.sealRoom(nil) -- the archways open again while the retry is prepared
	announce("RunLost", { wave = wave })
end

-- A wave with a Boss-role creature still in it (alive, or waiting to spawn): it clears only when the
-- boss dies (DANA boss-wave-timeout; by role, not wave number, so later stages inherit it).
local function bossInWave(): boolean
	if CreatureService.bossAlive(runId, wave) then
		return true
	end
	for _, entry in pending do
		local def = WaveConfig.CreatureTypes[entry.typeId]
		if def and def.Role == "Boss" then
			return true
		end
	end
	return false
end

-- Fail rule, at ALL times during a run (pause included): nobody living (all Downed or Dead)
-- -> lost. Skipped during the grace after anything that respawns players.
local function checkFail(t: number): boolean
	if t < graceUntil or #runPlayers() == 0 then
		return false
	end
	for _, player in runPlayers() do
		if isStanding(player) then
			return false
		end
	end
	loseRun(t)
	return true
end

local function tick()
	if state == "Idle" then
		padTick()
		publish()
		return
	end
	if frozen then
		publish()
		return
	end
	local t = now()
	if state == "Pause" then
		recoverFallen(WaveConfig.Waves[wave].Room)
		if checkFail(t) then
			publish()
			return
		end
		if t >= pauseEndsAt then
			startWave()
		end
	elseif state == "Wave" then
		recoverFallen(WaveConfig.Waves[wave].Room)
		spawnTick()
		local lost = checkFail(t) -- the Lost state is handled from the next tick on
		-- TIMEOUT = the run is lost, boss wave or not. A wave that runs out of time pays nothing and
		-- advances nothing; the normal retry from the last milestone follows, and it clears the
		-- leftovers. Before, only a boss wave lost: every other wave was counted as CLEARED and paid
		-- in full, so a player who simply stood outside the room for 300 s was rewarded for it (DANA
		-- measured 8 coins and 20 XP for a wave with no shot fired, in nine of stage 1's ten waves).
		-- The boss rule (DANA boss-wave-timeout) is unchanged; it is now the rule for every wave.
		if not lost and t - waveStartedAt > Limits.WaveTimeoutSeconds then
			warn(`[Wave] {wave} timed out{if bossInWave() then " with its boss alive" else ""}: run lost`)
			loseRun(t)
		elseif not lost and #pending == 0 and CreatureService.aliveCount(runId, wave) == 0 then
			waveCleared()
		end
	elseif state == "Lost" then
		if t - lostAt >= RunSettings.LoseDelaySeconds then
			retry()
		end
	elseif state == "Won" then
		if t - wonAt >= RunSettings.WinReturnSeconds then
			finishRun()
		end
	end
	publish()
end

-- An outsider whose `dead` character (or none) is still there a moment after the respawn time gets a
-- new one, whatever the run state did meanwhile (audit 2.12: a death just before a run started, or a
-- run that ended during the wait, could leave them with no character).
local function reviveOutsider(player: Player, dead: Model?)
	task.delay(Players.RespawnTime + 0.5, function()
		if player.Parent and player.Character == dead and not WaveDirector.isInRun(player) then
			player:LoadCharacterAsync()
		end
	end)
end

-- Starts a run at the first wave of stage `stageIndex` (default 1) for everyone in the server
-- (no-op if one is running).
function WaveDirector.startRun(stageIndex: number?): boolean
	if state ~= "Idle" then
		return false
	end
	local index = math.clamp(math.floor(stageIndex or 1), 1, #STAGES)
	local firstWave = STAGES[index].FirstWave
	local room = WaveConfig.Waves[firstWave].Room
	runId += 1
	table.clear(participants)
	for _, player in Players:GetPlayers() do
		if WaveDirector.isOnPad(player, index) and (roster == nil or roster[player]) then
			participants[player] = true
		end
	end
	if next(participants) == nil then -- started without the pad (debug): everyone takes part
		for _, player in Players:GetPlayers() do
			participants[player] = true
		end
	end
	markInRun(true)
	unlockedRoom = room
	lastMilestone = firstWave
	runStartedAt = now()
	ArenaService.closeAllGates()
	ArenaService.setDark(true)
	ArenaService.applyRoomLook(room)
	Players.CharacterAutoLoads = false
	-- outsiders who are dead right now (their auto respawn is now off): bring them back in town
	for _, player in Players:GetPlayers() do
		if not WaveDirector.isInRun(player) then
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if not humanoid or humanoid.Health <= 0 then
				reviveOutsider(player, character)
			end
		end
	end
	graceUntil = now() + RunSettings.LoseGraceSeconds
	teleportAll(room)
	respawnMissing(room, 1)
	print(`[Wave] run {runId} started: {STAGES[index].Name} ({DifficultyService.get()})`)
	beginPause(firstWave)
	pauseEndsAt = now() + Between.PauseSeconds -- a fresh start is not a room transition
	publish()
	return true
end

function WaveDirector.stopRun()
	if state ~= "Idle" then
		print("[Wave] run stopped")
		finishRun()
	end
end

-- Debug: clears the current wave and goes to the pause before wave n (opening rooms up to it).
function WaveDirector.skipTo(n: number)
	if state == "Idle" or n < 1 or n > WAVE_COUNT then
		return
	end
	CreatureService.clearAll()
	table.clear(pending)
	local room = WaveConfig.Waves[n].Room
	for r = 2, room do
		ArenaService.setRoomOpen(r, true)
	end
	graceUntil = now() + RunSettings.LoseGraceSeconds
	unlockedRoom = math.max(unlockedRoom, room)
	teleportAll(room)
	beginPause(n)
	pauseEndsAt = now() + 2
end

function WaveDirector.setFrozen(on: boolean)
	frozen = on
	CreatureService.setFrozen(on)
end

function WaveDirector.isFrozen(): boolean
	return frozen
end

-- Debug: spawn creatures of a type now, in the current room, counted in the current wave.
function WaveDirector.forceSpawn(typeId: string, count: number): number
	local room = if wave > 0 then WaveConfig.Waves[wave].Room else 1
	local spawned = 0
	for _ = 1, count do
		local spot = pickSpawn("Ring", room) or pickSpawn("Far", room)
		if spot and CreatureService.spawn(typeId, spot, wave, runId, 1, room) then
			spawned += 1
		end
	end
	return spawned
end

function WaveDirector.getState(): StageState
	return state
end

-- True while a run is on and this player takes part in it (everyone when PullAllPlayersIntoRun).
function WaveDirector.isInRun(player: Player): boolean
	return state ~= "Idle" and table.find(runPlayers(), player) ~= nil
end

-- The pause before the first wave of a new room (Q3 = B allows a class switch there).
function WaveDirector.isRoomTransitionPause(): boolean
	return state == "Pause" and wave > 1 and WaveConfig.Waves[wave].Room ~= WaveConfig.Waves[wave - 1].Room
end

-- Puts a (new) character at the entry of the room the run is in (used after a class switch).
function WaveDirector.placeInActiveRoom(character: Model)
	if wave < 1 then
		return
	end
	MovementService.exempt(character, 2)
	character:PivotTo(ArenaService.playerStart(WaveConfig.Waves[wave].Room))
end

local function validateReady(...: any): boolean
	return select("#", ...) == 0
end

-- Lobby pads, one per stage: a player stepping on one starts a run of that stage for everyone.
-- Stage 1's keeps its old name and place (the hub's portal frames it).
local function buildStartPad(index: number)
	local stage = STAGES[index]
	local pad = Instance.new("Part")
	pad.Name = if index == 1 then "StageStartPad" else `Stage{index}StartPad`
	pad.Anchored = true
	pad.Size = RunSettings.StartPadSize
	pad.Position = if index == 1 then RunSettings.StartPadPosition else stage.PadPosition
	pad.Color = if stage.ComingSoon then WaveConfig.ComingSoonPadColor else stage.PadColor
	pad.Material = if stage.ComingSoon then Enum.Material.Slate else Enum.Material.Neon
	local gui = Instance.new("BillboardGui")
	-- Sized in studs (scale = studs on a BillboardGui) so far pads shrink instead of piling up on
	-- a phone screen; hidden beyond 40 studs and behind walls. Pads stand 14+ studs apart.
	gui.Size = UDim2.fromScale(10, 2)
	-- go-live run 5.12 (ngl-18): at 4 studs the hero's body hid "Stage N: coming soon". Same height as pad 1.
	gui.StudsOffset = Vector3.new(0, RunSettings.StartPadLabelHeight, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = if stage.ComingSoon
		then (string.gsub(WaveConfig.ComingSoonPadLabel, "{name}", stage.Name))
		elseif
			stage.MinPlayers > 1 and not BalanceService.soloAllowed()
		then `{stage.Name}: stand here ({stage.MinPlayers}+ players)`
		elseif stage.MinPlayers > 1 then `{stage.Name}: stand here (hard alone, better with friends)`
		else `{stage.Name}: stand here`
	label.Parent = gui
	gui.Parent = pad
	pad.Parent = workspace
	pads[index] = pad
end

-- With PullAllPlayersIntoRun off, players outside the run must still respawn in the lobby while
-- a run has auto-respawn switched off (and mid-run joiners need a character).
local function keepOutsidersAlive(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				if not pullAll() and not participants[player] or state == "Idle" then
					reviveOutsider(player, character)
				end
			end)
		end
	end)
	if state ~= "Idle" and not pullAll() and not player.Character then
		task.spawn(function()
			player:LoadCharacterAsync()
		end)
	end
end

function WaveDirector.start()
	ReplicatedStorage:SetAttribute("Stage_State", "Idle")
	for index in STAGES do
		buildStartPad(index)
	end
	Players.PlayerAdded:Connect(keepOutsidersAlive)
	for _, player in Players:GetPlayers() do
		keepOutsidersAlive(player)
	end
	Remotes.onEvent("ReadyRequest", validateReady, function(player: Player)
		if state ~= "Pause" or not Between.SkipWhenAllReady then
			return
		end
		ready[player] = true
		for _, other in runPlayers() do
			if not ready[other] then
				return
			end
		end
		pauseEndsAt = now() -- everyone is ready
	end)
	-- Bug hunt 6.12: a player who keeps losing wave 1 had no way out of the Retrying loop.
	Remotes.onEvent("LeaveRunRequest", validateReady, function(player: Player)
		if state == "Idle" or not participants[player] then
			return
		end
		participants[player] = nil
		ready[player] = nil
		clearedHere[player] = nil
		player:SetAttribute("InRun", nil)
		task.spawn(function()
			player:LoadCharacterAsync() -- back to the lobby spawn, like a run's end
		end)
		if #runPlayers() == 0 then
			task.defer(finishRun) -- the last player left: clean up everything
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
		participants[player] = nil
		clearedHere[player] = nil
		padSince[player] = nil
		local others = 0
		for _, other in runPlayers() do
			if other ~= player then
				others += 1
			end
		end
		if state ~= "Idle" and others == 0 then
			task.defer(finishRun) -- the last player left: clean up everything
		end
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(function()
				tick()
			end)
			if not ok then
				warn(`WaveDirector: tick error: {err}`)
			end
		end
	end)
end

-- Studio debug: waves scale as if `count` players were in (nil = the real count).
function WaveDirector.setPlayerCountOverride(count: number?)
	playerCountOverride = count
end

return WaveDirector

--!strict
-- Loads, autosaves and saves each player's data, with a session lock so two servers
-- never write the same player at once (dupe / rollback protection, e.g. during teleports).
-- In Studio without DataStore access it falls back to memory only, and says so loudly.
-- Other systems read and change data only on the server: PlayerData.get(player).

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.PlayerDataConfig)
local PlayerService = require(script.Parent.PlayerService)
local Schema = require(script.Parent.PlayerDataSchema)

type Lock = { jobId: string, time: number }
type Record = { version: number, data: Schema.Data, lock: Lock? }
type LoadResult = "ok" | "locked" | "newer" | "failed"
type Profile = {
	player: Player,
	key: string,
	data: Schema.Data,
	saving: boolean,
	released: boolean,
	noSave: boolean?, -- Studio test mode (/dbg nosave or workspace DbgNoSave): never written
}
type LoadedCallback = (player: Player, data: Schema.Data) -> ...any

local KICK_MESSAGES: { [string]: string } = {
	locked = "Your data is still open on another server. Please rejoin in a few minutes.",
	newer = "This server is out of date. Please rejoin.",
	failed = "We could not load your data. Please rejoin.",
}

local PlayerData = {}

local store: DataStore? = nil
local memoryMode = false
local memoryRecords: { [string]: Record } = {} -- memory mode only; lost when the server stops
local profiles: { [Player]: Profile } = {}
local loadedCallbacks: { LoadedCallback } = {}
local pendingOps = 0 -- loads and saves still running; shutdown waits for these
local busyKeys: { [string]: number } = {} -- keys with a load or final release in flight on this server
local started = false
local shuttingDown = false

-- Runs fn, retrying with exponential backoff. Returns true once it succeeds.
local function withRetries(label: string, fn: () -> ...any): boolean
	local delay = Config.RetryBaseSeconds
	for attempt = 1, Config.MaxAttempts do
		local ok, err = pcall(fn)
		if ok then
			return true
		end
		warn(`PlayerData: {label} failed (attempt {attempt}/{Config.MaxAttempts}): {err}`)
		if attempt < Config.MaxAttempts then
			task.wait(delay)
			delay = math.min(delay * 2, Config.RetryMaxSeconds)
		end
	end
	return false
end

-- One atomic read-modify-write. transform returns the new record, or nil to leave it unchanged.
local function updateRecord(key: string, transform: (old: Record?) -> Record?)
	if memoryMode then
		local new = transform(memoryRecords[key])
		if new ~= nil then
			memoryRecords[key] = new
		end
		return
	end
	assert(store, "DataStore not available")
	store:UpdateAsync(key, function(old: any): any
		return transform(old)
	end)
end

local function heldByOtherServer(lock: Lock?): boolean
	return lock ~= nil and lock.jobId ~= game.JobId and os.time() - lock.time < Config.SessionLockExpireSeconds
end

-- Reads the record and takes the session lock in the same write.
local function loadRecord(key: string): (LoadResult, Record?)
	local result: LoadResult = "failed"
	local loaded: Record? = nil
	local ok = withRetries(`load {key}`, function()
		result, loaded = "failed", nil
		updateRecord(key, function(old: Record?): Record?
			local record: Record = old or { version = Schema.VERSION, data = Schema.template() }
			if record.version > Schema.VERSION then
				result = "newer"
				return nil
			end
			if heldByOtherServer(record.lock) then
				result = "locked"
				return nil
			end
			record.lock = { jobId = game.JobId, time = os.time() }
			result, loaded = "ok", record
			return record
		end)
	end)
	if not ok then
		return "failed", nil
	end
	return result, loaded
end

-- Keys this server is still loading or releasing. A rejoin to the same server waits for these,
-- because our own lock looks free to us and would otherwise let it read stale data.
local function markBusy(key: string)
	busyKeys[key] = (busyKeys[key] or 0) + 1
end

local function unmarkBusy(key: string)
	local count = (busyKeys[key] or 1) - 1
	if count > 0 then
		busyKeys[key] = count
	else
		busyKeys[key] = nil
	end
end

-- Drops our lock without touching the saved data (used when we hold a lock but have no profile).
local function releaseLockOnly(key: string)
	withRetries(`release {key}`, function()
		updateRecord(key, function(old: Record?): Record?
			if old and old.lock and old.lock.jobId == game.JobId then
				old.lock = nil
				return old
			end
			return nil
		end)
	end)
end

local function saveProfileInner(profile: Profile, release: boolean): ...any
	while profile.saving do
		task.wait(Config.SaveWaitStepSeconds)
	end
	if profile.released then
		return
	end
	if profile.noSave then
		-- Studio test mode: the save is never written; leaving only gives the lock back.
		if release then
			profile.released = true
			releaseLockOnly(profile.key)
		end
		return
	end
	profile.saving = true
	local lostLock = false
	local ok = withRetries(`save {profile.key}`, function()
		lostLock = false
		updateRecord(profile.key, function(old: Record?): Record?
			if old and heldByOtherServer(old.lock) then
				lostLock = true
				return nil
			end
			local lock: Lock? = if release then nil else { jobId = game.JobId, time = os.time() }
			return { version = Schema.VERSION, data = profile.data, lock = lock }
		end)
	end)
	profile.saving = false

	if lostLock then
		-- Another server took this player over; stop writing from here.
		warn(`PlayerData: lost session lock for {profile.key}; this server stops saving it`)
		profile.released = true
		if profile.player.Parent ~= nil then
			profile.player:Kick(KICK_MESSAGES.locked)
		end
	elseif release then
		profile.released = true
		if not ok then
			warn(`PlayerData: final save failed for {profile.key}; lock expires on its own`)
		end
	end
end

-- Writes the profile. release = true also drops the session lock (player left / shutdown).
local function saveProfile(profile: Profile, release: boolean)
	if release then
		-- Marked before the first yield, so a rejoin that starts right after the leave already waits.
		markBusy(profile.key)
	end
	local ok, err = pcall(saveProfileInner, profile, release)
	if release then
		unmarkBusy(profile.key)
	end
	if not ok then
		error(err, 0)
	end
end

-- Counts the operation so shutdown can wait for it.
local function track(label: string, fn: (...any) -> ...any, ...: any)
	pendingOps += 1
	local ok, err = pcall(fn, ...)
	pendingOps -= 1
	if not ok then
		warn(`PlayerData: {label} error: {err}`)
	end
end

local function hasLeft(player: Player): boolean
	return player.Parent == nil or PlayerService.getState(player) == nil
end

local function loadProfileInner(player: Player, key: string): ...any
	local result: LoadResult, record: Record? = "failed", nil
	for attempt = 1, Config.LockWaitAttempts do
		result, record = loadRecord(key)
		if result ~= "locked" or hasLeft(player) then
			break
		end
		if attempt < Config.LockWaitAttempts then
			task.wait(Config.LockWaitSeconds)
		end
	end

	if result ~= "ok" or not record then
		warn(`PlayerData: load {key} ended with "{result}"`)
		if not hasLeft(player) then
			player:Kick(KICK_MESSAGES[result])
		end
		return
	end

	local migrateOk, data, reason = pcall(Schema.migrate, record.data, record.version)
	if not migrateOk or not data then
		-- Give the lock back but leave the saved data untouched, so nothing broken is written over it.
		warn(`PlayerData: cannot migrate {key}: {if migrateOk then reason else data}`)
		releaseLockOnly(key)
		if not hasLeft(player) then
			player:Kick(KICK_MESSAGES.failed)
		end
		return
	end

	local profile: Profile = { player = player, key = key, data = data, saving = false, released = false }
	if RunService:IsStudio() and workspace:GetAttribute("DbgNoSave") == true then
		profile.noSave = true
		player:SetAttribute("DbgNoSave", true)
		warn(`PlayerData: {key} in NO-SAVE test mode (workspace DbgNoSave): nothing this session is written`)
	end
	if hasLeft(player) or shuttingDown then
		-- Left (or server closing) while loading: give the lock back right away.
		saveProfile(profile, true)
		return
	end

	profiles[player] = profile
	for _, callback in loadedCallbacks do
		local ok, err = pcall(callback, player, data)
		if not ok then
			warn(`PlayerData: onLoaded callback failed: {err}`)
		end
	end
end

local function loadProfile(player: Player)
	local key = Config.KeyPrefix .. player.UserId
	-- Studio only: workspace attribute DbgTestSaveKey (e.g. "player_-1") loads / saves that key instead
	-- of the real one, so tests never touch a real save. Ignored on live servers.
	local testKey = workspace:GetAttribute("DbgTestSaveKey")
	if RunService:IsStudio() and type(testKey) == "string" and testKey ~= "" then
		key = testKey
		warn(`PlayerData: {player.Name} uses the TEST save key "{key}" (workspace DbgTestSaveKey)`)
	end
	-- Same-server rejoin: wait until the previous session's load/release of this key is done.
	while busyKeys[key] do
		if hasLeft(player) then
			return
		end
		task.wait(Config.SaveWaitStepSeconds)
	end
	markBusy(key)
	local ok, err = pcall(loadProfileInner, player, key)
	unmarkBusy(key)
	if not ok then
		-- Unexpected error: we may hold the lock with no profile, so give it back and kick.
		warn(`PlayerData: load {key} crashed: {err}`)
		releaseLockOnly(key)
		if not hasLeft(player) then
			player:Kick(KICK_MESSAGES.failed)
		end
	end
end

local function chooseBackend()
	local ok, result = pcall(function(): DataStore
		local dataStore = DataStoreService:GetDataStore(Config.StoreName)
		dataStore:GetAsync(Config.ProbeKey)
		return dataStore
	end)
	if ok then
		store = result
		return
	end
	if RunService:IsStudio() then
		memoryMode = true
		warn(
			"PlayerData: DataStore NOT reachable in Studio (publish the place and enable API access to test saving)."
				.. " Running in MEMORY MODE: nothing is saved. Reason: "
				.. tostring(result)
		)
		return
	end
	-- Live server: never fall back to memory (that would silently lose data). Calls retry, or players are kicked.
	warn(`PlayerData: DataStore probe failed on a live server: {result}`)
	local storeOk, dataStore = pcall(DataStoreService.GetDataStore, DataStoreService, Config.StoreName)
	if storeOk then
		store = dataStore
	end
end

-- Server-side data for a loaded player, or nil while loading / after leaving.
function PlayerData.get(player: Player): Schema.Data?
	local profile = profiles[player]
	return if profile then profile.data else nil
end

-- Runs after a player's data is loaded. Register before start().
function PlayerData.onLoaded(callback: LoadedCallback)
	assert(not started, "PlayerData: register onLoaded before start()")
	table.insert(loadedCallbacks, callback)
end

-- Studio test mode: from now on nothing of this player's session is written (rewards, gear, coins
-- stay in memory only). One way: it cannot be turned off, so test changes never reach the save.
-- Returns false on live servers or before the data is loaded.
function PlayerData.setNoSave(player: Player): boolean
	local profile = profiles[player]
	if not RunService:IsStudio() or not profile then
		return false
	end
	profile.noSave = true
	player:SetAttribute("DbgNoSave", true)
	return true
end

function PlayerData.isNoSave(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.noSave == true
end

function PlayerData.isMemoryMode(): boolean
	return memoryMode
end

-- Puts this player's SAVED data back to the template and drops our session lock, for the test-place
-- "Start over" button (StartOverService, which disconnects them right after: the fresh data is read
-- on their next join, like any first-time player). Returns false when nothing was written.
--
-- The profile is dropped from this server FIRST, so PlayerData.get returns nil from here on and no
-- service can write the old player back over the template; the leave handler then finds no profile
-- and saves nothing. If the write FAILS the saved data is untouched, so the live profile is handed
-- back and this session goes on saving normally - otherwise a failed reset would quietly leave the
-- player unsaveable. A lost lock means another server owns this player now: same rule as a normal
-- save, the profile stays dropped and they are kicked.
function PlayerData.resetToTemplate(player: Player): boolean
	local profile = profiles[player]
	if not profile or profile.released or shuttingDown then
		return false
	end
	profiles[player] = nil
	profile.released = true
	while profile.saving do
		task.wait(Config.SaveWaitStepSeconds)
	end
	local lostLock = false
	markBusy(profile.key)
	pendingOps += 1
	local ok = withRetries(`reset {profile.key}`, function()
		lostLock = false
		updateRecord(profile.key, function(old: Record?): Record?
			if old and heldByOtherServer(old.lock) then
				lostLock = true
				return nil
			end
			return { version = Schema.VERSION, data = Schema.template(), lock = nil }
		end)
	end)
	pendingOps -= 1
	unmarkBusy(profile.key)
	if lostLock then
		warn(`PlayerData: reset {profile.key} aborted, another server holds the lock`)
		if profile.player.Parent ~= nil then
			profile.player:Kick(KICK_MESSAGES.locked)
		end
		return false
	end
	if not ok then
		warn(`PlayerData: reset {profile.key} failed; the save is unchanged and this session keeps it`)
		if not hasLeft(player) then
			profile.released = false
			profiles[player] = profile
		end
		return false
	end
	return true
end

-- Call once, before PlayerService.start(). Yields briefly while it checks DataStore access.
function PlayerData.start()
	assert(not started, "PlayerData: start() called twice")
	started = true

	PlayerService.onJoin(function(player: Player)
		task.spawn(track, "load", loadProfile, player)
	end)

	PlayerService.onLeave(function(player: Player)
		local profile = profiles[player]
		if profile then
			profiles[player] = nil
			task.spawn(track, "save on leave", saveProfile, profile, true)
		end
		-- Still loading: loadProfile sees the player has left and releases the lock itself.
	end)

	chooseBackend()

	task.spawn(function()
		while not shuttingDown do
			task.wait(Config.AutosaveSeconds)
			for _, profile in profiles do
				task.spawn(track, "autosave", saveProfile, profile, false)
			end
		end
	end)

	-- Save everyone in parallel, then wait for every load/save still running.
	game:BindToClose(function()
		shuttingDown = true
		for player, profile in profiles do
			profiles[player] = nil
			task.spawn(track, "save on shutdown", saveProfile, profile, true)
		end
		local deadline = os.clock() + Config.ShutdownWaitSeconds
		while pendingOps > 0 and os.clock() < deadline do
			task.wait(Config.SaveWaitStepSeconds)
		end
		if pendingOps > 0 then
			warn(`PlayerData: shutdown with {pendingOps} load/save operations unfinished`)
		end
	end)
end

return PlayerData

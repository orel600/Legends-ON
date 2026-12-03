--!nocheck
-- QUINN 2.12.2026. Save / session-lock probe, run in the SERVER test window (execute_luau, "Server")
-- of a 2-player session in a place WITH DataStore access ("data loaded (DataStore)" in the log).
-- READ-ONLY on the store (GetAsync); the only write is the game's own save on the kick.
-- Steps: read Player1's lock time, wait 65 s, read again (autosave refresh, AutosaveSeconds = 60);
-- give Player2 something unsaved first (e.g. run daily-spam.client.luau as Player2), then kick
-- Player2 (abrupt leave) and read their record.
-- Expected (measured 2.12 on fix/unify-1202): lock.time steps by ~60 s; after the kick the record
-- holds the new coins and lock = nil; Player1's record is untouched by Player2's save.
-- Studio limits: every Studio server has game.JobId == "", so a second-server lock clash cannot be
-- simulated here (NOT TESTED); the same UserId cannot rejoin one test session (AddPlayers makes a new id).

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local store = DataStoreService:GetDataStore("PlayerData_v1")
local function record(userId)
	local r = store:GetAsync("player_" .. userId)
	if not r then
		return "nil"
	end
	return { coins = r.data.Coins, lockTime = r.lock and r.lock.time or "none", version = r.version }
end

local p1 = Players:FindFirstChild("Player1")
local p2 = Players:FindFirstChild("Player2")
assert(p1 and p2, "needs Player1 and Player2")

local lockA = record(p1.UserId)
task.wait(65)
local lockB = record(p1.UserId)

local p2Before = record(p2.UserId)
local p2Live = p2:GetAttribute("Coins")
p2:Kick("QA abrupt disconnect test")
task.wait(6)

return {
	p1_lock_first = lockA,
	p1_lock_after_65s = lockB,
	p2_live_coins_at_kick = p2Live,
	p2_saved_before = p2Before,
	p2_saved_after_kick = record(p2.UserId),
	p1_after = record(p1.UserId),
	jobId = game.JobId,
}

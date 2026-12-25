--!strict
-- Saving settings: where player data lives, how hard we retry, how often we save.
-- No game fields here; the saved shape lives in server/Services/PlayerDataSchema.

local PlayerDataConfig = {
	StoreName = "PlayerData_v1", -- DataStore name; changing it starts everyone fresh
	KeyPrefix = "player_", -- key = KeyPrefix .. UserId
	ProbeKey = "__probe", -- read once at server start to see if DataStore is reachable

	-- Retries for every DataStore call: wait RetryBaseSeconds, then double, up to RetryMaxSeconds.
	MaxAttempts = 5,
	RetryBaseSeconds = 1,
	RetryMaxSeconds = 8,

	AutosaveSeconds = 60,

	-- A lock not refreshed for this long is treated as abandoned (crashed server).
	-- Must stay well above AutosaveSeconds, because autosave refreshes the lock: once it expires,
	-- another server may take the player over, and this one then stops saving and kicks, losing
	-- whatever happened since its last good save. The ratio is the margin, in missed autosaves -
	-- keep it at 5 (60 / 300). It was 120 / 600, and 120 / 300 left room for only ONE miss.
	SessionLockExpireSeconds = 300, -- a crashed server locks a player out 5 min at most

	-- If another server still holds the lock (e.g. it is saving after a teleport), wait and try again.
	LockWaitAttempts = 5,
	LockWaitSeconds = 3,

	SaveWaitStepSeconds = 0.1, -- poll step while a previous save of the same player finishes
	ShutdownWaitSeconds = 25, -- Roblox allows about 30 s in BindToClose

	WarnBytes = 3000000, -- warn in the server log when one player's save passes this (the limit is 4 MB)
}

return table.freeze(PlayerDataConfig)

--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Edit-DataModel helpers for METHOD.md (execute_luau, "Edit", the place's own window).
-- Touches ONLY the Studio multiplayer test keys player_-1 and player_-2 in PlayerData_v1.
--   _G.qaSnap()              snapshot both records (call once, first); returns the JSON
--   _G.qaSeed(uid, patch)    patch = { coins = n?, lock = { jobId, age } | false? }
--   _G.qaRead(uid)           one-line summary: version, Coins, LastClass, lock
--   _G.qaRestore()           write the snapshots back exactly

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

local store = DataStoreService:GetDataStore("PlayerData_v1")
local TEST_IDS = { -1, -2 }
local FOREIGN = "QA-OTHER-SERVER"

local function key(uid: number): string
	assert(uid == -1 or uid == -2, "test keys only (player_-1, player_-2)")
	return "player_" .. uid
end

_G.qaSnap = function()
	_G.qaSnapshot = _G.qaSnapshot or {}
	for _, uid in TEST_IDS do
		if _G.qaSnapshot[uid] == nil then
			_G.qaSnapshot[uid] = store:GetAsync(key(uid)) or false
		end
	end
	return HttpService:JSONEncode(_G.qaSnapshot)
end

_G.qaSeed = function(uid: number, patch)
	store:UpdateAsync(key(uid), function(old)
		assert(old, "no record to patch")
		if patch.coins then
			old.data.Coins = patch.coins
		end
		if patch.lock == false then
			old.lock = nil
		elseif patch.lock then
			old.lock = { jobId = patch.lock.jobId or FOREIGN, time = os.time() - (patch.lock.age or 0) }
		end
		return old
	end)
	return _G.qaRead(uid)
end

_G.qaRead = function(uid: number)
	local r = store:GetAsync(key(uid))
	if not r then
		return key(uid) .. ": nil"
	end
	local lock = if r.lock then string.format("%q age %ds", r.lock.jobId, os.time() - r.lock.time) else "nil"
	return string.format(
		"%s: v%s Coins %s LastClass %q lock %s",
		key(uid),
		tostring(r.version),
		tostring(r.data.Coins),
		tostring(r.data.LastClass),
		lock
	)
end

_G.qaRestore = function()
	assert(_G.qaSnapshot, "no snapshot")
	local out = {}
	for _, uid in TEST_IDS do
		local snap = _G.qaSnapshot[uid]
		assert(snap, "snapshot of " .. key(uid) .. " was empty; restore by hand")
		store:UpdateAsync(key(uid), function()
			return snap
		end)
		table.insert(out, _G.qaRead(uid))
	end
	return table.concat(out, "\n")
end

return "save-lock helpers ready"

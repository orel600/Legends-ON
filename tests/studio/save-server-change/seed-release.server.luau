--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Test-server helpers for METHOD.md (execute_luau, "Server", the multiplayer test's
-- server window). Test keys player_-1 / player_-2 only.
--   _G.qaWatch()                    log joins, data loads (Coins attribute set) and leaves/kicks
--   _G.qaReleaseAfter(uid, seconds) C2: clear the foreign lock `seconds` after that player appears
--   _G.qaSteal(uid)                 C5: write a fresh foreign lock + Coins 999 into a live player's record
--   _G.qaRead(uid)                  same summary as the Edit helper
-- Poll _G.qaLog.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local store = DataStoreService:GetDataStore("PlayerData_v1")
local FOREIGN = "QA-OTHER-SERVER"
local t0 = os.clock()
_G.qaLog = _G.qaLog or {}

local function note(text: string)
	table.insert(_G.qaLog, string.format("%.1fs %s", os.clock() - t0, text))
end

local function key(uid: number): string
	assert(uid == -1 or uid == -2, "test keys only")
	return "player_" .. uid
end

_G.qaRead = function(uid: number)
	local r = store:GetAsync(key(uid))
	if not r then
		return key(uid) .. ": nil"
	end
	local lock = if r.lock then string.format("%q age %ds", r.lock.jobId, os.time() - r.lock.time) else "nil"
	return string.format(
		"%s: Coins %s LastClass %q lock %s",
		key(uid),
		tostring(r.data.Coins),
		tostring(r.data.LastClass),
		lock
	)
end

local function hook(player: Player)
	note("join " .. player.Name .. " uid " .. player.UserId .. " coins attr " .. tostring(player:GetAttribute("Coins")))
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		note(player.Name .. " Coins attr -> " .. tostring(player:GetAttribute("Coins")))
	end)
end

_G.qaWatch = function()
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		note("leave/kick " .. p.Name)
	end)
	return "watching"
end

_G.qaReleaseAfter = function(uid: number, seconds: number)
	task.spawn(function()
		while not Players:GetPlayerByUserId(uid) do
			task.wait(0.1)
		end
		note("uid " .. uid .. " present; releasing foreign lock in " .. seconds .. " s")
		task.wait(seconds)
		store:UpdateAsync(key(uid), function(old)
			if old and old.lock and old.lock.jobId == FOREIGN then
				old.lock = nil
				return old
			end
			return nil
		end)
		note("foreign lock released: " .. _G.qaRead(uid))
	end)
	return "armed"
end

_G.qaSteal = function(uid: number)
	store:UpdateAsync(key(uid), function(old)
		old.lock = { jobId = FOREIGN, time = os.time() }
		old.data.Coins = 999
		return old
	end)
	note("stole lock: " .. _G.qaRead(uid))
	return _G.qaRead(uid)
end

return "server helpers ready"

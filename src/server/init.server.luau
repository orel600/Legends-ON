--!strict
-- Server entry point: creates remotes, starts player lifecycle, registers handlers.
-- Order matters: remotes and callbacks first, then start the services.

local Services = script.Services

local Remotes = require(Services.Remotes)
local RateLimiter = require(Services.RateLimiter)
local PlayerService = require(Services.PlayerService)
local PlayerData = require(Services.PlayerData)

Remotes.init()

PlayerService.onJoin(function(player: Player)
	print(`{player.Name} joined ({#PlayerService.getPlayers()} in server)`)
end)

PlayerService.onLeave(function(player: Player)
	RateLimiter.clear(player)
	print(`{player.Name} left`)
end)

-- Smoke-test remote: takes no arguments, answers with the server clock.
Remotes.onInvoke("Ping", function(...: any): boolean
	return select("#", ...) == 0
end, function(_player: Player): number
	return workspace:GetServerTimeNow()
end)

PlayerData.onLoaded(function(player: Player)
	local mode = if PlayerData.isMemoryMode() then "memory mode, not saved" else "DataStore"
	print(`{player.Name} data loaded ({mode})`)
end)

-- PlayerData hooks into PlayerService, so it starts first.
PlayerData.start()
PlayerService.start()

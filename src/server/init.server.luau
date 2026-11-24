--!strict
-- Server entry point: creates remotes, starts player lifecycle, registers handlers.
-- Order matters: remotes and callbacks first, then start the services, then publish remotes.

local Services = script.Services

local Remotes = require(Services.Remotes)
local RateLimiter = require(Services.RateLimiter)
local PlayerService = require(Services.PlayerService)
local PlayerData = require(Services.PlayerData)
local HealthService = require(Services.HealthService)
local CharacterService = require(Services.CharacterService)
local ActionState = require(Services.ActionState)
local AttackService = require(Services.AttackService)
local GuardService = require(Services.GuardService)
local GrabService = require(Services.GrabService)
local DownedService = require(Services.DownedService)
local MovementService = require(Services.MovementService)
local CoopService = require(Services.CoopService)
local KitService = require(Services.KitService)
local StormrendBuilder = require(Services.StormrendBuilder)
local StormstringBuilder = require(Services.StormstringBuilder)
local StormMacesBuilder = require(Services.StormMacesBuilder)
local CrystalStaffBuilder = require(Services.CrystalStaffBuilder)
local TwinHooksBuilder = require(Services.TwinHooksBuilder)
local ModelSwap = require(Services.ModelSwap)
local ProjectileService = require(Services.ProjectileService)
local MageService = require(Services.MageService)
local ArenaService = require(Services.ArenaService)
local Validator = require(Services.Validator)
local ModelInventory = require(Services.ModelInventory)
local CreatureService = require(Services.CreatureService)
local WaveDirector = require(Services.WaveDirector)
local KitSelectService = require(Services.KitSelectService)
local NpcService = require(Services.NpcService)
local CombatDebug = require(Services.CombatDebug)

Remotes.init()

PlayerService.onJoin(function(player: Player)
	print(`{player.Name} joined ({#PlayerService.getPlayers()} in server)`)
end)

PlayerService.onLeave(function(player: Player)
	RateLimiter.clear(player)
	-- The leaving player is still counted while leave hooks run.
	print(`{player.Name} left ({#PlayerService.getPlayers() - 1} in server)`)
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

-- Combat: every damage (any source) is announced to clients for hit feedback.
HealthService.onDamaged(function(target: HealthService.Combatant, amount: number, info: HealthService.DamageInfo)
	-- attacker / actionId: client-side hit feedback per weapon (e.g. Stormrend's VFX Studio impact).
	Remotes.fireAll("CombatEvent", "Hit", {
		target = target.model,
		amount = amount,
		health = target.health,
		attacker = info.attacker,
		actionId = info.actionId,
		lingering = info.lingering, -- burns / wall ticks: clients skip the hit impact VFX
	})
end)
-- ActionState first: its death/Downed/spawn hooks run before the others' cleanup hooks.
ActionState.start()
AttackService.start()
GuardService.start()
ProjectileService.start()
MageService.start()
CoopService.start()
StormrendBuilder.start() -- before any character gets its weapons
StormstringBuilder.start() -- bow + quiver + arrow; before KitService and ModelSwap.start
StormMacesBuilder.start() -- the tank's maces; before KitService
CrystalStaffBuilder.start() -- the mage's staff; before KitService
TwinHooksBuilder.start() -- the assassin's blades; before KitService
KitService.start()
ModelSwap.start()
GrabService.start()
DownedService.start()
MovementService.start()
CharacterService.start()
NpcService.start()
ArenaService.start()
CreatureService.start()
WaveDirector.start()
KitSelectService.start()
CombatDebug.start()

-- Once, after everything started (the weapon builders included): one warning per config or
-- model problem, a summary line, and the model inventory's one line about the place's models.
-- Each is on its own: the line whose whole job is to stop a silent failure must not be skipped
-- because the other one threw, and if either dies it says so (QUINN).
task.spawn(function()
	local validated, validatorError = pcall(Validator.run, ArenaService.ROOM_COUNT)
	if not validated then
		warn(`[Validator] crashed before finishing: {validatorError} (the model inventory still runs)`)
	end
	local reported, reportError = pcall(ModelInventory.report)
	if not reported then
		warn(`[Models] the model inventory itself crashed: {reportError}`)
	end
end)

-- PlayerData and CharacterService hook into PlayerService, so they start first.
PlayerData.start()
PlayerService.start()

-- Last: only now can clients see the remotes, so no call arrives before the server is ready.
Remotes.publish()

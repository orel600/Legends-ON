--!strict
-- Server entry point: creates remotes, starts player lifecycle, registers handlers.
-- Order matters: remotes and callbacks first, then start the services, then publish remotes.

local Services = script.Services

local Remotes = require(Services.Remotes)
local RateLimiter = require(Services.RateLimiter)
local PlayerService = require(Services.PlayerService)
local PlayerData = require(Services.PlayerData)
local HealthService = require(Services.HealthService)
local HitPos = require(Services.HitPos)
local CharacterService = require(Services.CharacterService)
local ActionState = require(Services.ActionState)
local AttackService = require(Services.AttackService)
local GuardService = require(Services.GuardService)
local GrabService = require(Services.GrabService)
local DownedService = require(Services.DownedService)
local MovementService = require(Services.MovementService)
local CoopService = require(Services.CoopService)
local KitService = require(Services.KitService)
local HeroStatsService = require(Services.HeroStatsService)
local FeatService = require(Services.FeatService)
local StudioTestHooks = require(Services.StudioTestHooks)
local StormrendBuilder = require(Services.StormrendBuilder)
local StormstringBuilder = require(Services.StormstringBuilder)
local StormMacesBuilder = require(Services.StormMacesBuilder)
local CrystalStaffBuilder = require(Services.CrystalStaffBuilder)
local GearIcons = require(Services.GearIcons)
local TwinHooksBuilder = require(Services.TwinHooksBuilder)
local DaggerCBuilder = require(Services.DaggerCBuilder)
local ModelSwap = require(Services.ModelSwap)
local ArmorMount = require(Services.ArmorMount)
local BenchmarkWeapon = require(Services.BenchmarkWeapon)
local ProjectileService = require(Services.ProjectileService)
local MageService = require(Services.MageService)
local ArenaService = require(Services.ArenaService)
local Validator = require(Services.Validator)
local ModelInventory = require(Services.ModelInventory)
local CreatureService = require(Services.CreatureService)
local Stage3Abilities = require(Services.Stage3Abilities)
local HazardService = require(Services.HazardService)
local WaveDirector = require(Services.WaveDirector)
local KitSelectService = require(Services.KitSelectService)
local DifficultyService = require(Services.DifficultyService)
local BalanceService = require(Services.BalanceService)
local PartyService = require(Services.PartyService)
local RewardService = require(Services.RewardService)
local HubService = require(Services.HubService)
local TownService = require(Services.TownService)
local WildService = require(Services.WildService)
local CampLairs = require(Services.CampLairs)
local WorldZonesService = require(Services.WorldZonesService)
local ZoneMonsterService = require(Services.ZoneMonsterService)
local WildBountyService = require(Services.WildBountyService)
local WildGearService = require(Services.WildGearService)
local WildEliteService = require(Services.WildEliteService)
local WildPackService = require(Services.WildPackService)
local BossFightService = require(Services.BossFightService)
local HitReactService = require(Services.HitReactService)
local ShopService = require(Services.ShopService)
local ErrandService = require(Services.ErrandService)
local GearService = require(Services.GearService)
local GearLootService = require(Services.GearLootService)
local WorldBossService = require(Services.WorldBossService)
local WeaponSkillService = require(Services.WeaponSkillService)
local ClassSkillService = require(Services.ClassSkillService)
local BookService = require(Services.BookService)
local ServiceState = require(Services.ServiceState)
local StartOverService = require(Services.StartOverService)
local PetService = require(Services.PetService)
local GatherService = require(Services.GatherService)
local PerkService = require(Services.PerkService)
local QuestService = require(Services.QuestService)
local LevelService = require(Services.LevelService)
local FriendBonusService = require(Services.FriendBonusService)
local PrefsService = require(Services.PrefsService)
local NpcService = require(Services.NpcService)
local WorldDiscoveryService = require(Services.WorldDiscoveryService)
local WorldFogService = require(Services.WorldFogService)
local WorldRoadsService = require(Services.WorldRoadsService)
local StoryService = require(Services.StoryService)
local WorldScenery = require(Services.WorldScenery)
local WorldPerf = require(Services.WorldPerf)
local PerfProbeService = require(Services.PerfProbeService)
local KeeperLookService = require(Services.KeeperLookService)
local CombatDebug = require(Services.CombatDebug)
local GameAnalytics = require(Services.GameAnalytics)
local DailyService = require(Services.DailyService)
local TutorialRewardService = require(Services.TutorialRewardService)
local CritService = require(Services.CritService)
local RestRegen = require(Services.RestRegen)
local CameraZoneService = require(Services.CameraZoneService)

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
		-- WarriorFX (Phase 2 step 1), additive: where the blow landed and what kind it was.
		-- "blocked" = a guard took part of it; a parried hit deals 0 and never gets here (GuardService
		-- sends "Parried" instead). Still one remote per hit.
		hitPos = HitPos.of(target.model, info.attacker),
		hitType = if info.guardResult == "guard"
			then "blocked"
			elseif info.crit or info.boosted then "crit"
			else "normal",
		crit = info.crit, -- CritService: big gold number
		critDamage = if info.crit then info.critDamage else nil, -- a killing crit shows its full damage
		armored = info.armored, -- Asta 3.12: armor cut the hit; the hitter's client says how to break it
	})
end)
-- One service that fails to start must not take the others down with it, and above all must not
-- stop PlayerData / PlayerService at the end of this file: this chain used to run unguarded, so a
-- single error anywhere in it meant no player data was ever loaded or saved on that server -
-- players joined blank, progress never saved, and nothing said a word (code review, 2.12).
-- PlayerData.start() must still come AFTER every service, because 25 of them register
-- PlayerData.onLoaded inside start() and that call asserts it is registered before start().
-- ...and a service that threw HALFWAY is recorded, not just logged: anything it registered before
-- the error (its remotes above all) is half-built, so ServiceState lets those handlers refuse
-- instead of running against state that was never finished. The name is set around the call, which
-- is how a handler learns who owns it without any call site saying so.
local function startService(name: string, start: () -> ...any)
	ServiceState.beginStart(name)
	local ok, err = pcall(start)
	ServiceState.endStart()
	if not ok then
		warn(`[Server] {name}.start() FAILED, the game runs on without it: {err}`)
		ServiceState.markFailed(name, tostring(err))
	end
end

-- ActionState first: its death/Downed/spawn hooks run before the others' cleanup hooks.
startService("ActionState", ActionState.start)
startService("AttackService", AttackService.start)
startService("GuardService", GuardService.start)
startService("ProjectileService", ProjectileService.start)
startService("MageService", MageService.start)
startService("CoopService", CoopService.start)
startService("StormrendBuilder", StormrendBuilder.start) -- before any character gets its weapons
startService("StormstringBuilder", StormstringBuilder.start) -- bow + quiver + arrow; before KitService and ModelSwap.start
startService("StormMacesBuilder", StormMacesBuilder.start) -- the tank's maces; before KitService
startService("CrystalStaffBuilder", CrystalStaffBuilder.start) -- the mage's staff; before KitService
startService("TwinHooksBuilder", TwinHooksBuilder.start) -- the assassin's blades; before KitService
startService("DaggerCBuilder", DaggerCBuilder.start) -- the assassin's picked Dagger C pair (after the hooks: its fallback)
startService("KitService", KitService.start)
startService("FeatService", FeatService.start) -- achievements + secrets (+ Roblox badges); hooks only, registers onLoaded
startService("StudioTestHooks", StudioTestHooks.start) -- Studio only: workspace Test_* attributes drive errands / tutorial / boss / class picker
startService("ModelSwap", ModelSwap.start)
startService("ArmorMount", ArmorMount.start) -- the benchmark A/B switch re-dresses the Warrior live
startService("BenchmarkWeapon", BenchmarkWeapon.start) -- the benchmark look recolours the kit weapon live
startService("GrabService", GrabService.start)
startService("DownedService", DownedService.start)
startService("MovementService", MovementService.start)
startService("CharacterService", CharacterService.start)
startService("NpcService", NpcService.start)
startService("ArenaService", ArenaService.start)
startService("CreatureService", CreatureService.start)
startService("WaveDirector", WaveDirector.start)
startService("Stage3Abilities", Stage3Abilities.start) -- stage 3 creature abilities (after CreatureService)
startService("HazardService", HazardService.start) -- stage 3 room hazards (reads the director's Stage_* attributes)
startService("KitSelectService", KitSelectService.start)
startService("CombatDebug", CombatDebug.start)
startService("DifficultyService", DifficultyService.start)
startService("BalanceService", BalanceService.start) -- BalanceConfig: per stage / party size damage to players
startService("PartyService", PartyService.start) -- parties: invite / accept / leave (PartyConfig)
startService("RewardService", RewardService.start) -- registers PlayerData.onLoaded, so before PlayerData.start()
startService("HubService", HubService.start) -- start area: portal + forge; also registers onLoaded
startService("PerkService", PerkService.start) -- trainer in the start area (after HubService); registers onLoaded
startService("QuestService", QuestService.start) -- daily quests; registers onLoaded
startService("PrefsService", PrefsService.start) -- saved settings + tutorial step; registers onLoaded and two remotes
startService("FriendBonusService", FriendBonusService.start) -- +10% coins/XP with a friend in the server (open world only)
startService("LevelService", LevelService.start) -- hero levels + XP (after RewardService); registers onLoaded
startService("HeroStatsService", HeroStatsService.start) -- stat points per level (after LevelService); registers onLoaded + StatRequest
startService("CritService", CritService.start) -- Nir 3.12: critical hits on open-world monsters
startService("TownService", TownService.start) -- the starting town around the start area; day/night, drawbridge, Zone attribute
startService("ZoneMonsterService", ZoneMonsterService.start) -- rigged monster looks for zone-camp creatures (before WildService spawns any)
startService("KeeperLookService", KeeperLookService.start) -- rigged 3D looks for some shopkeepers (after TownService; no template = greybox)
startService("WildService", WildService.start) -- creature camps in the forest outside the walls (after ArenaService + CreatureService)
startService("WorldZonesService", WorldZonesService.start) -- Frostfang Peaks + Ember Wastes past the meadow (ground, props, lava, Zone attribute)
startService("CampLairs", CampLairs.start) -- camp lairs: tents, story props, leader's dais (look only; after WildService + WorldZones props)
startService("WildGearService", WildGearService.start) -- bounty gear worn on the character; registers onLoaded
startService("WildBountyService", WildBountyService.start) -- the hunter's camp bounties; registers onLoaded, so before PlayerData.start()
startService("WildPackService", WildPackService.start) -- monster packs + rarity tiers (after WildService + LevelService; before WildElite: its camp-woke listener runs first)
startService("WildEliteService", WildEliteService.start) -- elites, the world mini-boss, trophy drops (after WildService); registers onLoaded
startService("HitReactService", HitReactService.start) -- Magna 7: wild creatures get pushed back a little by your hits
startService("GatherService", GatherService.start) -- trees and rocks to gather outside the walls + the trader (after TownService); registers onLoaded
startService("ShopService", ShopService.start) -- shop displays in town (after TownService); registers onLoaded
startService("WorldDiscoveryService", WorldDiscoveryService.start) -- landmarks, waystones, secrets, caches, lore (after WorldZones + Gather); registers onLoaded
startService("WorldFogService", WorldFogService.start) -- fog of war on the world map, saved per player (after WorldDiscovery: reads its Places on load); registers onLoaded
startService("WorldRoadsService", WorldRoadsService.start) -- roads between the zones, border dressing, roadside landmarks (after Town/Zones/Gather/Discovery: clears trees in its way)
startService("PetService", PetService.start) -- the Pet Nest: eggs, pets that follow you + their bonus (after Town/Gather); registers onLoaded
-- Own thread, as Nir wrote it: this cosmetic builder yields a lot, and nothing after it should
-- wait for it (startService still reports if it throws). Ground past the edges, horizon hills and
-- peaks, meadow dressing - after every world builder, because it keeps clear of them.
task.spawn(startService, "WorldScenery", WorldScenery.start)
startService("WorldPerf", WorldPerf.start) -- phone performance sweep of the open-world folders (after the world builders)
startService("ErrandService", ErrandService.start) -- town errands from the shopkeepers (after Town/Wild/Gather/Shop); registers onLoaded
startService("StoryService", StoryService.start) -- the main story (after Town/Wild/WildElite/Gather/Shop/WorldDiscovery); registers onLoaded
startService("GearService", GearService.start) -- the Armory: craft + equip special weapons, armor, shields, skins; registers onLoaded
startService("GearIcons", GearIcons.start) -- item pictures for the gear bag that the client cannot build itself (thread "Gauche 6")
startService("GearLootService", GearLootService.start) -- gear drops from open-world monsters + the bag's equip remote (thread "Gauche 5")
startService("WorldBossService", WorldBossService.start) -- the hourly world boss (after the world builders, WildElite and GearLoot)
startService("BossFightService", BossFightService.start) -- Magna 8: boss / pack-leader intros, rage, telegraphed slams, slow-motion deaths
startService("WeaponSkillService", WeaponSkillService.start) -- Gauche 3: weapon skills' rules (Ember Slash stacks / ignite)
startService("ClassSkillService", ClassSkillService.start) -- Gauche 4: level-unlocked class skills + the 2 skill buttons; registers onLoaded
startService("GameAnalytics", GameAnalytics.start) -- Roblox Analytics funnel + first-time events (after Prefs/Errand/Level); registers onLoaded
startService("DailyService", DailyService.start) -- daily login streak reward (after GameAnalytics); registers onLoaded + a remote
startService("TutorialRewardService", TutorialRewardService.start) -- coins + XP at each first-time tutorial step, server-checked proof
startService("RestRegen", RestRegen.start) -- open world: HP refills slowly out of combat (Asta 6)
startService("CameraZoneService", CameraZoneService.start) -- open world: trees fade for the camera (Invisicam), town keeps Zoom
startService("StartOverService", StartOverService.start) -- test-place save reset; registers onLoaded + StartOverRequest
startService("BookService", BookService.start) -- the Legends Book: creatures, places, gear, trophies -> titles (after Shop/WildElite); registers onLoaded + BookTitle
startService("PerfProbeService", PerfProbeService.start) -- real-device frame rate + memory samples from clients, kept for the smoke log (Lucky 3)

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

-- One line naming anything that failed to start (silent when nothing did), right before the remotes
-- go live: that is the moment the list is complete and the moment it starts to matter.
ServiceState.report()

-- Last: only now can clients see the remotes, so no call arrives before the server is ready.
Remotes.publish()

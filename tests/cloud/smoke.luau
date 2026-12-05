--!nocheck
-- Cloud smoke test: runs inside Roblox's cloud on a saved version of the test place
-- (Open Cloud Luau Execution, started by tools/ci/roblox_cloud.py). No Studio, no players.
-- The runner puts `local BOOT = { { "Module", "start" }, ... }` above this file, read from
-- src/server/init.server.luau, so the start order always matches the real game.
--
-- Checks:
--   1. every shared and server module loads without an error
--   2. every Config module returns a table
--   3. the server services start in the game's real order without an error
--   3b. gameplay scenarios: every creature spawns, hits, deaths, heals, the game's own Validator
--   4. the imported models are in the place (a warning only, the game has placeholders)
--   5. a phone performance census of the built world (PERF lines in the log; never fails)
--   6. real-device samples players' clients sent (PHONE lines, PerfProbeService; never fails)
-- Server scripts do not run by themselves in a cloud task, so step 3 starts them here.

-- MAIN_CODE (set by the runner with --main-code): the place holds main's code, not this PR's.
local MAIN_CODE = MAIN_CODE == true
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local passed, failed, warnings = 0, 0, 0
local testStarted = os.clock()
local TIME_BUDGET = 240 -- seconds; the cloud task itself stops at 300
local function pass()
	passed += 1
end
local function failWith(message)
	failed += 1
	print(`FAIL {message}`)
end
local function warnWith(message)
	warnings += 1
	print(`WARN {message}`)
end

-- Runs fn with a time limit. Returns "ok", "timeout" or the error text.
local function within(seconds, fn)
	local done, ok, err = false, true, nil
	local thread = task.spawn(function()
		ok, err = pcall(fn)
		done = true
	end)
	local started = os.clock()
	while not done and os.clock() - started < seconds do
		task.wait(0.05)
	end
	if not done then
		pcall(task.cancel, thread)
		return "timeout"
	end
	return if ok then "ok" else tostring(err)
end

local loaded = {}
local function load(module)
	local name = module:GetFullName()
	local result = within(5, function()
		loaded[module] = require(module)
	end)
	if result == "ok" then
		pass()
	elseif result == "timeout" then
		warnWith(`{name} is still waiting after 5s while loading (needs something only a live game has?)`)
	else
		failWith(`{name} failed to load: {result}`)
	end
end

-- 1 + 2: load every module.
local shared = ReplicatedStorage:FindFirstChild("Shared")
local server = ServerScriptService:FindFirstChild("Server")
if not shared or not server then
	failWith("the place has no ReplicatedStorage.Shared or ServerScriptService.Server (was the code saved?)")
else
	for _, root in { shared, server } do
		for _, module in root:GetDescendants() do
			if module:IsA("ModuleScript") then
				load(module)
			end
		end
	end
	local config = shared:FindFirstChild("Config")
	if config then
		for _, module in config:GetChildren() do
			if module:IsA("ModuleScript") and loaded[module] ~= nil then
				if type(loaded[module]) == "table" then
					pass()
				else
					failWith(`{module.Name} should return a table of numbers, got {typeof(loaded[module])}`)
				end
			end
		end
	end
end

-- 3: start the services in the real order.
local services = server and server:FindFirstChild("Services")
if services then
	for _, step in BOOT do
		local moduleName, method = step[1], step[2]
		local module = services:FindFirstChild(moduleName)
		local api = module and loaded[module]
		if os.clock() - testStarted > TIME_BUDGET then
			warnWith(`time budget used up; {moduleName}.{method}() and later steps were not started`)
			break
		elseif module and api == nil then
			-- Already reported when it failed or timed out while loading; do not count it twice.
			continue
		elseif not module and MAIN_CODE then
			-- PR without a CI place: the BOOT list is the PR's, the code is main's, so a service the PR
			-- adds is not in the place yet. Not this PR's fault; the CI place run checks it for real.
			warnWith(`{moduleName} is new in this PR and not in main's code yet: not started here`)
		elseif MAIN_CODE and type(api) == "table" and type(api[method]) ~= "function" then
			-- Same gap one level down: the module is in main's code, but the method the PR's BOOT list
			-- calls is new in this PR. Not this PR's fault; the CI place run checks it for real.
			warnWith(`{moduleName}.{method}() is new in this PR and not in main's code yet: not started here`)
		elseif type(api) ~= "table" or type(api[method]) ~= "function" then
			failWith(`{moduleName}.{method}() is missing (init.server.luau calls it)`)
		else
			-- a builder the game starts on its own thread (task.spawn) gets more time: stopping it
			-- half way would leave half a world in the census below
			local limit = if step[3] then 30 else 8
			local result = within(limit, function()
				api[method]()
			end)
			if result == "ok" then
				pass()
			elseif result == "timeout" then
				warnWith(`{moduleName}.{method}() is still running after {limit}s`)
			else
				failWith(`{moduleName}.{method}() crashed: {result}`)
			end
		end
	end
end

-- 3b: gameplay scenarios on the real server code, real configs and real models.
-- A cloud task has no players and no physics, so these drive the services directly: no movement, no
-- clicks, nothing keyed to a Player (XP, loot, quests: tests/specs with fakes + the Studio tester).
-- Each scenario is one pass or one FAIL line, and never stops the others.
local function scenario(name, fn)
	if os.clock() - testStarted > TIME_BUDGET then
		warnWith(`scenario "{name}" skipped: time budget used up`)
		return
	end
	local result = within(15, fn)
	if result == "ok" then
		pass()
		print(`SCENARIO ok   {name}`)
	elseif result == "timeout" then
		failWith(`scenario "{name}" did not finish in 15s`)
	else
		failWith(`scenario "{name}": {result}`)
	end
end

local function api(name)
	local module = services and services:FindFirstChild(name)
	local value = module and loaded[module]
	assert(type(value) == "table", `{name} did not load`)
	return value
end

local function waitFor(seconds, check)
	local started = os.clock()
	while os.clock() - started < seconds do
		if check() then
			return true
		end
		task.wait(0.05)
	end
	return check()
end

if services then
	local HealthService, CreatureService
	scenario("health and creature services are running", function()
		HealthService = api("HealthService")
		CreatureService = api("CreatureService")
		assert(not CreatureService.isFrozen(), "creatures are frozen after start")
	end)

	-- a stand-in hero: a plain model with health on the players' team (no Player, no physics)
	local hero
	local function makeHero(at)
		local model = Instance.new("Model")
		model.Name = "CiHero"
		local root = Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Anchored = true
		root.Size = Vector3.new(2, 2, 1)
		root.Position = at
		root.Parent = model
		model.PrimaryPart = root
		model.Parent = workspace
		HealthService.register(model, 100, nil, "Players")
		return model
	end

	local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
	local typeIds = {}
	for typeId in WaveConfig.CreatureTypes do
		table.insert(typeIds, typeId)
	end
	table.sort(typeIds)
	local FAR = Vector3.new(0, 500, 20000) -- far from the town and the zones: nothing else reacts

	scenario(`every creature type spawns with its full health ({#typeIds} types)`, function()
		assert(HealthService and CreatureService, "services missing")
		local problems = {}
		for i, typeId in typeIds do
			local def = WaveConfig.CreatureTypes[typeId]
			local ok, model = pcall(CreatureService.spawn, typeId, FAR + Vector3.new(i * 40, 0, 0), 1, -1, 1, 0)
			if not ok then
				table.insert(problems, `{typeId}: spawn crashed: {model}`)
				continue
			end
			local combatant = model and HealthService.get(model)
			if not model or not model.Parent then
				table.insert(problems, `{typeId}: no model`)
			elseif not combatant then
				table.insert(problems, `{typeId}: has no health`)
			elseif combatant.health ~= math.max(1, math.round(def.MaxHealth)) then
				table.insert(problems, `{typeId}: health {combatant.health}, config says {def.MaxHealth}`)
			elseif combatant.team ~= "Creatures" then
				table.insert(problems, `{typeId}: team {combatant.team}`)
			end
			if model then
				model:Destroy() -- leaves the game tree: HealthService unregisters it
			end
		end
		assert(#problems == 0, table.concat(problems, "; "))
	end)

	scenario("a hero's hit takes the creature's health down by exactly what was dealt", function()
		hero = hero or makeHero(FAR + Vector3.new(0, 0, -30))
		local model = assert(CreatureService.spawn(typeIds[1], FAR, 1, -1, 1, 0), "spawn failed")
		local before = HealthService.get(model).health
		local dealt = HealthService.applyDamage(model, 7, { attacker = hero, actionId = "CiTest", direct = true })
		local after = HealthService.get(model).health
		model:Destroy()
		assert(dealt > 0, `the hit dealt nothing (health {before})`)
		assert(after == before - dealt, `health {before} -> {after}, but {dealt} was dealt`)
	end)

	scenario("a killed creature dies once, tells the game, and leaves no health behind", function()
		hero = hero or makeHero(FAR + Vector3.new(0, 0, -30))
		local model = assert(CreatureService.spawn(typeIds[1], FAR, 1, -1, 1, 0), "spawn failed")
		local deaths = 0
		CreatureService.onCreatureDied(function(creature)
			if creature.model == model then
				deaths += 1
			end
		end)
		local maxHealth = HealthService.get(model).maxHealth
		HealthService.applyDamage(model, maxHealth * 10, { attacker = hero, actionId = "CiTest", direct = true })
		assert(
			waitFor(3, function()
				return deaths > 0
			end),
			"the creature's death was never announced (no kill credit, XP or drops would follow)"
		)
		local combatant = HealthService.get(model)
		assert(not combatant or not combatant.alive, "still alive after a hit 10x its health")
		local again = HealthService.applyDamage(model, 5, { attacker = hero, actionId = "CiTest" })
		assert(again == 0, `a dead creature took {again} more damage`)
		task.wait(0.2)
		assert(deaths == 1, `death announced {deaths} times`)
		if model.Parent then
			model:Destroy()
		end
	end)

	scenario("heroes heal, but never past full health", function()
		hero = hero or makeHero(FAR + Vector3.new(0, 0, -30))
		local c = HealthService.get(hero)
		HealthService.setHealth(hero, 40)
		local healed = HealthService.heal(hero, 1000)
		assert(c.health == c.maxHealth, `health {c.health} of {c.maxHealth} after a big heal`)
		assert(healed == c.maxHealth - 40, `heal reported {healed}`)
	end)

	scenario("a creature's damage reaches a hero", function()
		hero = hero or makeHero(FAR + Vector3.new(0, 0, -30))
		local model = assert(CreatureService.spawn(typeIds[1], FAR, 1, -1, 1, 0), "spawn failed")
		HealthService.setHealth(hero, HealthService.get(hero).maxHealth)
		local before = HealthService.get(hero).health
		local dealt = HealthService.applyDamage(hero, 5, { attacker = model, actionId = "CiTest" })
		model:Destroy()
		assert(
			dealt > 0 and HealthService.get(hero).health == before - dealt,
			`dealt {dealt}, health {before} -> {HealthService.get(hero).health}`
		)
	end)

	scenario("the game's own config and model checks (Validator)", function()
		local count = api("Validator").run(api("ArenaService").ROOM_COUNT)
		if type(count) == "number" and count > 0 then
			warnWith(`Validator found {count} config/model problems (its WARN lines are in the log above)`)
		end
	end)

	if hero then
		hero:Destroy()
	end
end

-- 4: imported models (kept from the place, not from Rojo).
local models = ServerStorage:FindFirstChild("Models")
if models and #models:GetChildren() > 0 then
	pass()
else
	warnWith("ServerStorage.Models is missing or empty: creatures and gear will show placeholders")
end

-- 5: phone performance census (numbers only, never fails). The world is built by code, so this is
-- the one place its real size can be read without Studio. Server-built content only: client weather,
-- town life and monsters (camps spawn only near players) are not in it.
local CENSUS_WAIT = 12 -- seconds: late builders (shops, trader, dressing) finish first
if os.clock() - testStarted < TIME_BUDGET - CENSUS_WAIT - 5 then
	local censusOk, censusErr = pcall(function()
		task.wait(CENSUS_WAIT)
		local function blank()
			return {
				parts = 0,
				meshes = 0,
				unions = 0,
				shadows = 0,
				lights = 0,
				lightShadows = 0,
				emitters = 0,
				particles = 0,
				sounds = 0,
				loops = 0,
				highlights = 0,
				beams = 0,
				decals = 0,
				surfaces = 0,
				humanoids = 0,
				instances = 0,
			}
		end
		local function add(c, d)
			c.instances += 1
			if d:IsA("BasePart") then
				c.parts += 1
				if d:IsA("MeshPart") then
					c.meshes += 1
				elseif d:IsA("UnionOperation") then
					c.unions += 1
				end
				if d.CastShadow and d.Transparency < 1 then
					c.shadows += 1
				end
			elseif d:IsA("Light") then
				c.lights += 1
				if d.Enabled and d.Shadows then
					c.lightShadows += 1
				end
			elseif d:IsA("ParticleEmitter") then
				c.emitters += 1
				if d.Enabled then
					c.particles += d.Rate * d.Lifetime.Max -- particles alive at once, roughly
				end
			elseif d:IsA("Sound") then
				c.sounds += 1
				if d.Looped then
					c.loops += 1
				end
			elseif d:IsA("Highlight") then
				c.highlights += 1
			elseif d:IsA("Beam") or d:IsA("Trail") then
				c.beams += 1
			elseif d:IsA("Decal") or d:IsA("Texture") then
				c.decals += 1
			elseif d:IsA("SurfaceAppearance") then
				c.surfaces += 1
			elseif d:IsA("Humanoid") then
				c.humanoids += 1
			end
		end
		local function line(name, c)
			return string.format(
				"PERF %-16s inst %6d | parts %5d (mesh %4d, union %3d) shadow %5d | lights %3d (shadow %2d) | emitters %3d ~%4d live | sounds %3d (loop %2d) | highlight %2d beam %2d decal %3d sa %2d hum %2d",
				name,
				c.instances,
				c.parts,
				c.meshes,
				c.unions,
				c.shadows,
				c.lights,
				c.lightShadows,
				c.emitters,
				math.floor(c.particles),
				c.sounds,
				c.loops,
				c.highlights,
				c.beams,
				c.decals,
				c.surfaces,
				c.humanoids
			)
		end
		local total = blank()
		local rows = {}
		for _, child in workspace:GetChildren() do
			if child:IsA("Terrain") or child:IsA("Camera") then
				continue
			end
			local c = blank()
			add(c, child)
			add(total, child)
			for _, d in child:GetDescendants() do
				add(c, d)
				add(total, d)
			end
			table.insert(rows, { name = child.Name, c = c })
		end
		table.sort(rows, function(a, b)
			return a.c.parts > b.c.parts
		end)
		for _, row in rows do
			if row.c.instances >= 20 then
				print(line(row.name, row.c))
			end
		end
		print(line("TOTAL", total))
		-- some settings are not readable from a cloud task script: each one is tried on its own
		local function read(instance, property)
			local ok, value = pcall(function()
				return instance[property]
			end)
			return if ok then tostring(value) else "?"
		end
		local lighting = game:GetService("Lighting")
		print(
			`PERF settings: StreamingEnabled={read(workspace, "StreamingEnabled")} Technology={read(
				lighting,
				"Technology"
			)} GlobalShadows={read(lighting, "GlobalShadows")}`
		)
	end)
	if not censusOk then
		print(`PERF census skipped: {censusErr}`)
	end
end

-- 6: real-device numbers (Lucky 3). Players' clients send one sample a minute (client PerfProbe);
-- the live servers keep the newest in a DataStore. Printed here so they can be read without a phone.
-- within(): a DataStore call that never answers in a cloud task must not use up the task's time
local probeResult = if os.clock() - testStarted > TIME_BUDGET
	then "skipped (time budget used up)"
	else within(20, function()
		local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)
		local Probe = PerfConfig.Probe
		local store = game:GetService("DataStoreService"):GetDataStore(Probe.StoreName)
		local list = store:GetAsync(Probe.Key)
		if type(list) ~= "table" or #list == 0 then
			print("PHONE no samples yet (play the published test place for 2+ minutes)")
			return
		end
		local byDevice = {}
		for _, r in list do
			local d = byDevice[r.d] or { n = 0, fps = 0, low = math.huge, mem = 0, hitches = 0 }
			byDevice[r.d] = d
			d.n += 1
			d.fps += r.f
			d.low = math.min(d.low, r.l)
			d.mem = math.max(d.mem, r.m)
			d.hitches += r.h
		end
		for name, d in byDevice do
			print(
				string.format(
					"PHONE summary %-6s %3d samples | avg %.0f fps | worst 5%%-low %.0f fps | max memory %d MB | %.1f hitches/min",
					name,
					d.n,
					d.fps / d.n,
					d.low,
					d.mem,
					d.hitches / d.n
				)
			)
		end
		for i = math.max(1, #list - 24), #list do
			local r = list[i]
			print(
				string.format(
					"PHONE %s v%d %-6s %4dpx q%-2d | %5.1f fps (5%% low %5.1f) %3d hitches | %5d MB %6d parts | %d players | %s",
					os.date("!%m-%d %H:%M", r.t),
					r.v,
					r.d,
					r.w,
					r.q,
					r.f,
					r.l,
					r.h,
					r.m,
					r.p,
					r.n,
					r.z
				)
			)
		end
	end)
if probeResult ~= "ok" then
	print(`PHONE samples not readable here: {probeResult}`)
end

print(`cloud smoke: {passed} passed, {failed} failed, {warnings} warnings`)
return { passed = passed, failed = failed, warnings = warnings }

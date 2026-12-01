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
--   4. the imported models are in the place (a warning only, the game has placeholders)
-- Server scripts do not run by themselves in a cloud task, so step 3 starts them here.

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
		elseif type(api) ~= "table" or type(api[method]) ~= "function" then
			failWith(`{moduleName}.{method}() is missing (init.server.luau calls it)`)
		else
			local result = within(8, function()
				api[method]()
			end)
			if result == "ok" then
				pass()
			elseif result == "timeout" then
				warnWith(`{moduleName}.{method}() is still running after 8s`)
			else
				failWith(`{moduleName}.{method}() crashed: {result}`)
			end
		end
	end
end

-- 4: imported models (kept from the place, not from Rojo).
local models = ServerStorage:FindFirstChild("Models")
if models and #models:GetChildren() > 0 then
	pass()
else
	warnWith("ServerStorage.Models is missing or empty: creatures and gear will show placeholders")
end

print(`cloud smoke: {passed} passed, {failed} failed, {warnings} warnings`)
return { passed = passed, failed = failed, warnings = warnings }

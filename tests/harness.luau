--!nocheck
-- Test harness: loads the game's Luau modules OUTSIDE Roblox Studio with Lune (https://lune-org.github.io).
-- It fakes the few engine pieces the tested modules touch: game:GetService, script / require by path,
-- Players, attributes, Instance.new for plain folders and values, os.clock (controllable), warn capture.
-- Roblox data types (Vector3, CFrame, Color3, Enum, ...) come from Lune's own @lune/roblox.
-- Run every spec: `lune run tests/run` from the project folder.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Harness = {}

-- ── fake instances ─────────────────────────────────────────────────────

local Instance = {}
Instance.__index = function(self, key)
	local method = Instance[key]
	if method ~= nil then
		return method
	end
	local props = rawget(self, "_props")
	if props[key] ~= nil then
		return props[key]
	end
	return rawget(self, "_children")[key]
end
Instance.__newindex = function(self, key, value)
	local props = rawget(self, "_props")
	if key == "Parent" then
		local old = props.Parent
		if old and type(old) == "table" and rawget(old, "_children") then
			rawget(old, "_children")[props.Name] = nil
		end
		if value and type(value) == "table" and rawget(value, "_children") then
			rawget(value, "_children")[props.Name] = self
		end
	end
	props[key] = value
end

function Harness.instance(className: string, props: { [string]: any }?)
	local self =
		setmetatable({ _props = { ClassName = className, Name = className }, _children = {}, _attrs = {} }, Instance)
	for key, value in props or {} do
		self[key] = value
	end
	return self
end

function Instance:FindFirstChild(name: string)
	return rawget(self, "_children")[name]
end
function Instance:WaitForChild(name: string)
	return rawget(self, "_children")[name]
end
function Instance:GetChildren()
	local list = {}
	for _, child in rawget(self, "_children") do
		table.insert(list, child)
	end
	return list
end
function Instance:IsA(className: string): boolean
	return rawget(self, "_props").ClassName == className
end
function Instance:SetAttribute(name: string, value: any)
	rawget(self, "_attrs")[name] = value
end
function Instance:GetAttribute(name: string): any
	return rawget(self, "_attrs")[name]
end
function Instance:Destroy()
	self.Parent = nil
end

-- ── signals ────────────────────────────────────────────────────────────

local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return {
				Disconnect = function()
					local i = table.find(handlers, fn)
					if i then
						table.remove(handlers, i)
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(handlers) do
				fn(...)
			end
		end,
	}
end
Harness.signal = signal

-- ── clock ──────────────────────────────────────────────────────────────

local clock = 1000
function Harness.advance(seconds: number)
	clock += seconds
end
local fakeOs = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })

-- ── services ───────────────────────────────────────────────────────────

local Players = Harness.instance("Players", { Name = "Players" })
local playerAdded, playerRemoving = signal(), signal()
local playerList = {}
rawget(Players, "_props").PlayerAdded = playerAdded
rawget(Players, "_props").PlayerRemoving = playerRemoving
function Players:GetPlayers()
	return table.clone(playerList)
end
function Players:GetPlayerByUserId(userId: number)
	for _, player in playerList do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end

local friends: { [string]: boolean } = {}
local nextUserId = 100

-- Adds a fake player to the server. Fires PlayerAdded.
-- userId: optional, to join again as the same account (a rejoin).
function Harness.addPlayer(name: string, userId: number?)
	nextUserId += 1
	local player = Harness.instance("Player", { Name = name, DisplayName = name, UserId = userId or nextUserId })
	function player:Kick(message: string?)
		rawget(self, "_props").Kicked = message or ""
	end
	function player:IsFriendsWith(userId: number): boolean
		return friends[`{self.UserId}:{userId}`] == true or friends[`{userId}:{self.UserId}`] == true
	end
	player.Parent = Players
	table.insert(playerList, player)
	playerAdded:Fire(player)
	return player
end

function Harness.removePlayer(player)
	local i = table.find(playerList, player)
	if i then
		table.remove(playerList, i)
	end
	playerRemoving:Fire(player)
	player.Parent = nil
end

function Harness.makeFriends(a, b)
	friends[`{a.UserId}:{b.UserId}`] = true
end

local studio = false
function Harness.setStudio(on: boolean)
	studio = on
end
local RunService = Harness.instance("RunService", { Name = "RunService" })
function RunService:IsStudio()
	return studio
end
function RunService:IsServer()
	return true
end
function RunService:IsClient()
	return false
end

local workspaceFake = Harness.instance("Workspace", { Name = "Workspace" })
function workspaceFake:GetServerTimeNow()
	return clock
end

-- A folder of the project mapped onto a Roblox path (script.Parent.X, ReplicatedStorage.Shared.X).
local PathNode = {}
local function pathNode(path: string, instance)
	return setmetatable({ _path = path, _instance = instance }, PathNode)
end
PathNode.__index = function(self, key)
	if PathNode[key] then
		return PathNode[key]
	end
	if key == "Parent" then
		return pathNode(string.match(rawget(self, "_path"), "^(.*)/[^/]+$") or "", nil)
	elseif key == "Name" then
		return string.match(rawget(self, "_path"), "([^/]+)$")
	end
	return pathNode(`{rawget(self, "_path")}/{key}`, nil)
end
function PathNode:WaitForChild(name: string)
	return self[name]
end
function PathNode:FindFirstChild(name: string)
	return self[name]
end

local ReplicatedStorage = Harness.instance("ReplicatedStorage", { Name = "ReplicatedStorage" })
rawget(ReplicatedStorage, "_children").Shared = pathNode("src/shared")
local ServerScriptService = Harness.instance("ServerScriptService", { Name = "ServerScriptService" })
rawget(ServerScriptService, "_children").Server = pathNode("src/server")
local ServerStorage = Harness.instance("ServerStorage", { Name = "ServerStorage" })

local services = {
	Players = Players,
	ReplicatedStorage = ReplicatedStorage,
	ServerScriptService = ServerScriptService,
	ServerStorage = ServerStorage,
	RunService = RunService,
	Workspace = workspaceFake,
}
Harness.services = services

local closeHandlers = {}
Harness.closeHandlers = closeHandlers -- game:BindToClose callbacks, so a spec can "shut the server down"
local game = {
	JobId = "harness-job",
	PlaceId = 0,
	BindToClose = function(_, fn)
		table.insert(closeHandlers, fn)
	end,
	GetService = function(_, name: string)
		local service = services[name]
		if not service then
			services[name] = Harness.instance(name, { Name = name })
			service = services[name]
		end
		return service
	end,
}

-- ── require ────────────────────────────────────────────────────────────

local mocks: { [string]: any } = {}
local cache: { [string]: any } = {}
local warnings: { string } = {}
Harness.warnings = warnings

local function resolve(path: string): (string?, string?)
	for _, candidate in { `{path}.luau`, `{path}.lua`, `{path}/init.luau`, `{path}/init.lua` } do
		if fs.isFile(candidate) then
			-- script = the module itself; for an init file that is its folder
			local scriptPath = if string.find(candidate, "/init%.luau?$") then path else path
			return candidate, scriptPath
		end
	end
	return nil, nil
end

-- Replaces a module (by project path without extension, e.g. "src/server/Services/Remotes").
function Harness.mock(path: string, value: any)
	mocks[path] = value
end

local requireModule
local function makeEnv(scriptPath: string)
	local env = {
		game = game,
		workspace = workspaceFake,
		script = pathNode(scriptPath),
		require = requireModule,
		task = task,
		os = fakeOs,
		Instance = { new = Harness.instance },
		warn = function(...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			table.insert(warnings, table.concat(parts, " "))
		end,
		print = function() end, -- keep test output clean
	}
	for key, value in roblox do
		if type(key) == "string" and string.match(key, "^%u") and key ~= "Instance" then
			env[key] = value
		end
	end
	return env
end

requireModule = function(target: any): any
	local path = if type(target) == "table" and rawget(target, "_path") then rawget(target, "_path") else nil
	if not path then
		error(`harness: cannot require {tostring(target)}`, 2)
	end
	if mocks[path] ~= nil then
		return mocks[path]
	end
	if cache[path] ~= nil then
		return cache[path]
	end
	local file, scriptPath = resolve(path)
	if not file then
		error(`harness: no module at {path}`, 2)
	end
	local source = fs.readFile(file)
	local chunk = luau.load(luau.compile(source), { debugName = file, environment = makeEnv(scriptPath :: string) })
	local result = chunk()
	cache[path] = result
	return result
end

-- Loads a project module by path ("src/shared/Config/WaveConfig").
function Harness.require(path: string): any
	return requireModule(pathNode(path))
end

-- Forget loaded modules, mocks, players, warnings and attributes (between specs).
function Harness.reset()
	table.clear(cache)
	table.clear(mocks)
	table.clear(warnings)
	table.clear(playerList)
	table.clear(friends)
	table.clear(rawget(ReplicatedStorage, "_attrs"))
	table.clear(closeHandlers)
	studio = false
end

-- ── tiny test framework ────────────────────────────────────────────────

local results = { passed = 0, failed = 0, failures = {} }
Harness.results = results
local currentSuite = ""

function Harness.describe(name: string, body: () -> ())
	currentSuite = name
	body()
end

function Harness.it(name: string, body: () -> ())
	local ok, err = pcall(body)
	if ok then
		results.passed += 1
	else
		results.failed += 1
		table.insert(results.failures, `{currentSuite} > {name}\n    {err}`)
	end
end

function Harness.expect(value: any)
	return {
		toBe = function(expected: any)
			if value ~= expected then
				error(`expected {tostring(expected)}, got {tostring(value)}`, 2)
			end
		end,
		toBeTruthy = function()
			if not value then
				error(`expected a truthy value, got {tostring(value)}`, 2)
			end
		end,
		toBeFalsy = function()
			if value then
				error(`expected a falsy value, got {tostring(value)}`, 2)
			end
		end,
		toBeNear = function(expected: number, tolerance: number?)
			if type(value) ~= "number" or math.abs(value - expected) > (tolerance or 1e-6) then
				error(`expected about {expected}, got {tostring(value)}`, 2)
			end
		end,
	}
end

function Harness.fail(message: string)
	error(message, 2)
end

return Harness

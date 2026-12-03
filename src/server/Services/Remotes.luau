--!strict
-- The one place that creates and owns all RemoteEvents / RemoteFunctions.
-- Every incoming call passes the rate limit and the handler's validator before the handler runs.
-- Clients send intents; handlers on the server decide what actually happens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerService = require(script.Parent.PlayerService)
local RateLimiter = require(script.Parent.RateLimiter)
local ServiceState = require(script.Parent.ServiceState)

-- A validator receives the raw client arguments and returns true only if all are acceptable.
export type Validator = (...any) -> boolean

local Remotes = {}

-- Which service registered each handler. Captured without any call site saying so: handlers are
-- registered inside their service's start(), and init.server runs that inside
-- ServiceState.beginStart(name). If that service then throws, its handlers refuse.
local owners: { [string]: string? } = {}
local events: { [string]: RemoteEvent } = {}
local functions: { [string]: RemoteFunction } = {}
local handled: { [string]: boolean } = {}
local folder: Folder? = nil
local initialized = false
local published = false

local function reject(player: Player, name: string, reason: string)
	if RunService:IsStudio() then
		warn(`Remotes: rejected "{name}" from {player.Name}: {reason}`)
	end
end

local function passes(player: Player, name: string, validator: Validator, ...: any): boolean
	-- A call queued while the player was leaving must not recreate rate-limit state after cleanup.
	if player.Parent == nil or PlayerService.getState(player) == nil then
		reject(player, name, "player not registered (leaving, or server not started)")
		return false
	end
	-- Its service's start() threw, so this handler may be half-built: refuse instead of guessing.
	-- Better a refused call than a handler writing player data it never finished setting up.
	if ServiceState.failed(owners[name]) then
		reject(player, name, `its service ({owners[name]}) failed to start`)
		return false
	end
	local spec = NetworkConfig.Remotes[name]
	if not RateLimiter.allow(player, name, spec.MaxRequests, spec.WindowSeconds) then
		reject(player, name, "rate limit")
		return false
	end
	if not validator(...) then
		reject(player, name, "invalid arguments")
		return false
	end
	return true
end

-- Runs checks + handler protected. Errors are logged on the server only; the client never sees them.
local function runProtected(
	player: Player,
	name: string,
	validator: Validator,
	handler: (Player, ...any) -> any,
	...: any
): any
	local ok, result = pcall(function(...: any): any
		if passes(player, name, validator, ...) then
			return handler(player, ...)
		end
		return nil
	end, ...)
	if not ok then
		warn(`Remotes: handler for "{name}" failed (player {player.Name}): {result}`)
		return nil
	end
	return result
end

local function claim(name: string)
	assert(initialized, "Remotes: call init() first")
	assert(not handled[name], `Remotes: "{name}" already has a handler`)
	handled[name] = true
	owners[name] = ServiceState.currentName() -- nil outside a service start (nothing to refuse for)
end

-- Removes the orphan remotes listed in NetworkConfig.Orphans from the place (an old ReplicatedStorage
-- "Remotes" folder no script in src/ handles). Only the listed names go; the folder goes too once it is
-- empty. One log line names what was removed and anything unexpected that was kept.
local function removeOrphans()
	local spec = NetworkConfig.Orphans
	local legacy = ReplicatedStorage:FindFirstChild(spec.FolderName)
	if not legacy then
		return
	end
	local removed: { string } = {}
	for _, name in spec.Names do
		local orphan = legacy:FindFirstChild(name)
		while orphan and (orphan:IsA("RemoteEvent") or orphan:IsA("RemoteFunction")) do
			table.insert(removed, `{name} ({orphan.ClassName})`)
			orphan:Destroy()
			orphan = legacy:FindFirstChild(name)
		end
	end
	local kept: { string } = {}
	for _, child in legacy:GetChildren() do
		table.insert(kept, child.Name)
	end
	if #kept == 0 and legacy:IsA("Folder") then
		legacy:Destroy()
	end
	local where = `ReplicatedStorage.{spec.FolderName}`
	if #removed > 0 then
		print(`[Remotes] removed {#removed} orphan remote(s) from {where}: {table.concat(removed, ", ")}`)
	end
	if #kept > 0 then
		warn(`[Remotes] {where} still holds {#kept} unlisted item(s), left alone: {table.concat(kept, ", ")}`)
	end
end

-- Creates every remote listed in NetworkConfig, hidden from clients for now.
-- Call once, before any handler is registered.
function Remotes.init()
	assert(not initialized, "Remotes: init() called twice")
	local newFolder = Instance.new("Folder")
	newFolder.Name = NetworkConfig.FolderName

	for name, spec in NetworkConfig.Remotes do
		if spec.Kind == "Event" then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = newFolder
			events[name] = remote
			if spec.MaxRequests == 0 then
				-- Server -> client only: drain client fires silently so the queue never fills.
				remote.OnServerEvent:Connect(function() end)
			end
		else
			local remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = newFolder
			functions[name] = remote
			if spec.MaxRequests == 0 then
				remote.OnServerInvoke = function(): any
					return nil
				end
			end
		end
	end

	folder = newFolder
	initialized = true
	removeOrphans()
end

-- Makes the remotes visible to clients. Call last, once every service has started,
-- so a client's first call can never arrive before the server is ready (clients wait for the folder).
function Remotes.publish()
	assert(initialized and folder, "Remotes: call init() first")
	assert(not published, "Remotes: publish() called twice")
	-- A leftover folder with our name (e.g. from other content in the place) would make clients
	-- bind to the wrong remotes. Refuse loudly instead of guessing.
	local existing = ReplicatedStorage:FindFirstChild(NetworkConfig.FolderName)
	if existing then
		error(
			`Remotes: ReplicatedStorage already has a "{NetworkConfig.FolderName}" ({existing.ClassName}).`
				.. " Remove or rename it in the place; remotes NOT published."
		)
	end
	published = true
	folder.Parent = ReplicatedStorage
end

-- Client -> server event. handler runs only for valid, non-throttled calls.
function Remotes.onEvent(name: string, validator: Validator, handler: (player: Player, ...any) -> ())
	claim(name)
	local remote = events[name]
	assert(remote, `Remotes: "{name}" is not an Event in NetworkConfig`)
	assert(NetworkConfig.Remotes[name].MaxRequests > 0, `Remotes: "{name}" is server -> client only`)
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		runProtected(player, name, validator, handler, ...)
	end)
end

-- Client -> server request with an answer. Rejected calls return nil.
function Remotes.onInvoke(name: string, validator: Validator, handler: (player: Player, ...any) -> any)
	claim(name)
	local remote = functions[name]
	assert(remote, `Remotes: "{name}" is not a Function in NetworkConfig`)
	remote.OnServerInvoke = function(player: Player, ...: any): any
		return runProtected(player, name, validator, handler, ...)
	end
end

-- Server -> one client.
function Remotes.fireClient(name: string, player: Player, ...: any)
	local remote = events[name]
	assert(remote, `Remotes: "{name}" is not an Event in NetworkConfig`)
	remote:FireClient(player, ...)
end

-- Server -> every client.
function Remotes.fireAll(name: string, ...: any)
	local remote = events[name]
	assert(remote, `Remotes: "{name}" is not an Event in NetworkConfig`)
	remote:FireAllClients(...)
end

return Remotes

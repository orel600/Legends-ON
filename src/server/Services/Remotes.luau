--!strict
-- The one place that creates and owns all RemoteEvents / RemoteFunctions.
-- Every incoming call passes the rate limit and the handler's validator before the handler runs.
-- Clients send intents; handlers on the server decide what actually happens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local PlayerService = require(script.Parent.PlayerService)
local RateLimiter = require(script.Parent.RateLimiter)

-- A validator receives the raw client arguments and returns true only if all are acceptable.
export type Validator = (...any) -> boolean

local Remotes = {}

local events: { [string]: RemoteEvent } = {}
local functions: { [string]: RemoteFunction } = {}
local handled: { [string]: boolean } = {}
local initialized = false

local function reject(player: Player, name: string, reason: string)
	if RunService:IsStudio() then
		warn(`Remotes: rejected "{name}" from {player.Name}: {reason}`)
	end
end

local function passes(player: Player, name: string, validator: Validator, ...: any): boolean
	-- A call queued while the player was leaving must not recreate rate-limit state after cleanup.
	if player.Parent == nil or PlayerService.getState(player) == nil then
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
end

-- Creates every remote listed in NetworkConfig. Call once, before any handler is registered.
function Remotes.init()
	assert(not initialized, "Remotes: init() called twice")
	local folder = Instance.new("Folder")
	folder.Name = NetworkConfig.FolderName

	for name, spec in NetworkConfig.Remotes do
		if spec.Kind == "Event" then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
			events[name] = remote
		else
			local remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = folder
			functions[name] = remote
		end
	end

	folder.Parent = ReplicatedStorage
	initialized = true
end

-- Client -> server event. handler runs only for valid, non-throttled calls.
function Remotes.onEvent(name: string, validator: Validator, handler: (player: Player, ...any) -> ())
	claim(name)
	local remote = events[name]
	assert(remote, `Remotes: "{name}" is not an Event in NetworkConfig`)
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

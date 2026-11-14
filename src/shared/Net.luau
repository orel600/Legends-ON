--!strict
-- Client-side access to the remotes the server created.
-- The client only sends intents through these; the server decides every outcome.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkConfig = require(script.Parent.Config.NetworkConfig)

local Net = {}

local function getFolder(): Instance
	local folder = ReplicatedStorage:WaitForChild(NetworkConfig.FolderName, NetworkConfig.ClientWaitSeconds)
	assert(folder, `Net: folder "{NetworkConfig.FolderName}" not found; is the server running?`)
	return folder
end

local function getRemote(name: string, className: string): Instance
	assert(NetworkConfig.Remotes[name], `Net: unknown remote "{name}" (add it to NetworkConfig)`)
	local remote = getFolder():WaitForChild(name, NetworkConfig.ClientWaitSeconds)
	assert(remote and remote:IsA(className), `Net: remote "{name}" missing or not a {className}`)
	return remote
end

function Net.getEvent(name: string): RemoteEvent
	return getRemote(name, "RemoteEvent") :: RemoteEvent
end

function Net.getFunction(name: string): RemoteFunction
	return getRemote(name, "RemoteFunction") :: RemoteFunction
end

return Net

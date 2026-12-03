--!strict
-- Which services started and which did not (server only).
--
-- init.server wraps every X.start() so one failure cannot take the chain down (and above all cannot
-- stop PlayerData at the end of it). That guard kept the server alive, but a service whose start()
-- threw HALFWAY is still half-built: it may already have registered its remotes, its onLoaded
-- callback or its hooks before the error, and those then run against state that was never finished.
-- This module records the failures so that half-built handlers can refuse instead of guessing.
--
-- The owner of a handler is captured WITHOUT the call sites saying anything: start() runs inside
-- beginStart(name) ... endStart(), so anything registered during it (Remotes.onEvent, for one) can
-- ask who is starting right now and remember it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServiceState = {}

-- Readable in Studio and by clients: UNSET while every service is fine, and a comma-separated list
-- of names once something has failed. QA reads it instead of scrolling the log.
ServiceState.Attribute = "ServerFailedServices"

local failed: { [string]: string } = {} -- name -> the error it threw
local order: { string } = {} -- failures in the order they happened
local starting: string? = nil

local function publish()
	ReplicatedStorage:SetAttribute(ServiceState.Attribute, table.concat(order, ", "))
end

-- The service whose start() is running right now, or nil outside a start.
function ServiceState.currentName(): string?
	return starting
end

function ServiceState.beginStart(name: string)
	starting = name
end

function ServiceState.endStart()
	starting = nil
end

function ServiceState.markFailed(name: string, err: string)
	if failed[name] then
		return
	end
	failed[name] = err
	table.insert(order, name)
	publish()
end

-- True when this service's start() threw. A handler that belongs to it should refuse.
function ServiceState.failed(name: string?): boolean
	return name ~= nil and failed[name] ~= nil
end

-- One line after the whole chain has started: silence when nothing failed, so the only time this
-- prints is the time it matters.
function ServiceState.report()
	if #order == 0 then
		return
	end
	warn(`[Server] {#order} service(s) FAILED to start and their remotes now refuse: {table.concat(order, ", ")}`)
	for _, name in order do
		warn(`[Server]   {name}: {failed[name]}`)
	end
end

return ServiceState

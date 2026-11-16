--!strict
-- Player lifecycle: one state table per player while they are in the server.
-- Other systems hook in with onJoin / onLeave instead of listening to Players directly,
-- so join order and cleanup stay in one place.

local Players = game:GetService("Players")

export type PlayerState = {
	joinedAt: number,
	-- Each system keeps its per-player data under its own key, e.g. state.systems.Inventory.
	systems: { [string]: any },
}

type JoinCallback = (player: Player, state: PlayerState) -> ()
type LeaveCallback = (player: Player, state: PlayerState) -> ()

local PlayerService = {}

local states: { [Player]: PlayerState } = {}
local joinCallbacks: { JoinCallback } = {}
local leaveCallbacks: { LeaveCallback } = {}
local started = false

local function runSafely(label: string, callback: (...any) -> ...any, ...: any)
	local ok, err = pcall(callback, ...)
	if not ok then
		warn(`PlayerService: {label} callback failed: {err}`)
	end
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	local state: PlayerState = { joinedAt = os.time(), systems = {} }
	states[player] = state
	for _, callback in joinCallbacks do
		runSafely("join", callback, player, state)
	end
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	if not state then
		return
	end
	for _, callback in leaveCallbacks do
		runSafely("leave", callback, player, state)
	end
	states[player] = nil
end

-- Register before start() so every player, including the first, is seen.
function PlayerService.onJoin(callback: JoinCallback)
	assert(not started, "PlayerService: register onJoin before start()")
	table.insert(joinCallbacks, callback)
end

-- Runs when a player leaves, and for everyone still here at shutdown.
-- Not awaited at shutdown: track your own yielding work there (see the note in start()).
function PlayerService.onLeave(callback: LeaveCallback)
	assert(not started, "PlayerService: register onLeave before start()")
	table.insert(leaveCallbacks, callback)
end

-- Returns nil if the player has not joined yet or already left.
function PlayerService.getState(player: Player): PlayerState?
	return states[player]
end

function PlayerService.getPlayers(): { Player }
	local list = {}
	for player in states do
		table.insert(list, player)
	end
	return list
end

function PlayerService.start()
	assert(not started, "PlayerService: start() called twice")
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Players who joined before this script ran (common in Studio play tests).
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	-- On shutdown, run leave callbacks for everyone still here, in parallel so one slow player
	-- does not eat the shutdown time of the others.
	-- NOTE: onLeave callbacks are NOT awaited at shutdown. A system that needs shutdown time
	-- (saving, releasing) must track its own work and wait in its own BindToClose, as PlayerData does.
	game:BindToClose(function()
		for player in states do
			task.spawn(onPlayerRemoving, player)
		end
	end)
end

return PlayerService

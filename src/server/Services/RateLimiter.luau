--!strict
-- Per-player, per-remote fixed-window rate limit.
-- The limits themselves live in NetworkConfig; this module only counts.

local RateLimiter = {}

type Window = { startedAt: number, count: number }

-- windows[player][remoteName] = current window
local windows: { [Player]: { [string]: Window } } = {}

-- Returns true if the call is allowed, false if the player is over the limit.
function RateLimiter.allow(player: Player, remoteName: string, maxRequests: number, windowSeconds: number): boolean
	local now = os.clock()
	local perPlayer = windows[player]
	if not perPlayer then
		perPlayer = {}
		windows[player] = perPlayer
	end

	local window = perPlayer[remoteName]
	if not window or now - window.startedAt >= windowSeconds then
		perPlayer[remoteName] = { startedAt = now, count = 1 }
		return true
	end

	if window.count >= maxRequests then
		return false
	end
	window.count += 1
	return true
end

-- Called when a player leaves so nothing is kept for them.
function RateLimiter.clear(player: Player)
	windows[player] = nil
end

return RateLimiter

--!nocheck
-- QUINN 2.12.2026. Duplicate-reward probe, run from a CLIENT test window (execute_luau, "Client")
-- for a player who has not claimed today. Fires DailyClaim 6 times in one frame plus a forged arg.
-- Expected (measured 2.12): coins rise ONCE by the day's reward (25 on day 1), DailyClaimable = false,
-- server log shows "rejected DailyClaim ... rate limit" / "invalid arguments" for the extras.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer
local coins0 = me:GetAttribute("Coins")
for _ = 1, 6 do
	remotes.DailyClaim:FireServer()
end
task.wait(2)
local afterSpam = me:GetAttribute("Coins")
remotes.DailyClaim:FireServer(9999)
task.wait(1)
return {
	coinsBefore = coins0,
	coinsAfterSpam = afterSpam,
	coinsAfterForged = me:GetAttribute("Coins"),
	claimable = me:GetAttribute("DailyClaimable"),
}

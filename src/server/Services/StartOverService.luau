--!strict
-- "Start over" (DANA fresh-eyes-note, 2.12): resets ONE player's saved data to the template, so a
-- weekly fresh-eyes session can start from zero without a debug command. Server only decides.
--
-- Two deliberate steps, both server-checked:
--   client -> ("Ask")             -> server answers { kind = "Token", token, seconds }, or "Refused"
--   client -> ("Confirm", token)  -> server resets the SAVED data and disconnects the player
-- The token is made here, kept here, used once and never read from the client's claim beyond the
-- comparison, so a single forged "Confirm" cannot erase anything: it needs a token this server
-- issued to that player seconds earlier, and the player must pass every check in `permitted`.
--
-- WHY IT KICKS INSTEAD OF RESETTING IN PLACE: 25 services build their own state from the save in
-- PlayerData.onLoaded and keep it in memory (level, gear, perks, stats, story...). Replacing the
-- live table would leave every one of them holding the old player, which is a worse bug than the
-- one this fixes. Writing the template to the SAVED record and disconnecting makes the next join
-- an ordinary first-time join, through the code path that already works.
--
-- Who may use it, and why the gate is the player and not the place: StartOverConfig.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StartOverConfig = require(ReplicatedStorage.Shared.Config.StartOverConfig)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local WaveDirector = require(script.Parent.WaveDirector)

local StartOverService = {}

type Pending = { token: string, expiresAt: number }

local pending: { [Player]: Pending } = {}
local askedAt: { [Player]: number } = {}

-- May this player use the button at all? The reason is logged on the server, never sent on, so a
-- stranger who pokes the remote learns nothing from the answer.
local function permitted(player: Player): (boolean, string)
	if not StartOverConfig.Enabled then
		return false, "StartOverConfig.Enabled is false"
	end
	if RunService:IsStudio() then
		return true, ""
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true, "" -- the owner of the experience
	end
	if table.find(StartOverConfig.AllowedUserIds, player.UserId) then
		return true, ""
	end
	return false, "not the owner and not in StartOverConfig.AllowedUserIds"
end

local function tell(player: Player, payload: { [string]: any })
	Remotes.fireClient("StartOverState", player, payload)
end

local function refuse(player: Player, message: string, logged: string)
	warn(`[StartOver] refused {player.Name} ({player.UserId}): {logged}`)
	tell(player, { kind = "Refused", message = message })
end

-- Step 1: hand out a one-time token, which the confirmation must come back with.
local function onAsk(player: Player)
	local ok, why = permitted(player)
	if not ok then
		refuse(player, "This button is not available here.", why)
		return
	end
	local now = os.clock()
	local last = askedAt[player]
	if last and now - last < StartOverConfig.CooldownSeconds then
		refuse(player, "One moment, then try again.", "cooldown")
		return
	end
	if StartOverConfig.RequireIdleRun and WaveDirector.getState() ~= "Idle" then
		refuse(player, "Not while a run is going. Finish it or go back to the lobby first.", "a run is in progress")
		return
	end
	if PlayerData.get(player) == nil then
		refuse(player, "Your save is still loading. Try again in a moment.", "no profile loaded")
		return
	end
	askedAt[player] = now
	local token = HttpService:GenerateGUID(false)
	pending[player] = { token = token, expiresAt = now + StartOverConfig.ConfirmSeconds }
	tell(player, { kind = "Token", token = token, seconds = StartOverConfig.ConfirmSeconds })
end

-- Step 2: the token comes back. Every check from step 1 runs again - nothing is trusted because it
-- passed a moment ago, least of all that the player is still allowed and the run is still idle.
local function onConfirm(player: Player, token: string)
	local entry = pending[player]
	pending[player] = nil
	if not entry or entry.token ~= token then
		refuse(player, "That expired. Open it again.", "no matching token")
		return
	end
	if os.clock() > entry.expiresAt then
		refuse(player, "That expired. Open it again.", "token expired")
		return
	end
	local ok, why = permitted(player)
	if not ok then
		refuse(player, "This button is not available here.", why)
		return
	end
	if StartOverConfig.RequireIdleRun and WaveDirector.getState() ~= "Idle" then
		refuse(player, "Not while a run is going. Finish it or go back to the lobby first.", "a run started meanwhile")
		return
	end
	if not PlayerData.resetToTemplate(player) then
		refuse(player, "That did not work. Nothing was changed.", "PlayerData.resetToTemplate failed")
		return
	end
	print(`[StartOver] {player.Name} ({player.UserId}) reset their save to the template`)
	player:Kick(StartOverConfig.KickMessage)
end

-- ("Ask") | ("Confirm", token): nothing else, and the token is a short string.
local function validate(...: any): boolean
	local count = select("#", ...)
	local kind, token = ...
	if count == 1 then
		return kind == "Ask"
	end
	if count == 2 then
		return kind == "Confirm" and type(token) == "string" and #token > 0 and #token <= 64
	end
	return false
end

function StartOverService.start()
	Remotes.onEvent("StartOverRequest", validate, function(player: Player, kind: string, token: string?)
		if kind == "Ask" then
			onAsk(player)
		elseif token then
			onConfirm(player, token)
		end
	end)

	-- The client shows the row only when this attribute says so (and asking anyway is refused
	-- above). An attribute, not a message: remotes are published after every service has started,
	-- so a fireClient from here could go out before the client can see the remote.
	PlayerData.onLoaded(function(player: Player)
		local ok = permitted(player)
		player:SetAttribute(StartOverConfig.AllowedAttribute, ok)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		pending[player] = nil
		askedAt[player] = nil
	end)
end

return StartOverService

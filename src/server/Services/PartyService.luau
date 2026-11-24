--!strict
-- Parties (PartyConfig): invite a player in this server, accept / decline, leave. Server-authoritative;
-- every client gets its own party view through "PartyState" whenever something changes.
-- A player who is in no party is a party of one. The first member is the leader (the inviter); when
-- the leader leaves, the next member leads. A party of one dissolves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartyConfig = require(ReplicatedStorage.Shared.Config.PartyConfig)
local Remotes = require(script.Parent.Remotes)

type Party = { id: string, members: { Player } }
type Invite = { from: Player, expires: number }

local PartyService = {}

local partyOf: { [Player]: Party } = {}
local nextId = 0
local invites: { [Player]: { Invite } } = {} -- invites[target]

local function now(): number
	return os.clock()
end

-- The members of `player`'s party, leader first ({ player } when alone).
function PartyService.members(player: Player): { Player }
	local party = partyOf[player]
	return if party then table.clone(party.members) else { player }
end

function PartyService.sameParty(a: Player, b: Player): boolean
	local party = partyOf[a]
	return a == b or (party ~= nil and partyOf[b] == party)
end

local function pendingFor(target: Player): { Invite }
	local list = invites[target] or {}
	local live = {}
	for _, invite in list do
		if invite.expires > now() and invite.from.Parent then
			table.insert(live, invite)
		end
	end
	invites[target] = live
	return live
end

-- Read-only state for UIs: player PartyId ("" = solo) / PartyLeader, ReplicatedStorage Party_<id> =
-- comma-separated UserIds, leader first (removed once the party is gone).
local function publish(player: Player)
	local party = partyOf[player]
	player:SetAttribute("PartyId", if party then party.id else "")
	player:SetAttribute("PartyLeader", party ~= nil and party.members[1] == player)
	if party then
		local ids = {}
		for _, member in party.members do
			table.insert(ids, tostring(member.UserId))
		end
		ReplicatedStorage:SetAttribute(`Party_{party.id}`, table.concat(ids, ","))
	end
end

-- Sends `player` their view: members (leader first) and pending invites.
local function push(player: Player)
	if not player.Parent then
		return
	end
	publish(player)
	local members = {}
	for _, member in PartyService.members(player) do
		table.insert(members, { userId = member.UserId, name = member.DisplayName })
	end
	local pending = {}
	for _, invite in pendingFor(player) do
		table.insert(pending, { userId = invite.from.UserId, name = invite.from.DisplayName })
	end
	Remotes.fireClient("PartyState", player, { members = members, invites = pending, maxSize = PartyConfig.MaxSize })
end

local function pushParty(party: Party?)
	if party then
		for _, member in party.members do
			push(member)
		end
	end
end

local function leave(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local index = table.find(party.members, player)
	if index then
		table.remove(party.members, index)
	end
	if #party.members <= 1 then
		for _, member in party.members do
			partyOf[member] = nil
		end
		ReplicatedStorage:SetAttribute(`Party_{party.id}`, nil)
	end
	push(player)
	for _, member in party.members do
		push(member)
	end
end

local function byUserId(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function invite(from: Player, target: Player)
	if from == target or PartyService.sameParty(from, target) then
		return
	end
	if #PartyService.members(from) >= PartyConfig.MaxSize then
		return
	end
	if PartyConfig.InviteFriendsOnly then
		local ok, friends = pcall(function(): boolean
			return from:IsFriendsWith(target.UserId)
		end)
		if not ok or not friends then
			return
		end
	end
	local list = pendingFor(target)
	for _, existing in list do
		if existing.from == from then
			existing.expires = now() + PartyConfig.InviteSeconds
			push(target)
			return
		end
	end
	table.insert(list, { from = from, expires = now() + PartyConfig.InviteSeconds })
	push(target)
end

local function accept(player: Player, from: Player)
	local found = false
	for _, pending in pendingFor(player) do
		if pending.from == from then
			found = true
		end
	end
	if not found then
		return
	end
	invites[player] = {}
	local party = partyOf[from]
	if not party then
		nextId += 1
		party = { id = tostring(nextId), members = { from } }
		partyOf[from] = party
	end
	if #party.members >= PartyConfig.MaxSize then
		push(player)
		return
	end
	leave(player) -- out of any old party first
	table.insert(party.members, player)
	partyOf[player] = party
	pushParty(party)
end

local function decline(player: Player, from: Player)
	local list = pendingFor(player)
	for i, pending in list do
		if pending.from == from then
			table.remove(list, i)
			break
		end
	end
	push(player)
end

local ACTIONS = { Invite = true, Accept = true, Decline = true, Leave = true, Sync = true, Kick = true }

local function validate(action: any, userId: any): boolean
	if type(action) ~= "string" or not ACTIONS[action] then
		return false
	end
	if action == "Leave" or action == "Sync" then
		return userId == nil
	end
	return type(userId) == "number" and userId == userId and userId % 1 == 0
end

function PartyService.start()
	Remotes.onEvent("PartyRequest", validate, function(player: Player, action: string, userId: number?)
		if action == "Leave" then
			leave(player)
			return
		elseif action == "Sync" then
			push(player) -- the client's panel just started
			return
		end
		local other = if userId then byUserId(userId) else nil
		if not other then
			return
		end
		if action == "Invite" then
			invite(player, other)
		elseif action == "Accept" then
			accept(player, other)
		elseif action == "Decline" then
			decline(player, other)
		elseif action == "Kick" then
			local party = partyOf[player]
			if party and party.members[1] == player and other ~= player and partyOf[other] == party then
				leave(other) -- only the leader kicks
			end
		end
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(2, push, player) -- once the client listens
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		leave(player)
		invites[player] = nil
	end)
end

return PartyService

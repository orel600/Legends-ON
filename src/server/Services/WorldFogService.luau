--!strict
-- Fog of war (WorldFogConfig, shared WorldFog): which parts of the world map each player has seen.
-- Server only: every second it clears the cells round each player walking the open world, saves
-- them (data.Discovery.Fog, a short text) and mirrors them to the FogSeen player attribute for the
-- client's world map. The town is mapped from the start; for players from before the fog, the
-- spots round waystones they already found are mapped too.
-- Fully mapping a region (WorldFog.Regions, MappedShare of its cells) pays once
-- (data.Discovery.Mapped).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.WorldFogConfig)
local WorldDiscoveryConfig = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local WorldFog = require(ReplicatedStorage.Shared.WorldFog)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)

local WorldFogService = {}

type State = { seen: WorldFog.Seen, mapped: { [string]: boolean } }
local states: { [Player]: State } = {}

local function fill(text: string, values: { [string]: any }): string
	return (
		string.gsub(text, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else ""
		end)
	)
end

local function save(player: Player, state: State)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local d = data.Discovery
	if type(d) ~= "table" then
		d = {}
		data.Discovery = d
	end
	local text = WorldFog.encode(state.seen)
	d.Fog = text
	d.Mapped = state.mapped
	player:SetAttribute("FogSeen", text)
end

-- Pays for every region that just became fully mapped. Quiet = no reward (first load).
local function checkMapped(player: Player, state: State, quiet: boolean)
	for _, region in WorldFog.Regions do
		if not state.mapped[region.id] and WorldFog.share(region, state.seen) >= Cfg.MappedShare then
			state.mapped[region.id] = true
			if not quiet then
				local reward = Cfg.MappedReward
				local coins = RewardService.addCoins(player, reward.Coins, "Mapped")
				local xp = LevelService.addXp(player, reward.Xp, "Mapped")
				RewardService.notify(player, fill(Cfg.Text.Mapped, { name = region.name, coins = coins, xp = xp }))
				print(`[WorldFog] {player.Name} mapped {region.id}`)
			end
		end
	end
end

local function reveal(state: State, cells: { number }): boolean
	local changed = false
	for _, i in cells do
		if not state.seen[i] then
			state.seen[i] = true
			changed = true
		end
	end
	return changed
end

local function onLoaded(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local d = if type(data.Discovery) == "table" then data.Discovery else {}
	local mapped: { [string]: boolean } = {}
	if type(d.Mapped) == "table" then
		for id, on in d.Mapped do
			if type(id) == "string" and on == true then
				mapped[id] = true
			end
		end
	end
	local state: State = { seen = WorldFog.decode(d.Fog), mapped = mapped }
	reveal(state, WorldFog.OpenCells)
	-- Waystones already found (players from before the fog): the ground round them is known.
	local places = if type(d.Places) == "table" then d.Places else {}
	for _, place in WorldDiscoveryConfig.Places do
		if places[place.Id] == true then
			reveal(state, WorldFog.near(place.Waystone.X, place.Waystone.Z, Cfg.RevealRadius))
		end
	end
	checkMapped(player, state, d.Fog == nil) -- an old save that never had fog: no surprise payout
	states[player] = state
	save(player, state)
end

local function tick()
	for player, state in states do
		if player.Parent and WorldZones.isOverworld(player:GetAttribute("Zone")) then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local p = root.Position
				if reveal(state, WorldFog.near(p.X, p.Z, Cfg.RevealRadius)) then
					checkMapped(player, state, false)
					save(player, state)
				end
			end
		end
	end
end

function WorldFogService.start()
	PlayerData.onLoaded(onLoaded)
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Cfg.CheckSeconds)
			local ok, err = pcall(function()
				tick()
			end)
			if not ok then
				warn(`[WorldFog] tick failed: {err}`)
			end
		end
	end)
end

return WorldFogService

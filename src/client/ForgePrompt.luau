--!strict
-- Shows THIS player's numbers on the hub prompts (local text only; the server decides every
-- upgrade and the difficulty): next cost per forge track, and the portal's current difficulty.
-- Reads attributes the server sets: player Coins / ForgeLevel / ArmorLevel / Stage1Clears,
-- ReplicatedStorage Stage_Difficulty.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)

local ForgePrompt = {}

local function findPrompt(path: { string }): ProximityPrompt?
	local node: Instance? = workspace
	for _, name in path do
		node = if node then node:WaitForChild(name, 30) else nil
	end
	return if node and node:IsA("ProximityPrompt") then node else nil
end

function ForgePrompt.start()
	local player = Players.LocalPlayer
	local tracks = HubConfig.Forge.Tracks
	local prompts: { [string]: ProximityPrompt } = {}

	local function number(name: string): number
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else 0
	end

	local function refresh()
		local coins = number("Coins")
		for key, track in tracks do
			local prompt = prompts[key]
			if prompt then
				local level = number(track.DataKey)
				if level >= #track.LevelCosts then
					prompt.ObjectText = `{track.Label} level {level} (max)`
					prompt.ActionText = "Max level"
				else
					prompt.ObjectText = `{track.Label} level {level}`
					prompt.ActionText = `Upgrade: {track.LevelCosts[level + 1]} coins (you have {coins})`
				end
			end
		end
		local portal = prompts.Difficulty
		if portal then
			local nightmare = ReplicatedStorage:GetAttribute("Stage_Difficulty") == "Nightmare"
			portal.ObjectText = if nightmare then "Stage 1: NIGHTMARE" else "Stage 1: Normal"
			if nightmare then
				portal.ActionText = "Switch to Normal"
			elseif number("Stage1Clears") > 0 then
				portal.ActionText = `Switch to Nightmare (x{HubConfig.Difficulty.Nightmare.CoinScale} coins)`
			else
				portal.ActionText = "Nightmare: clear Stage 1 first"
			end
		end
	end

	task.spawn(function()
		local found = {
			Weapon = findPrompt({ "Hub", "Forge", "Anvil", "WeaponPrompt" }),
			Armor = findPrompt({ "Hub", "Forge", "ArmorPlate", "ArmorPrompt" }),
			Difficulty = findPrompt({ "Hub", "PortalPillarLeft", "DifficultyPrompt" }),
		}
		for key, prompt in found do
			if prompt then
				prompts[key] = prompt
			end
		end
		refresh()
	end)
	for _, name in { "Coins", "Stage1Clears", tracks.Weapon.DataKey, tracks.Armor.DataKey } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	ReplicatedStorage:GetAttributeChangedSignal("Stage_Difficulty"):Connect(refresh)
end

return ForgePrompt

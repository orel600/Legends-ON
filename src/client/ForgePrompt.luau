--!strict
-- Shows THIS player's numbers on the hub prompts (local text only; the server decides every
-- upgrade and the difficulty): next cost per forge track, the trainer's perks for the current
-- class, and the portal's current difficulty.
-- Reads attributes the server sets: player Coins / ForgeLevel / ArmorLevel / Stage1Clears,
-- ReplicatedStorage Stage_Difficulty.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local HubConfig = require(ReplicatedStorage.Shared.Config.HubConfig)
local PerkConfig = require(ReplicatedStorage.Shared.Config.PerkConfig)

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
		for key, track in tracks do
			local prompt = prompts[key]
			if prompt then
				local level = number(track.DataKey)
				if level >= #track.LevelCosts then
					prompt.ObjectText = `{track.Label} level {level} (max)`
					prompt.ActionText = "Max level"
				else
					prompt.ObjectText = `{track.Label} level {level}`
					local materials = if track.LevelMaterials then track.LevelMaterials[level + 1] else nil
					local extra = ""
					if materials then
						for _, item in GatherConfig.ItemOrder do
							if materials[item] then
								extra ..= ` + {materials[item]} {string.lower(GatherConfig.Items[item].Name)}`
							end
						end
					end
					prompt.ActionText = `Upgrade: {track.LevelCosts[level + 1]} coins{extra}`
				end
			end
		end
		-- Trainer: the two perks of the class this player plays now (character attribute "Kit").
		local character = player.Character
		local class = if character then character:GetAttribute("Kit") else nil
		local perks = if type(class) == "string" then PerkConfig.Classes[class] else nil
		local ownedText = player:GetAttribute("Perks")
		local ownedList = if type(ownedText) == "string" then string.split(ownedText, ",") else {}
		for slot = 1, 2 do
			local prompt = prompts[`Perk{slot}`]
			local perk = if perks then perks[slot] else nil
			if prompt and perk then
				local has = table.find(ownedList, `{class}.{perk.Id}`) ~= nil
				prompt.ObjectText = `{perk.Name}: {perk.Text}`
				prompt.ActionText = if has then "Learned" else `Learn: {perk.Cost} coins`
			elseif prompt then
				prompt.ObjectText = "Trainer"
				prompt.ActionText = "Pick a class first"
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
			Perk1 = findPrompt({ "Hub", "Trainer", "Scroll1", "PerkPrompt1" }),
			Perk2 = findPrompt({ "Hub", "Trainer", "Scroll2", "PerkPrompt2" }),
		}
		for key, prompt in found do
			if prompt then
				prompts[key] = prompt
			end
		end
		refresh()
	end)
	for _, name in { "Coins", "Stage1Clears", "Perks", tracks.Weapon.DataKey, tracks.Armor.DataKey } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	ReplicatedStorage:GetAttributeChangedSignal("Stage_Difficulty"):Connect(refresh)
	-- class changes swap the trainer's perks
	local function watchCharacter(character: Model)
		character:GetAttributeChangedSignal("Kit"):Connect(refresh)
		refresh()
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return ForgePrompt

--!strict
-- Bounty gear (WildLooksConfig.Gear): visible low-poly pieces a player earns from the hunter's
-- bounties and always wears from then on. Server only: granted by WildBountyService, saved as
-- data.WildGear = { [gearId] = true } (created on load if missing), rebuilt on every spawn.
-- Cosmetic only: massless, non-colliding, not queryable; no stats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)
local PlayerData = require(script.Parent.PlayerData)
local WildLooks = require(script.Parent.WildLooks)

local FOLDER = "WildGear"

local WildGearService = {}

local function owned(player: Player): { [string]: boolean }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.WildGear) ~= "table" then
		data.WildGear = {}
	end
	return data.WildGear
end

-- (Re)builds the player's gear on their current character.
function WildGearService.wear(player: Player)
	local character = player.Character
	local gear = owned(player)
	if not character or not gear then
		return
	end
	local old = character:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = character
	local names = {}
	for id, have in gear do
		local def = WildLooksConfig.Gear[id]
		local host = if have and def then character:FindFirstChild(def.Attach) else nil
		if def and host and host:IsA("BasePart") then
			WildLooks.attach(host, def.Pieces, folder, id)
			table.insert(names, def.Name)
		end
	end
	player:SetAttribute("WildGear", table.concat(names, ", ")) -- for a later inventory / profile view
end

-- Gives `gearId` (once). Returns its player-facing name when it is new, else nil.
function WildGearService.grant(player: Player, gearId: string): string?
	local gear = owned(player)
	local def = WildLooksConfig.Gear[gearId]
	if not gear or not def or gear[gearId] then
		return nil
	end
	gear[gearId] = true
	WildGearService.wear(player)
	return def.Name
end

local function onCharacter(player: Player, character: Model)
	-- wait for the R15 parts the gear sits on; KitService / ModelSwap finish dressing first
	character:WaitForChild("UpperTorso", 10)
	character:WaitForChild("Head", 10)
	task.wait(0.5)
	if player.Character == character and character.Parent then
		WildGearService.wear(player)
	end
end

-- Call before PlayerData.start() (registers onLoaded).
function WildGearService.start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			onCharacter(player, character)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	PlayerData.onLoaded(function(player: Player)
		WildGearService.wear(player)
	end)
end

return WildGearService

--!strict
-- Armory prompts (GearService): shows THIS player's state on each gear display. Local text only;
-- the server decides every craft and equip. Reads the player attributes GearService sets:
-- Gear_<Slot>, GearOwned, Trophy_<id>, plus Coins / Wood / Stone and Level (hero levels, PR #13).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)

local GearPrompt = {}

function GearPrompt.start()
	local player = Players.LocalPlayer

	local function number(name: string): number
		local value = player:GetAttribute(name)
		return if type(value) == "number" then value else 0
	end

	local function costText(cost: GearConfig.Cost): string
		local parts: { string } = {}
		local function add(have: number, need: number?, label: string)
			if need and need > 0 then
				local mark = if have >= need then "" else "!"
				table.insert(parts, `{mark}{math.min(have, need)}/{need} {label}`)
			end
		end
		add(number("Coins"), cost.Coins, "coins")
		add(number("Wood"), cost.Wood, "wood")
		add(number("Stone"), cost.Stone, "stone")
		for item, need in cost.Materials or {} do
			add(number(item), need, string.lower(item))
		end
		for _, id in GearConfig.TrophyOrder do
			add(number(`Trophy_{id}`), if cost.Trophies then cost.Trophies[id] else nil, GearConfig.Trophies[id])
		end
		return table.concat(parts, "  ")
	end

	local function ownedList(): { string }
		local ownedText = player:GetAttribute("GearOwned")
		return if type(ownedText) == "string" then string.split(ownedText, ",") else {}
	end

	-- A legend-set stand: the next piece to craft, or wear / take off the whole set.
	local function refreshSet(prompt: ProximityPrompt, setId: string)
		local set = GearConfig.Sets[setId]
		if not set then
			return
		end
		local owned = ownedList()
		local pieces = set.Pieces :: { [string]: string }
		local have = 0
		local nextItem: GearConfig.Item? = nil
		for _, slot in GearConfig.SetPieceOrder do
			local id = pieces[slot]
			if id and table.find(owned, id) then
				have += 1
			elseif id and not nextItem then
				nextItem = GearConfig.Items[id]
			end
		end
		if nextItem then
			local need = GearConfig.levelFor(nextItem)
			if need and number("Level") < need then
				prompt.ObjectText = `{set.Name}: needs hero level {need}`
				prompt.ActionText = "Locked"
			else
				prompt.ObjectText = `{set.Name} {have}/3: {costText(nextItem.Cost)}`
				prompt.ActionText = `Craft {nextItem.Name}`
			end
		elseif player:GetAttribute("GearSet") == setId then
			prompt.ObjectText = `{set.Name} (worn)`
			prompt.ActionText = "Take off"
		else
			prompt.ObjectText = set.Name
			prompt.ActionText = "Wear set"
		end
	end

	local function refreshOne(prompt: ProximityPrompt)
		local setId = prompt:GetAttribute("GearSet")
		if type(setId) == "string" then
			refreshSet(prompt, setId)
			return
		end
		local id = prompt:GetAttribute("GearId")
		local item = if type(id) == "string" then GearConfig.Items[id] else nil
		if not item then
			return
		end
		local ownedText = player:GetAttribute("GearOwned")
		local owned = type(ownedText) == "string" and table.find(string.split(ownedText, ","), id) ~= nil
		if player:GetAttribute(`Gear_{item.Slot}`) == id then
			prompt.ObjectText = `{item.Name} (equipped)`
			prompt.ActionText = "Take off"
		elseif owned then
			prompt.ObjectText = item.Name
			prompt.ActionText = "Equip"
		elseif GearConfig.levelFor(item) and number("Level") < (GearConfig.levelFor(item) :: number) then
			prompt.ObjectText = `{item.Name}: needs hero level {GearConfig.levelFor(item)}`
			prompt.ActionText = "Locked"
		else
			prompt.ObjectText = `{item.Name}: {costText(item.Cost)}`
			prompt.ActionText = `Craft {item.Name}`
		end
	end

	local function refresh()
		for _, prompt in CollectionService:GetTagged("GearPrompt") do
			if prompt:IsA("ProximityPrompt") then
				refreshOne(prompt)
			end
		end
	end

	CollectionService:GetInstanceAddedSignal("GearPrompt"):Connect(function(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			refreshOne(prompt)
		end
	end)
	player.AttributeChanged:Connect(function(name: string)
		if
			name == "GearOwned"
			or name == "GearSet"
			or name == "Level"
			or name == "Coins"
			or name == "Wood"
			or name == "Stone"
			or name == "Amber"
			or name == "Crystal"
			or string.sub(name, 1, 5) == "Gear_"
			or string.sub(name, 1, 7) == "Trophy_"
		then
			refresh()
		end
	end)
	refresh()

	-- Labels stand 3.6 studs apart, so from a few studs away they overlap into one line (Asta 30.11).
	-- Show only the label of the display nearest to you (local change, other players unaffected).
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < GearConfig.LabelCheckSeconds then
			return
		end
		elapsed = 0
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local best: BillboardGui? = nil
		local bestDist = GearConfig.LabelDistance
		for _, gui in CollectionService:GetTagged("GearLabel") do
			if gui:IsA("BillboardGui") then
				local host = gui.Parent
				if root and root:IsA("BasePart") and host and host:IsA("BasePart") then
					local dist = (host.Position - root.Position).Magnitude
					if dist < bestDist then
						best, bestDist = gui, dist
					end
				end
			end
		end
		for _, gui in CollectionService:GetTagged("GearLabel") do
			if gui:IsA("BillboardGui") then
				gui.Enabled = gui == best
			end
		end
	end)
end

return GearPrompt

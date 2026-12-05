--!strict
-- Under the benchmark look (BenchmarkLookConfig), a kit's weapon is recoloured by WeaponRetint
-- (DANA A3: the Warrior's Stormrend loses its purple). Visual only; live both ways: each changed
-- part / light / emitter keeps its original colour in an attribute and gets it back when the switch
-- goes off. Runs on spawn (the KitWeapon folder arriving) and on every flip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local BenchmarkRetint = require(ReplicatedStorage.Shared.BenchmarkRetint)

local BenchmarkWeapon = {}

local WEAPON = "KitWeapon"
local ORIGINAL = Bench.WeaponOriginalAttribute

-- kit: the retint's kit (nil = switch back to the originals)
local function retint(item: Instance, kit: string?)
	local original = item:GetAttribute(ORIGINAL)
	local holder = item :: any
	if item:IsA("BasePart") or item:IsA("Light") then
		if original == nil and kit then
			local to = BenchmarkRetint.map(kit, holder.Color)
			if to then
				item:SetAttribute(ORIGINAL, holder.Color)
				holder.Color = to
			end
		elseif not kit and typeof(original) == "Color3" then
			holder.Color = original
			item:SetAttribute(ORIGINAL, nil)
		end
	elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") then
		if original == nil and kit then
			local to = BenchmarkRetint.sequence(kit, holder.Color)
			if to then
				item:SetAttribute(ORIGINAL, holder.Color)
				holder.Color = to
			end
		elseif not kit and typeof(original) == "ColorSequence" then
			holder.Color = original
			item:SetAttribute(ORIGINAL, nil)
		end
	end
end

function BenchmarkWeapon.apply(character: Model)
	local kit = character:GetAttribute("Kit")
	local folder = character:FindFirstChild(WEAPON)
	if not folder or type(kit) ~= "string" then
		return
	end
	local on = Bench.onFor(kit) and Bench.WeaponRetint[kit] ~= nil
	for _, item in folder:GetDescendants() do
		retint(item, if on then kit else nil)
	end
end

local function watch(character: Model)
	character.ChildAdded:Connect(function(child)
		if child.Name == WEAPON then
			task.defer(BenchmarkWeapon.apply, character) -- (after the builder finished filling it)
			child.DescendantAdded:Connect(function(item)
				local kit = character:GetAttribute("Kit")
				if Bench.onFor(kit) and type(kit) == "string" and Bench.WeaponRetint[kit] then
					task.defer(retint, item, kit)
				end
			end)
		end
	end)
	BenchmarkWeapon.apply(character)
end

function BenchmarkWeapon.start()
	-- a benchmark tester place (BenchmarkLookConfig.Tester): the look on by default, unless set already
	if Bench.testerPlace() and workspace:GetAttribute(Bench.Attribute) == nil then
		workspace:SetAttribute(Bench.Attribute, true)
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(watch)
		if player.Character then
			watch(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	workspace:GetAttributeChangedSignal(Bench.Attribute):Connect(function()
		for _, player in Players:GetPlayers() do
			if player.Character then
				BenchmarkWeapon.apply(player.Character)
			end
		end
	end)
end

return BenchmarkWeapon

--!strict
-- Under the benchmark look (BenchmarkLookConfig), a kit's weapon is recoloured by WeaponRetint
-- (DANA A3: the Warrior's Stormrend loses its purple). Visual only; live both ways: each changed
-- part / light / emitter keeps its original colour in an attribute and gets it back when the switch
-- goes off. Runs on spawn (the KitWeapon folder arriving) and on every flip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)

local BenchmarkWeapon = {}

local WEAPON = "KitWeapon"
local ORIGINAL = Bench.WeaponOriginalAttribute
local CLOSE = 2 / 255 -- (colours are compared per channel within this)

local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) <= CLOSE and math.abs(a.G - b.G) <= CLOSE and math.abs(a.B - b.B) <= CLOSE
end

local function mapped(color: Color3, rules: { { From: Color3, To: Color3 } }): Color3?
	for _, rule in rules do
		if same(color, rule.From) then
			return rule.To
		end
	end
	return nil
end

local function mappedSequence(sequence: ColorSequence, rules: { { From: Color3, To: Color3 } }): ColorSequence?
	local changed = false
	local points = {}
	for _, point in sequence.Keypoints do
		local to = mapped(point.Value, rules)
		changed = changed or to ~= nil
		table.insert(points, ColorSequenceKeypoint.new(point.Time, to or point.Value))
	end
	return if changed then ColorSequence.new(points) else nil
end

local function retint(item: Instance, rules: { { From: Color3, To: Color3 } }?)
	local original = item:GetAttribute(ORIGINAL)
	if item:IsA("BasePart") or item:IsA("Light") then
		local holder = item :: any
		if rules then
			local to = if original == nil then mapped(holder.Color, rules) else nil
			if to then
				item:SetAttribute(ORIGINAL, holder.Color)
				holder.Color = to
			end
		elseif typeof(original) == "Color3" then
			holder.Color = original
			item:SetAttribute(ORIGINAL, nil)
		end
	elseif item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") then
		local holder = item :: any
		if rules then
			local to = if original == nil then mappedSequence(holder.Color, rules) else nil
			if to then
				item:SetAttribute(ORIGINAL, holder.Color)
				holder.Color = to
			end
		elseif typeof(original) == "ColorSequence" then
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
	local rules = if Bench.on() then Bench.WeaponRetint[kit] else nil
	if Bench.on() and not rules then
		return -- (this kit has no benchmark recolour)
	end
	for _, item in folder:GetDescendants() do
		retint(item, rules)
	end
end

local function watch(character: Model)
	character.ChildAdded:Connect(function(child)
		if child.Name == WEAPON then
			task.defer(BenchmarkWeapon.apply, character) -- (after the builder finished filling it)
		end
	end)
	BenchmarkWeapon.apply(character)
end

function BenchmarkWeapon.start()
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

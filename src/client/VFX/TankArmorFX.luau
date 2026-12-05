--!strict
-- The Tank armour set's ambient look (Orel 3.12: "add a few more special effects to the set,
-- sparkles and things like that"), in the set's colourway (TankFXConfig.Wraps, same as the attacks):
--   * sparkles on the glow trims (shoulders, chest), flaring on every strike
--   * rune motes rising slowly round the body
--   * black wisps at the feet (the black core wrapped in colour, as in the attacks)
-- ParticleEmitters only (no lights), rates x the graphics tier. Client only, cosmetic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ArmorGradeConfig = require(ReplicatedStorage.Shared.Config.ArmorGradeConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.TankFXConfig)
local HeroRimConfig = require(ReplicatedStorage.Shared.Config.HeroRimConfig)
local VFXLibraryConfig = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Budget = require(script.Parent.Library.Budget)
local Net = require(ReplicatedStorage.Shared.Net)
local TankFX = require(script.Parent.TankFX)

local TankArmorFX = {}

local TAG = "TankArmorFX" -- QA: #CollectionService:GetTagged("TankArmorFX")
local sparkles: { [Model]: { ParticleEmitter } } = setmetatable({}, { __mode = "k" }) :: any

local function scale(): number
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local level = if phone then Cfg.AutomaticQualityPhone else Cfg.AutomaticQuality
	pcall(function()
		local saved = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		if type(saved) == "number" and saved > 0 then
			level = saved
		end
	end)
	for _, tier in Cfg.Quality do
		if level <= tier.Max then
			return tier.Scale
		end
	end
	return 1
end

local function firstPart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	end
	return instance:FindFirstChildWhichIsA("BasePart", true)
end

local function emitter(parent: Instance, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e:AddTag(TAG)
	e.Parent = parent
	return e
end

local function runeTexture(): (string, boolean)
	if Cfg.Textures.Runes > 0 then
		return `rbxassetid://{Cfg.Textures.Runes}`, true
	end
	return Cfg.FallbackTextures.Sparkle, false
end

local function paint(character: Model)
	local wrap = TankFX.wrapFor(character)
	for _, d in character:GetDescendants() do
		if d:IsA("ParticleEmitter") and d:HasTag(TAG) then
			if d.Name == "ArmorWisps" then
				d.Color = ColorSequence.new(Cfg.Black)
			elseif d.Name == "ArmorMotes" then
				d.Color = ColorSequence.new(wrap.Hot, wrap.Main)
			else
				d.Color = ColorSequence.new(wrap.Core, wrap.Main)
			end
		end
	end
end

-- The trim sparkles: on the worn set's pieces (KitArmor) when the character wears one, else on the
-- body parts under where those trims sit (FallbackPieces). Plain R15 heroes (ModelSwapConfig.HeroVisuals
-- off) never get a KitArmor, and the set's sparkles must still show (the KitArmor gap).
local sparkleSource: { [Model]: Instance } = setmetatable({}, { __mode = "k" }) :: any

-- The set sparkles are on (DANA, QUINN AFTER 5d083cb T3.4): never at VFX tier 1 (Budget; Studio
-- VfxLibTier) or a saved graphics
-- level 1..HeroRimConfig.LowQuality (the rims' low rule), and on a graded Tank only at a grade with
-- Sparkles (Legendary: ArmorGradeConfig's character attribute).
local function sparklesOn(character: Model): boolean
	if Budget.tier() == 1 then
		return false
	end
	local low = false
	pcall(function()
		local level = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
		low = type(level) == "number" and level >= 1 and level <= HeroRimConfig.LowQuality
	end)
	if low then
		return false
	end
	local kit = character:GetAttribute("Kit")
	if ArmorGradeConfig.covers(kit) then
		return character:GetAttribute(ArmorGradeConfig.SparklesAttribute) == true
	end
	return true
end

local function gateSparkles(character: Model)
	local on = sparklesOn(character)
	for _, e in sparkles[character] or {} do
		e.Enabled = on
	end
end

local function sparkle(character: Model)
	local armor = character:FindFirstChild(Cfg.Armor.Container)
	local source: Instance = armor or character -- (a swapped set is a new KitArmor: dressed again)
	if sparkleSource[character] == source then
		return
	end
	for _, old in sparkles[character] or {} do
		old:Destroy()
	end
	local k = scale()
	local spec = Cfg.Armor
	local list: { ParticleEmitter } = {}
	local names = if armor then spec.SparklePieces else spec.FallbackPieces
	for _, name in names do
		local piece = (armor or character):FindFirstChild(name, true)
		local part = if piece then firstPart(piece) else nil
		if part then
			local e = emitter(part, "ArmorSparkle")
			e.Texture = Cfg.FallbackTextures.Sparkle
			e.Rate = spec.Sparkle.Rate * k
			e.Lifetime = NumberRange.new(spec.Sparkle.Lifetime * 0.7, spec.Sparkle.Lifetime)
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.3, spec.Sparkle.Size),
				NumberSequenceKeypoint.new(1, 0),
			})
			e.Speed = NumberRange.new(spec.Sparkle.Speed * 0.5, spec.Sparkle.Speed)
			e.SpreadAngle = Vector2.new(180, 180)
			e.LightEmission = 1
			e.Shape = Enum.ParticleEmitterShape.Box
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			table.insert(list, e)
		end
	end
	sparkles[character] = list
	gateSparkles(character)
	-- the set's pieces may still be arriving: an empty set is tried again on the next piece
	if #list > 0 or not armor then
		sparkleSource[character] = source
	end
	paint(character)
end

local function dress(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	sparkle(character)
	if character:GetAttribute("TankArmorFX") then
		return
	end
	character:SetAttribute("TankArmorFX", true)
	local k = scale()
	local spec = Cfg.Armor
	local body = Instance.new("Attachment")
	body.Name = "TankArmorFXBody"
	body.Position = Vector3.new(0, 0.5, 0)
	body.Parent = root
	local motes = emitter(body, "ArmorMotes")
	local tex, flip = runeTexture()
	motes.Texture = tex
	if flip then
		motes.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		motes.FlipbookMode = Enum.ParticleFlipbookMode.Random
	end
	motes.Rate = spec.Motes.Rate * k
	motes.Lifetime = NumberRange.new(spec.Motes.Lifetime * 0.8, spec.Motes.Lifetime)
	motes.Size = NumberSequence.new(spec.Motes.Size, 0)
	motes.Speed = NumberRange.new(spec.Motes.Speed * 0.6, spec.Motes.Speed)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.SpreadAngle = Vector2.new(25, 25)
	motes.LightEmission = 1
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Shape = Enum.ParticleEmitterShape.Cylinder
	motes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	local feet = Instance.new("Attachment")
	feet.Name = "TankArmorFXFeet"
	feet.Position = Vector3.new(0, -2.8, 0)
	feet.Parent = root
	if k >= 0.75 then -- the wisps are an extra: not on the low tier
		local wisps = emitter(feet, "ArmorWisps")
		wisps.Texture = Cfg.FallbackTextures.Smoke
		wisps.Rate = spec.Wisps.Rate * k
		wisps.Lifetime = NumberRange.new(spec.Wisps.Lifetime * 0.7, spec.Wisps.Lifetime)
		wisps.Size = NumberSequence.new(spec.Wisps.Size * 0.5, spec.Wisps.Size)
		wisps.Speed = NumberRange.new(0.3, 0.8)
		wisps.SpreadAngle = Vector2.new(60, 60)
		wisps.LightEmission = 0
		wisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, spec.Wisps.Transparency),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	paint(character)
	character:GetAttributeChangedSignal(Cfg.ColorwayAttribute):Connect(function()
		paint(character)
	end)
	character:GetAttributeChangedSignal(ArmorGradeConfig.SparklesAttribute):Connect(function()
		gateSparkles(character)
	end)
end

local function watch(player: Player)
	local function onCharacter(character: Model)
		local function try()
			if player:GetAttribute("Class") == "Tank" then
				dress(character)
			end
		end
		character.ChildAdded:Connect(function(child)
			if child.Name == Cfg.Armor.Container then
				task.defer(try)
				child.DescendantAdded:Connect(function()
					if sparkleSource[character] ~= child then
						task.defer(try)
					end
				end)
			end
		end)
		character.ChildRemoved:Connect(function(child)
			if child.Name == Cfg.Armor.Container then
				task.defer(try) -- (back to the body until the next set)
			end
		end)
		task.defer(try) -- (the character's parts may still be arriving)
	end
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	player:GetAttributeChangedSignal("Class"):Connect(function()
		if player.Character and player:GetAttribute("Class") == "Tank" then
			dress(player.Character)
		end
	end)
	player:GetAttributeChangedSignal(Cfg.ColorwayAttribute):Connect(function()
		if player.Character then
			paint(player.Character)
		end
	end)
end

function TankArmorFX.start()
	if not Cfg.Enabled or not Cfg.Armor.Enabled then
		return
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.LocalPlayer:GetAttributeChangedSignal(VFXLibraryConfig.ForceTierAttribute):Connect(function()
		for character in sparkles do
			gateSparkles(character)
		end
	end)
	-- the trims flare on every Tank strike
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker = payload.attacker
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and TankFX.owns(attacker, payload.actionId) then
			local n = math.max(1, math.floor(Cfg.Armor.StrikeBurst * scale() + 0.5))
			if not sparklesOn(attacker) then
				return
			end
			for _, e in sparkles[attacker] or {} do
				if e.Parent then
					e:Emit(n)
				end
			end
		end
	end)
end

return TankArmorFX

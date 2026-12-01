--!strict
-- Sounds of the wild lands' special monsters (Zora 3). Client only, cosmetic, reads server attributes.
--   * World boss wakes (its "Landmark" marker with Kind "Boss" appears): the horn sting, everywhere.
--   * Boss: a roar when it comes into view and each time the server bumps Visual.RoarAttribute;
--     slam + rock crack when a "Windup" ends (the blow lands); death = slam + crack, trophy after.
--   * Elite: a spawn sound when it comes into view, a death thud when its Health reaches 0.
--   * Trophy gem drops (WildLoot): a chime (once per TrophyCooldown).
-- Sound ids, volumes and ranges: AudioConfig.Creatures / Stings (silent until our files are uploaded).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local MusicDirector = require(script.Parent.MusicDirector)

local LOOT_TAG = "WildLoot" -- server WildEliteService
local LANDMARK_TAG = "Landmark"
local RoarAttribute: string = (WildEliteConfig.Boss :: any).Visual.RoarAttribute

local WildSounds = {}

local watched: { [Model]: boolean } = {}
local lastTrophy = -math.huge

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return model.PrimaryPart
end

local function at(model: Model, name: string)
	local root = rootOf(model)
	if root then
		MusicDirector.playAt(name, root)
	end
end

local function trophy(part: BasePart)
	local now = os.clock()
	if now - lastTrophy < AudioConfig.TrophyCooldown then
		return
	end
	lastTrophy = now
	MusicDirector.playAt("Trophy", part)
end

local function slam(model: Model)
	at(model, "BossSlam")
	at(model, "SlamCrack")
end

local function watch(model: Model, isBoss: boolean)
	if watched[model] then
		return
	end
	watched[model] = true
	local dead = false
	local wasWindup = model:GetAttribute(CombatConfig.ActionStateAttribute) == "Windup"
	local connections: { RBXScriptConnection } = {}
	local function stop()
		for _, c in connections do
			c:Disconnect()
		end
		watched[model] = nil
	end
	at(model, if isBoss then "BossRoar" else "EliteSpawn")
	table.insert(
		connections,
		model:GetAttributeChangedSignal(CombatConfig.HealthAttribute):Connect(function()
			local health = model:GetAttribute(CombatConfig.HealthAttribute)
			if dead or type(health) ~= "number" or health > 0 then
				return
			end
			dead = true
			if isBoss then
				slam(model)
				local root = rootOf(model)
				task.delay(AudioConfig.BossDeathTrophyDelay, function()
					if root then
						trophy(root)
					end
				end)
			else
				at(model, "EliteDeath")
			end
		end)
	)
	if isBoss then
		table.insert(
			connections,
			model:GetAttributeChangedSignal(RoarAttribute):Connect(function()
				if not dead then
					at(model, "BossRoar")
				end
			end)
		)
		table.insert(
			connections,
			model:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
				local windup = model:GetAttribute(CombatConfig.ActionStateAttribute) == "Windup"
				if wasWindup and not windup and not dead then
					slam(model) -- the windup ends when the blow lands
				end
				wasWindup = windup
			end)
		)
	end
	table.insert(
		connections,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(game) then
				stop()
			end
		end)
	)
end

-- Elite / boss attributes can arrive a moment after the tag: look now, and again when they change.
local function consider(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local model = instance
	local function check(): boolean
		local affix = model:GetAttribute("EliteAffix")
		if type(affix) ~= "string" then
			return false
		end
		local health = model:GetAttribute(CombatConfig.HealthAttribute)
		if type(health) == "number" and health <= 0 then
			return true -- already dead when it streamed in: nothing to announce
		end
		watch(model, model:GetAttribute("WildBoss") == true or affix == "Boss")
		return true
	end
	if not check() then
		local c: RBXScriptConnection? = nil
		c = model:GetAttributeChangedSignal("EliteAffix"):Connect(function()
			if check() and c then
				c:Disconnect()
			end
		end)
		task.delay(10, function()
			if c then
				c:Disconnect()
			end
		end)
	end
end

function WildSounds.start()
	CollectionService:GetInstanceAddedSignal(CombatConfig.Tag):Connect(consider)
	for _, instance in CollectionService:GetTagged(CombatConfig.Tag) do
		task.spawn(consider, instance)
	end
	CollectionService:GetInstanceAddedSignal(LOOT_TAG):Connect(function(instance)
		if instance:IsA("BasePart") then
			trophy(instance)
		end
	end)
	CollectionService:GetInstanceAddedSignal(LANDMARK_TAG):Connect(function(instance)
		if instance:GetAttribute("Kind") == "Boss" then
			MusicDirector.sting("BossAppear")
		end
	end)
end

return WildSounds

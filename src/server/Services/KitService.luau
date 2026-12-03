--!strict
-- Which class kit each player has, and what that means for their character: max health, walking
-- speed, guard, allowed actions and the weapon look. Until class select exists everyone gets
-- CombatConfig.DefaultKit; Studio can switch with "/dbg kit <name>".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local ArmorMount = require(script.Parent.ArmorMount)
local KitVisuals = require(script.Parent.KitVisuals)
local ModelSwap = require(script.Parent.ModelSwap)

type KitDef = CombatConfig.KitDef

local KIT_ATTRIBUTE = "Kit" -- on the character: the kit name ("" = none), read by the client

local KitService = {}

local chosen: { [Player]: string } = {}

function KitService.getKitName(player: Player): string
	return chosen[player] or CombatConfig.DefaultKit
end

function KitService.getKit(player: Player): KitDef?
	return Kits.get(KitService.getKitName(player))
end

function KitService.getKitForModel(model: Model): KitDef?
	local player = Players:GetPlayerFromCharacter(model)
	return if player then KitService.getKit(player) else nil
end

function KitService.maxHealth(player: Player): number
	local kit = KitService.getKit(player)
	return if kit then kit.MaxHealth else CombatConfig.PlayerMaxHealth
end

-- Normal walking speed for this model (kit multiplier and Swiftness stat points applied).
-- SpeedScale is a server-set player attribute (HeroStatsService); missing = 1.
function KitService.walkSpeed(model: Model): number
	local player = Players:GetPlayerFromCharacter(model)
	local kit = if player then KitService.getKit(player) else nil
	local scale = if player then player:GetAttribute("SpeedScale") else nil
	local stat = if type(scale) == "number" and scale == scale then math.clamp(scale, 1, 2) else 1
	return StarterPlayer.CharacterWalkSpeed * (if kit then kit.WalkSpeedMultiplier else 1) * stat
end

function KitService.guardFor(model: Model): CombatConfig.GuardDef
	local kit = KitService.getKitForModel(model)
	return if kit then kit.Guard else CombatConfig.Guard
end

-- May this player request this action? Kit actions for the kit's owner; the Test* actions only
-- in Studio (or when the player has no kit).
function KitService.inLoadout(player: Player, actionId: string): boolean
	local kit = KitService.getKit(player)
	if kit and table.find(kit.Loadout, actionId) then
		return true
	end
	if table.find(CombatConfig.StarterLoadout, actionId) then
		return kit == nil or RunService:IsStudio()
	end
	-- Class skill (Gauche 4): only while it sits on one of the player's skill buttons (the server
	-- writes SkillSlot1/2 from the hero level), it is this kit's, and not inside the arena.
	local classSkill = SkillSlots.get(actionId)
	if classSkill then
		local character = player.Character
		if not kit or classSkill.Class ~= kit.Name or not character then
			return false
		end
		if not SkillSlots.classSkillsHere(character:GetPivot().Position) then
			return false
		end
		for i = 1, ClassSkillConfig.Slots do
			if player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) == actionId then
				return true
			end
		end
		return false
	end
	-- Weapon skill (Gauche 3): allowed while the equipped Armory weapon carries it (server attribute).
	local weapon = player:GetAttribute("Gear_Weapon")
	local skillId = if type(weapon) == "string" then WeaponSkillConfig.ByWeapon[weapon] else nil
	local skill = if skillId then (WeaponSkillConfig.Skills :: any)[skillId] else nil
	if kit == nil or skill == nil or skill.ActionId ~= actionId then
		return false
	end
	-- Gauche 4: only while the weapon skill sits on one of the skill buttons.
	for i = 1, ClassSkillConfig.Slots do
		if player:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) == ClassSkillConfig.WeaponSlotId then
			return true
		end
	end
	return false
end

-- Sets up a freshly spawned character for the player's kit.
function KitService.applyCharacter(player: Player, character: Model, humanoid: Humanoid)
	local kit = KitService.getKit(player)
	character:SetAttribute(KIT_ATTRIBUTE, if kit then kit.Name else "")
	humanoid.WalkSpeed = KitService.walkSpeed(character)
	KitService.refillAmmo(player)
	if kit then
		-- Real model if the place has one (weapons attach to it). A model that already carries its own
		-- weapons (attribute HasOwnWeapons = true, e.g. the imported tank) gets no PLACEHOLDER weapons,
		-- but its kit's real weapon models (WeaponAttach, e.g. the Storm Maces) still attach (QUINN:
		-- skipping attach entirely meant the maces never appeared and the baked ones stayed).
		local visual = ModelSwap.applyCharacter(character, kit.Name)
		local hasOwn = visual ~= nil and visual:GetAttribute("HasOwnWeapons") == true
		local builds = ModelSwapConfig.BuildKitWeapons[kit.Name] == true -- (the tank's approved rods)
		if not hasOwn or builds or ModelSwapConfig.WeaponAttach[kit.Name] ~= nil then
			KitVisuals.attach(character, kit.Name, hasOwn and not builds)
		end
		-- Armour set on a rigged visual (ArmorSetConfig.Worn; visual only).
		ArmorMount.attach(character, kit.Name, visual)
	end
end

-- Limited ammo (archer Q4): fills the player's "Arrows" attribute; nil when the kit has no ammo limit.
-- Called on spawn and by the wave director between waves.
function KitService.refillAmmo(player: Player)
	local kit = KitService.getKit(player)
	player:SetAttribute("Arrows", if kit and kit.Ammo then kit.Ammo else nil)
end

-- Changes a player's kit. respawn (default true): they get a new character with it, and
-- onSpawned(character) runs once it exists (e.g. to place it). A new character means a full
-- rebuild: health, speed, moves and cooldowns come from the new kit; no old state survives.
function KitService.setKit(player: Player, kitName: string, respawn: boolean?, onSpawned: ((Model) -> ())?): boolean
	if kitName ~= "" and not Kits.get(kitName) then
		return false
	end
	chosen[player] = kitName
	player:SetAttribute("Class", kitName)
	if respawn ~= false then
		task.spawn(function()
			player:LoadCharacterAsync()
			local character = player.Character
			if character and onSpawned then
				onSpawned(character)
			end
		end)
	end
	return true
end

-- Respawns every player who currently has this kit (after its picks changed in Studio).
function KitService.respawnAll(kitName: string)
	for _, player in Players:GetPlayers() do
		if KitService.getKitName(player) == kitName then
			task.spawn(function()
				player:LoadCharacterAsync()
			end)
		end
	end
end

function KitService.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		chosen[player] = nil
	end)
end

return KitService

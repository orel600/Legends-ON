--!strict
-- Character select, server side. The server owns the class: the client only asks
-- (KitSelect remote function, validated and rate-limited) and gets back ok + a reason.
-- Rules (docs/concept/character-select-v1.md):
--   * refused inside a run, while standing on the start pad, or while Downed / Dead
--     (Q3 = BetweenRooms also allows the pause before a new room's first wave);
--   * refused for a class that is not available yet, not unlocked, or (Q2 = Forbidden) taken.
--     Forbidden is ALSO enforced at the start pad (WaveDirector): everyone starts with DefaultKit, so
--     duplicates only matter for a run; the first player on the pad keeps a class, later ones with
--     the same class are prompted to step off and pick another, and the countdown waits for that;
--   * Q1 = Once: after the first explicit choice the class is final;
--   * applying goes through KitService.setKit (full rebuild: new character, nothing carried over);
--   * LastClass is saved (Q4 = Remember) and validated on load: unknown -> "" and DefaultKit is used.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterSelectConfig = require(ReplicatedStorage.Shared.Config.CharacterSelectConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local SelectChoices = require(ReplicatedStorage.Shared.SelectChoices)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local WaveDirector = require(script.Parent.WaveDirector)
local MovementService = require(script.Parent.MovementService)
local WorldZones = require(ReplicatedStorage.Shared.WorldZones)

local KitSelectService = {}

local function classInfo(id: string): CharacterSelectConfig.ClassInfo?
	for _, info in CharacterSelectConfig.Classes do
		if info.Id == id then
			return info
		end
	end
	return nil
end

-- A class id that can actually be played right now (listed, available, and a built kit).
local function isPlayable(id: string): boolean
	local info = classInfo(id)
	return info ~= nil and info.Available and Kits.get(id) ~= nil
end

local function isUnlocked(player: Player, id: string): boolean
	local data = PlayerData.get(player)
	local unlocked = if data then data.UnlockedClasses else nil
	return type(unlocked) ~= "table" or table.find(unlocked, id) ~= nil
end

-- Why `player` may not switch to `id` right now, or nil if they may.
function KitSelectService.refusal(player: Player, id: string): string?
	local Choices = SelectChoices.get()
	if not isPlayable(id) then
		return "That class is coming soon"
	end
	if not isUnlocked(player, id) then
		return "That class is locked"
	end
	if KitService.getKitName(player) == id then
		return nil -- re-confirming the current class is always fine
	end
	-- only the run's own players are held to the run's rules (audit 2.12 #2)
	if WaveDirector.isInRun(player) then
		if not (Choices.WhereSwitch == "BetweenRooms" and WaveDirector.isRoomTransitionPause()) then
			return if Choices.WhereSwitch == "BetweenRooms"
				then "You can only change class in the start area or between rooms"
				else "You can only change class in the start area"
		end
	end
	if WaveDirector.isOnPad(player) then
		return "Step off the start pad to change class"
	end
	local character = player.Character
	local combatant = if character then HealthService.get(character) else nil
	if not combatant or not combatant.alive or combatant.downed then
		return "You can't change class while down"
	end
	if Choices.WhenChoose == "Once" then
		local data = PlayerData.get(player)
		local last = if data then data.LastClass else ""
		if type(last) == "string" and last ~= "" and last ~= id then
			return "Your class is final"
		end
	end
	if Choices.Duplicates == "Forbidden" then
		for _, other in Players:GetPlayers() do
			if other ~= player and KitService.getKitName(other) == id then
				return `{other.DisplayName} already plays that class`
			end
		end
	end
	return nil
end

local function remember(player: Player, id: string)
	local Choices = SelectChoices.get()
	local data = PlayerData.get(player)
	if data and (Choices.Remember or Choices.WhenChoose == "Once") then
		data.LastClass = id
	end
	player:SetAttribute("LastClass", if Choices.Remember then id else "")
end

-- Applies a class (already checked). Mid-run (Q3 = B) the new character is placed in the room.
-- In the open world the new hero stands where the old one stood (Asta, PR 238 check 4.12: a class
-- change at Frost Pass sent you to the town centre, a long walk back).
local function apply(player: Player, id: string)
	local inRun = WaveDirector.isInRun(player)
	local old = player.Character
	local stayAt: CFrame? = nil
	if not inRun and old and WorldZones.isOverworld(player:GetAttribute("Zone")) then
		local root = old:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			stayAt = root.CFrame
		end
	end
	KitService.setKit(player, id, true, function(character: Model)
		if inRun then
			WaveDirector.placeInActiveRoom(character)
		elseif stayAt then
			if character:WaitForChild("HumanoidRootPart", 5) and character.Parent then
				MovementService.exempt(character, 2) -- a server move, so the movement check is told
				character:PivotTo(stayAt)
			end
		end
	end)
	remember(player, id)
end

-- On load: validate the saved LastClass (never trust it) and use it when remembering is on.
local function onLoaded(player: Player, data: { [string]: any })
	local Choices = SelectChoices.get()
	local last = data.LastClass
	if type(last) ~= "string" or (last ~= "" and not isPlayable(last)) then
		data.LastClass = "" -- overwritten on the next save
		last = ""
	end
	player:SetAttribute("LastClass", if Choices.Remember then last else "")
	local wanted = if Choices.Remember and last ~= "" then last else CombatConfig.DefaultKit
	if wanted == KitService.getKitName(player) then
		player:SetAttribute("Class", wanted)
		return
	end
	-- Mid-run joiners have no character yet: just set the class, they spawn with it later.
	local respawn = not WaveDirector.isInRun(player)
	KitService.setKit(player, wanted, respawn, nil)
end

local function validateRequest(id: any, ...: any): boolean
	return select("#", ...) == 0 and type(id) == "string" and #id <= 32
end

-- Register before PlayerData.start() and before Remotes.publish().
function KitSelectService.start()
	PlayerData.onLoaded(onLoaded)
	Players.PlayerAdded:Connect(function(player: Player)
		player:SetAttribute("Class", KitService.getKitName(player))
	end)
	Remotes.onInvoke("KitSelect", validateRequest, function(player: Player, id: any): any
		local reason = KitSelectService.refusal(player, id :: string)
		if reason then
			return { ok = false, reason = reason }
		end
		if KitService.getKitName(player) ~= id then
			apply(player, id)
		else
			remember(player, id)
		end
		return { ok = true }
	end)
end

return KitSelectService

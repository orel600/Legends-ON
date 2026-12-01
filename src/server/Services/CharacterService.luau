--!strict
-- Turns every player character into a combatant, and keeps Roblox's own death in sync.
-- Respawn uses Roblox's character respawn; HealthService.onSpawned fires for each new character.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HealthService = require(script.Parent.HealthService)
local KitService = require(script.Parent.KitService)
local PlayerService = require(script.Parent.PlayerService)

local CharacterService = {}

local function onCharacter(player: Player, character: Model)
	local found = character:WaitForChild("Humanoid", CombatConfig.CharacterLoadSeconds)
	if not found or not found:IsA("Humanoid") then
		warn(`CharacterService: no Humanoid for {player.Name}; not a combatant`)
		return
	end
	-- CharacterAdded can fire before Roblox parents the character to the workspace (seen in a
	-- Studio Play 25.11: Parent still nil after the Humanoid arrived), so wait for the parent
	-- instead of giving up; otherwise the player never becomes a combatant (HUD "HP 0 / 1",
	-- the stage pad never sees them, they cannot fight).
	local deadline = os.clock() + CombatConfig.CharacterLoadSeconds
	while character.Parent == nil and player.Character == character and os.clock() < deadline do
		task.wait()
	end
	if player.Character ~= character or character.Parent == nil then
		return -- replaced or removed while we waited
	end
	local humanoid = found :: Humanoid
	-- Player bodies are in the "Players" collision group (they never collide with creatures).
	local function setGroup(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = CombatConfig.CollisionGroups.Players
		end
	end
	for _, part in character:GetDescendants() do
		setGroup(part)
	end
	character.DescendantAdded:Connect(setGroup)
	-- Our own bars replace Roblox's overhead health display.
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	KitService.applyCharacter(player, character, humanoid)
	HealthService.register(character, KitService.maxHealth(player), player)
	humanoid.Died:Connect(function()
		HealthService.kill(character, nil)
	end)
end

-- Register before PlayerService.start().
function CharacterService.start()
	Players.RespawnTime = CombatConfig.PlayerRespawnSeconds
	PlayerService.onJoin(function(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end)
end

return CharacterService

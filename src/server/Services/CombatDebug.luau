--!strict
-- Studio-only test commands, typed in chat: "/dbg <command> [args]". See CombatConfig.Debug.
-- Does nothing on live servers, whatever the config says. Commands act on the sender only
-- (except "dummyhp", which sets every NPC).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local AttackService = require(script.Parent.AttackService)
local HealthService = require(script.Parent.HealthService)
local NpcService = require(script.Parent.NpcService)

local Debug = CombatConfig.Debug

local CombatDebug = {}

local function finite(text: string?): number?
	local value = if text then tonumber(text) else nil
	if value and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return nil
end

local function getRoot(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function groundBelow(position: Vector3, ignore: Instance): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore }
	local result = workspace:Raycast(position + Vector3.yAxis * 5, Vector3.yAxis * -50, params)
	return if result then result.Position else position
end

local function run(player: Player, text: string)
	local args = string.split(text, " ")
	local command = string.lower(args[2] or "")
	local character = player.Character
	local root = if character then getRoot(character) else nil
	if not character or not root then
		warn("[Debug] no character")
		return
	end

	if command == "dummy" then
		local front = root.Position + root.CFrame.LookVector * Debug.DummySpawnDistance
		NpcService.spawn(Debug.DummyType, groundBelow(front, character), NpcService.getFolder())
		print(`[Debug] {player.Name}: spawned {Debug.DummyType}`)
	elseif command == "hp" then
		local value = finite(args[3])
		if value then
			HealthService.setHealth(character, value)
			print(`[Debug] {player.Name}: hp {value}`)
		end
	elseif command == "dummyhp" then
		local value = finite(args[3])
		if value then
			for _, model in NpcService.getAll() do
				HealthService.setHealth(model, value)
			end
			print(`[Debug] {player.Name}: all NPC hp {value}`)
		end
	elseif command == "god" then
		local combatant = HealthService.get(character)
		if combatant then
			HealthService.setInvulnerable(character, not combatant.invulnerable)
			print(`[Debug] {player.Name}: god mode {combatant.invulnerable}`)
		end
	elseif command == "tp" then
		local x, y, z = finite(args[3]), finite(args[4]), finite(args[5])
		if x and y and z then
			character:PivotTo(CFrame.new(x, y, z))
			print(`[Debug] {player.Name}: teleported to {x} {y} {z}`)
		end
	elseif command == "stun" then
		local seconds = finite(args[3])
		if seconds then
			AttackService.stun(character, math.clamp(seconds, 0, Debug.MaxStunSeconds))
			print(`[Debug] {player.Name}: stunned {seconds}s`)
		end
	else
		warn("[Debug] commands: dummy | hp <n> | dummyhp <n> | god | tp <x> <y> <z> | stun <s>")
	end
end

function CombatDebug.start()
	if not (RunService:IsStudio() and Debug.Enabled) then
		return
	end
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local command = Instance.new("TextChatCommand")
		command.Name = "CombatDebugCommand"
		command.PrimaryAlias = Debug.CommandAlias
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then
				run(player, text)
			end
		end)
		command.Parent = TextChatService
	else
		Players.PlayerAdded:Connect(function(player: Player)
			player.Chatted:Connect(function(text: string)
				if string.sub(text, 1, #Debug.CommandAlias) == Debug.CommandAlias then
					run(player, text)
				end
			end)
		end)
	end
	print(`[Debug] combat debug commands on ({Debug.CommandAlias})`)
end

return CombatDebug

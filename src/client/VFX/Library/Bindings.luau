--!strict
-- Connects library effects to the game. The bindings are data (VFXLibraryConfig.Bindings), so no live attack
-- changes until one is added on purpose. Two triggers (`On`):
--   "Strike" (default): the action's strike, when the attacker's ActionState turns Active after its
--            AttackStarted (a landing plays on a whiff too). Played on the floor under the attacker.
--   "Hit":   the server's confirmed hit (CombatEvent "Hit"), at its hitPos.
-- Both come from events every client already gets; nothing is sent. One play per attacker per action.
-- Benchmark B is on the benchmark hero's Skyfall landing this way (Orel 12-04: one VFX attached to the one
-- sample character).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bench = require(ReplicatedStorage.Shared.Config.BenchmarkLookConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WarriorFXConfig = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)

local Bindings = {}

local ONCE_SECONDS = 0.35 -- one effect per attacker per action, not one per target hit
local STRIKE_WAIT_SECONDS = 3 -- an AttackStarted whose strike never comes (interrupted) is dropped
local last: { [Instance]: number } = {}

type Binding = {
	Class: string,
	Action: string,
	Effect: string,
	On: string?,
	Palette: string?,
	Scale: number?,
	Intensity: number?,
	Benchmark: boolean?, -- only while workspace "BenchmarkLook" is on (BenchmarkLookConfig, live A/B)
}

-- (an attacker's entry goes once its model has left: respawns and despawned monsters never pile up)
local function prune()
	for model in last do
		if not model.Parent then
			last[model] = nil
		end
	end
end

local function classOf(model: Instance?): string?
	local player = if typeof(model) == "Instance" then Players:GetPlayerFromCharacter(model) else nil
	local class = if player then player:GetAttribute("Class") else nil
	return if type(class) == "string" then class else nil
end

local function find(class: string?, actionId: any, on: string): Binding?
	if not class or type(actionId) ~= "string" then
		return nil
	end
	for _, b in Cfg.Bindings :: { Binding } do
		local off = b.Benchmark == true and not Bench.on() -- (the A/B switch is off: the old look)
		-- Warrior AAA (12-10): with the Storm kit on, the Warrior's moves are the Storm kit's alone; no
		-- library effect plays over them. Other classes' bindings are untouched. Storm off = as before.
		off = off or (b.Class == "Warrior" and WarriorFXConfig.Storm == true)
		if not off and b.Class == class and (b.On or "Strike") == on and string.match(actionId, b.Action) then
			return b
		end
	end
	return nil
end

-- True when a library binding (Strike or Hit) would play for this class + action right now.
function Bindings.covers(class: string, actionId: string): boolean
	return find(class, actionId, "Strike") ~= nil or find(class, actionId, "Hit") ~= nil
end

local function once(attacker: Instance): boolean
	local now = os.clock()
	if last[attacker] and now - last[attacker] < ONCE_SECONDS then
		return false
	end
	last[attacker] = now
	return true
end

function Bindings.start(lib: any)
	if #Cfg.Bindings == 0 then
		return
	end
	local function play(b: Binding, at: Vector3, attacker: Instance)
		lib.Play(b.Effect, at, { Color = b.Palette, Scale = b.Scale, Intensity = b.Intensity, Owner = attacker })
	end
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if type(payload) ~= "table" or typeof(payload.attacker) ~= "Instance" then
			return
		end
		local attacker: Instance = payload.attacker
		prune()
		if kind == "Hit" and typeof(payload.hitPos) == "Vector3" then
			local b = find(classOf(attacker), payload.actionId, "Hit")
			if b and once(attacker) then
				play(b, payload.hitPos, attacker)
			end
		elseif kind == "AttackStarted" and attacker:IsA("Model") then
			local b = find(classOf(attacker), payload.actionId, "Strike")
			if not b then
				return
			end
			local character = attacker :: Model
			local connection: RBXScriptConnection
			connection = character:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
				if character:GetAttribute(CombatConfig.ActionStateAttribute) ~= "Active" then
					return
				end
				connection:Disconnect()
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and once(character) then
					-- at the feet (the layers' Offsets lift the burst from there), not at the waist
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local down = root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2)
					play(b, root.Position - Vector3.yAxis * down, character)
				end
			end)
			task.delay(STRIKE_WAIT_SECONDS, function()
				connection:Disconnect()
			end)
		end
	end)
end

return Bindings

--!strict
-- Connects library effects to the game: plays a library effect on the server's confirmed hits of a class
-- action (CombatEvent "Hit", same event the class kits use; nothing is sent). The bindings are data
-- (VFXLibraryConfig.Bindings), empty by default, so no live attack changes until one is added on purpose.
-- Benchmark B goes on the benchmark hero's heavy hit this way (Orel 12-04: one VFX attached to the one
-- sample character).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local Bindings = {}

local ONCE_SECONDS = 0.35 -- one impact per attacker per action, not one per target hit
local last: { [Instance]: number } = {}

local function classOf(model: Instance?): string?
	local player = if typeof(model) == "Instance" then Players:GetPlayerFromCharacter(model) else nil
	local class = if player then player:GetAttribute("Class") else nil
	return if type(class) == "string" then class else nil
end

function Bindings.start(lib: any)
	if #Cfg.Bindings == 0 then
		return
	end
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" or typeof(payload.hitPos) ~= "Vector3" then
			return
		end
		local actionId = payload.actionId
		local class = classOf(payload.attacker)
		for _, b in Cfg.Bindings do
			if b.Class == class and type(actionId) == "string" and string.match(actionId, b.Action) then
				local now = os.clock()
				if last[payload.attacker] and now - last[payload.attacker] < ONCE_SECONDS then
					break
				end
				last[payload.attacker] = now
				lib.Play(b.Effect, payload.hitPos, {
					Color = b.Palette,
					Scale = b.Scale,
					Intensity = b.Intensity,
					Owner = payload.attacker,
				})
				break
			end
		end
	end)
end

return Bindings

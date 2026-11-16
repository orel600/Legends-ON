--!strict
-- NPC types and where they spawn. Placeholder: one stand-still training dummy, no AI.

export type NpcType = {
	MaxHealth: number,
	RespawnSeconds: number,
	BodySize: Vector3,
	HeadSize: number,
	Color: Color3,
	DeadTransparency: number,
}

export type NpcSpawn = { Type: string, Position: Vector3 } -- Position = ground point under the NPC

local NpcConfig = {
	FolderName = "Npcs", -- Workspace folder the server puts NPCs in

	Types = {
		TrainingDummy = {
			MaxHealth = 200, -- PLACEHOLDER
			RespawnSeconds = 5,
			BodySize = Vector3.new(2, 5, 2),
			HeadSize = 1.6,
			Color = Color3.fromRGB(194, 160, 110),
			DeadTransparency = 0.7,
		} :: NpcType,
	} :: { [string]: NpcType },

	-- Two dummies side by side, both inside TestStrike's 5-wide box, so multi-target hits can be tested.
	Spawns = {
		{ Type = "TrainingDummy", Position = Vector3.new(-2, 0, -20) },
		{ Type = "TrainingDummy", Position = Vector3.new(2, 0, -20) },
	} :: { NpcSpawn },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(NpcConfig)

return NpcConfig

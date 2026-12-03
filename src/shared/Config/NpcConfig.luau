--!strict
-- NPC types and where they spawn. Placeholder: one stand-still training dummy, no AI.

export type NpcType = {
	MaxHealth: number,
	RespawnSeconds: number,
	BodySize: Vector3,
	HeadSize: number,
	Color: Color3,
	DeadTransparency: number,
	CannotBeGrabbed: boolean, -- bosses / big creatures: no grab, lift or pull
}

-- Position = ground point under the NPC; Yaw = degrees it turns from facing -Z (180 = faces +Z, the player spawn).
export type NpcSpawn = { Type: string, Position: Vector3, Yaw: number }

local NpcConfig = {
	FolderName = "Npcs", -- Workspace folder the server puts NPCs in
	FaceColor = Color3.fromRGB(30, 30, 30), -- small marker on an NPC's front, so testers see where it faces
	-- Zora 2 (2.12): straw dummies on a post instead of tan boxes (NpcService.strawLook). The Body box
	-- stays as the invisible hit box. nil = the old test boxes.
	Look = {
		Wood = Color3.fromRGB(120, 82, 50),
		WoodDark = Color3.fromRGB(86, 58, 36),
		Straw = Color3.fromRGB(214, 180, 96),
		StrawDark = Color3.fromRGB(184, 148, 70),
		Rope = Color3.fromRGB(110, 78, 46),
		Sack = Color3.fromRGB(200, 170, 120),
		Target = { -- painted rings, outside in
			{ Size = 0.52, Color = Color3.fromRGB(235, 230, 215) },
			{ Size = 0.38, Color = Color3.fromRGB(196, 52, 46) },
			{ Size = 0.22, Color = Color3.fromRGB(235, 230, 215) },
			{ Size = 0.09, Color = Color3.fromRGB(196, 52, 46) },
		},
	},

	Types = {
		TrainingDummy = {
			MaxHealth = 200, -- PLACEHOLDER
			RespawnSeconds = 5,
			BodySize = Vector3.new(2, 5, 2),
			HeadSize = 1.6,
			Color = Color3.fromRGB(194, 160, 110),
			DeadTransparency = 0.7,
			CannotBeGrabbed = false,
		} :: NpcType,
		-- Test stand-in for a boss / big creature: tests the "cannot be grabbed/lifted" flag.
		HeavyDummy = {
			MaxHealth = 400, -- PLACEHOLDER
			RespawnSeconds = 5,
			BodySize = Vector3.new(4, 7, 4),
			HeadSize = 2.4,
			Color = Color3.fromRGB(120, 90, 70),
			DeadTransparency = 0.7,
			CannotBeGrabbed = true,
		} :: NpcType,
	} :: { [string]: NpcType },

	-- Two dummies side by side, both inside TestStrike's 5-wide box, so multi-target hits can be tested.
	-- Release checklist (MINOR, "dummies block the passage"): they stood at x -2 / 2, right on the
	-- cobbled street from the fountain to the plaza (TownConfig.Streets, x -5..5). Now they sit east of
	-- it, inside the training yard (TownConfig.TrainingYard, x -10..22), with the street left clear.
	Spawns = {
		{ Type = "TrainingDummy", Position = Vector3.new(8, 0, -20), Yaw = 180 },
		{ Type = "TrainingDummy", Position = Vector3.new(12, 0, -20), Yaw = 180 },
		{ Type = "HeavyDummy", Position = Vector3.new(18, 0, -20), Yaw = 180 },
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

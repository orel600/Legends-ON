--!strict
-- Daily quests: each player gets QuestsPerDay quests from the pool every UTC day (same 3 all day,
-- picked from the day + the player's id). Finishing one pays its coins at once.
-- Kind = what counts (QuestService): "Kill" (creatures you finish), "BossKill", "WaveCleared",
-- "StageWon", "NightmareWon", "Stage2Won", "Upgrade" (forge / perk buys), "CoinsEarned",
-- open world (audit 2.12): "Gathered" (wood / stone), "Errand", "CampCleared", "Treasure"
-- (secret chests + caches), "WorldBoss".
-- PROPOSAL numbers (Nir 24.11): tune after a real playtest.

export type Quest = {
	Id: string,
	Kind: string,
	Goal: number,
	Coins: number,
	Text: string, -- player-facing; {goal} is replaced with Goal
	NeedsNightmare: boolean?, -- only offered to players who unlocked Nightmare
	NeedsStage2: boolean?, -- only offered to players who cleared Stage 2 before (it needs 2+ players)
	NeedsArena: boolean?, -- only offered to players who cleared Stage 1 before (the arena is optional)
}

local QuestConfig = {
	QuestsPerDay = 3,
	Pool = {
		{ Id = "kill40", Kind = "Kill", Goal = 40, Coins = 40, Text = "Defeat {goal} creatures" },
		{ Id = "kill100", Kind = "Kill", Goal = 100, Coins = 90, Text = "Defeat {goal} creatures" },
		{ Id = "gather30", Kind = "Gathered", Goal = 30, Coins = 40, Text = "Gather {goal} wood or stone" },
		{ Id = "errand2", Kind = "Errand", Goal = 2, Coins = 50, Text = "Finish {goal} town errands" },
		{ Id = "camp2", Kind = "CampCleared", Goal = 2, Coins = 60, Text = "Clear {goal} monster camps" },
		{ Id = "treasure2", Kind = "Treasure", Goal = 2, Coins = 50, Text = "Open {goal} hidden chests or caches" },
		{ Id = "worldboss1", Kind = "WorldBoss", Goal = 1, Coins = 100, Text = "Help defeat a world boss" },
		{
			Id = "waves8",
			Kind = "WaveCleared",
			Goal = 8,
			Coins = 50,
			Text = "Clear {goal} arena waves",
			NeedsArena = true,
		},
		{ Id = "boss1", Kind = "BossKill", Goal = 1, Coins = 60, Text = "Defeat an arena boss", NeedsArena = true },
		{ Id = "win1", Kind = "StageWon", Goal = 1, Coins = 80, Text = "Clear Stage 1", NeedsArena = true },
		{ Id = "upgrade1", Kind = "Upgrade", Goal = 1, Coins = 30, Text = "Buy an upgrade at the forge or trainer" },
		{ Id = "earn300", Kind = "CoinsEarned", Goal = 300, Coins = 60, Text = "Earn {goal} coins" },
		{
			Id = "nightmare1",
			Kind = "NightmareWon",
			Goal = 1,
			Coins = 150,
			Text = "Clear Stage 1 on Nightmare",
			NeedsNightmare = true,
		},
		{
			Id = "stage2",
			Kind = "Stage2Won",
			Goal = 1,
			Coins = 150,
			Text = "Clear Stage 2",
			NeedsStage2 = true,
		},
	} :: { Quest },
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(QuestConfig)
return QuestConfig

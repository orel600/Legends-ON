--!strict
-- Hero levels 1-50 (Nir 29.11, idea board pick #1). One level per player, shared by all classes,
-- saved in PlayerData (Level, Xp = progress inside the current level). Read by the server's
-- LevelService and by the client's XpBar (curve, unlock lines, auras).
-- XP comes from gathering, creatures, camps, bounties, quests and arena waves (LevelService).
-- Other systems gate on level with LevelService.atLeast(player, n) and can list their unlock in
-- Unlocks below (or at runtime with LevelService.addUnlock) so it shows in the level-up popup.
-- All numbers are PROPOSALS: tune after playtests.

export type Unlock = {
	Text: string, -- player-facing line in the level-up popup, e.g. "Aura: Ember"
	Aura: string?, -- an Auras key: from this level on the hero glows in this colour
}

export type Aura = {
	Color: Color3,
	Rate: number, -- particles per second (kept low for phones)
}

local LevelConfig = {
	MaxLevel = 50,

	-- XP to go from level L to L + 1 = round(Base * L ^ Exponent).
	-- Level 2 takes 40 XP, level 10 about 1,100, level 50 about 13,700 (about 270,000 in total).
	Curve = { Base = 40, Exponent = 1.5 },

	-- XP per source. LevelService.addXp(player, amount, source) uses these via LevelService.reward().
	Xp = {
		Gather = 1, -- per wood / stone gathered (one hit = one item); 2 made chopping out-level fighting (audit 30.11)
		CreatureKill = 10, -- the player whose hit finished a creature (arena and wild)
		BossKill = 150, -- instead of CreatureKill when the creature is a boss
		CampClear = 40, -- every player near a wild camp when it is cleared
		CampNightScale = 1.5, -- camp clear at night
		Bounty = 120, -- the hunter's bounty paid
		Quest = 80, -- daily quest done
		WaveCleared = 20, -- arena wave cleared (first time in the run)
		StageWon = 250, -- any arena stage cleared (Normal, Nightmare, 2, 3)
	} :: { [string]: number },

	-- Hero power: stat points the player spends (StatsConfig / HeroStatsService, Nir 30.11).
	-- Replaced the automatic +1% health / damage per level from 11 on.

	-- Milestones. Auras are cosmetic; the stats come from stat points (StatsConfig).
	Unlocks = {
		[5] = { Text = "Aura: Ember", Aura = "Ember" },
		[10] = { Text = "Aura: Frost", Aura = "Frost" },
		[20] = { Text = "Aura: Verdant", Aura = "Verdant" },
		[30] = { Text = "Aura: Arcane", Aura = "Arcane" },
		[40] = { Text = "Aura: Solar", Aura = "Solar" },
		[50] = { Text = "Aura: Legend (max level!)", Aura = "Legend" },
	} :: { [number]: Unlock },

	Auras = {
		Ember = { Color = Color3.fromRGB(255, 130, 50), Rate = 3 },
		Frost = { Color = Color3.fromRGB(110, 210, 255), Rate = 3 },
		Verdant = { Color = Color3.fromRGB(110, 235, 120), Rate = 4 },
		Arcane = { Color = Color3.fromRGB(190, 110, 255), Rate = 4 },
		Solar = { Color = Color3.fromRGB(255, 215, 80), Rate = 5 },
		Legend = { Color = Color3.fromRGB(255, 250, 225), Rate = 6 },
	} :: { [string]: Aura },
	AuraName = "LevelAura", -- the Attachment on the hero's HumanoidRootPart

	-- Level-up burst, played by every client at the hero who levelled (no server tweens).
	Burst = {
		Color = Color3.fromRGB(255, 215, 90),
		Particles = 36,
		RingSize = 18, -- studs across at its widest
		Seconds = 0.9,
		LightRange = 18,
		MaxDistance = 220, -- studs; farther heroes' bursts are skipped
	},

	-- XP bar: bottom centre, just above the coin counter.
	Bar = {
		Position = UDim2.new(0.5, 0, 1, -166),
		Anchor = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(300, 24),
		-- Gauche 3: phones get a lower, thinner bar (with the coins and health it covered the fight).
		CompactPosition = UDim2.new(0.5, 0, 1, -42),
		CompactSize = UDim2.fromOffset(260, 18),
		FillColor = Color3.fromRGB(120, 200, 255),
		MaxColor = Color3.fromRGB(255, 205, 70),
		FillSeconds = 0.35,
		CountUpSeconds = 0.6, -- the "x / y XP" number rolls up to the new value (feel pass 5.12)
		GainSeconds = 1.1, -- "+N XP" floats up this long
		PopupSeconds = 4, -- the "LEVEL UP" card stays this long (Asta's #153 run: 2.6 was gone before a quick second level)
		MergeSeconds = 10, -- a level up this soon after the last card updates it quietly (#153 run)
		StoryWaitSeconds = 14, -- a LEVEL UP card waits at most this long for story lines to finish (was 30)
	},
}

-- XP needed to go from `level` to level + 1 (0 at MaxLevel).
function LevelConfig.need(level: number): number
	if level >= LevelConfig.MaxLevel then
		return 0
	end
	return math.max(1, math.round(LevelConfig.Curve.Base * level ^ LevelConfig.Curve.Exponent))
end

-- The aura for a level: the highest unlocked one at or below it, or nil.
function LevelConfig.auraAt(level: number): string?
	local best: string?, bestLevel = nil, 0
	for at, unlock in LevelConfig.Unlocks do
		if unlock.Aura and at <= level and at > bestLevel then
			best, bestLevel = unlock.Aura, at
		end
	end
	return best
end

return LevelConfig

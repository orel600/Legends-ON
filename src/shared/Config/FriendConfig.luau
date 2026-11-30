--!strict
-- Friends bonus (Nir 30.11, idea #5): +10% coins and XP while a Roblox friend is in the same server,
-- plus Roblox's own "Invite friend" button. PROPOSAL numbers, tunable.
-- Open world only: Orel's arena rewards (waves, stage clears) are never boosted. Allow-lists below
-- name exactly which RewardService.addCoins reasons and LevelService XP sources get the bonus.

local FriendConfig = {
	Bonus = 0.10, -- +10%

	-- RewardService.addCoins reasons that get the bonus (open world).
	CoinReasons = {
		["wild camp"] = true,
		["wild boss"] = true,
		["wild elite"] = true,
		bounty = true,
		errand = true,
		quest = true,
		trade = true,
	} :: { [string]: boolean },

	-- LevelService.addXp sources that get the bonus (open world). Kill XP is skipped while the hero
	-- is inside the arena rooms (the arena's WaveCleared / StageWon are not listed at all).
	XpSources = {
		Gather = true,
		CreatureKill = true,
		BossKill = true,
		CampClear = true,
		Bounty = true,
		Quest = true,
		special = true,
	} :: { [string]: boolean },

	-- Player attribute the server sets (true while the bonus is on); the client reads it.
	Attribute = "FriendBonus",

	-- HUD (top row, right of Menu / Class / Party: x 12..318).
	Button = {
		Text = "Invite",
		Position = UDim2.fromOffset(326, 60),
		Size = UDim2.fromOffset(100, 44),
		ClickCooldown = 2, -- seconds between prompts
	},
	Badge = {
		Text = "Friend bonus +10%",
		Position = UDim2.fromOffset(434, 70), -- right of the Invite button, same row (clear of the XP bar on small phones)
		Size = UDim2.fromOffset(160, 24),
	},
}

return table.freeze(FriendConfig)

--!strict
-- "Start over": the button that puts one player's SAVED data back to the template, so the weekly
-- fresh-eyes session (docs/concept/fresh-eyes-note.md) can start from zero without a debug command
-- (rule 4 of that protocol forbids them). The server does the reset and then disconnects the
-- player; the fresh save is loaded on their next join.
--
-- WHO MAY USE IT. The request was "the test/dev place only, behind a flag that is off on live", but
-- this experience is ONE place: .github/workflows save AND publish the same place id
-- (ROBLOX_TEST_PLACE_ID), so a published version IS the live game and a place check cannot tell the
-- two apart. The gate is therefore the PLAYER, not the place, which is strictly tighter:
--   Enabled (below) must be true, AND the player must be
--     * in Studio, or
--     * the owner of the experience (game.CreatorId when a user owns it: Orel), or
--     * listed in AllowedUserIds.
-- Everyone else never receives the button and is refused if they ask for it anyway. Set Enabled to
-- false to take the button away from everybody, including the owner.
local StartOverConfig = {
	-- Master switch. false = nobody, anywhere, however they ask.
	Enabled = true,

	-- Extra players allowed besides the owner and Studio. Nir's user id goes here when Orel gives
	-- it; an id written here is allowed on the live game too, so nothing else belongs in this list.
	-- A group-owned experience has no user owner, so there this list is the only way in.
	AllowedUserIds = {
		11983118048, -- RonRonNoa29 (Nir). Orel approved his access 2026-12-02, through MAX.
	} :: { number },

	-- Set on the Player when the server allows them the button, so the Settings row can appear
	-- without a message that could be sent before the client is listening.
	AllowedAttribute = "StartOverAllowed",

	-- The second confirmation must arrive this soon after the first, or the token dies unused.
	ConfirmSeconds = 20,

	-- After an ask (taken or refused), the next ask from the same player waits this long.
	CooldownSeconds = 10,

	-- Never reset in the middle of a run: the wave director holds the player's room, health and
	-- place in the wave, and nothing good comes of pulling their data out from under it.
	RequireIdleRun = true,

	-- What the player sees when they are disconnected, right after the reset is written.
	KickMessage = "Your save has been reset. Rejoin to start over from zero.",

	-- Shown on the confirmation card. Player-facing text, so: English, short, no jargon.
	CardTitle = "START OVER",
	CardBody = "This erases your save in this game: level and stat points, coins, gear, perks,"
		.. " story, errands, trophies and best times. You will be disconnected, and the next time"
		.. " you join you begin from zero.\n\nThis cannot be undone.",
	YesText = "Yes, erase my save",
	NoText = "Keep my save",
}

return table.freeze(StartOverConfig)

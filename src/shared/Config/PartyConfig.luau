--!strict
-- Parties and the stage pads (Nir 24.11: stages 2-3 need 2+ players). PROPOSAL, tunable.
-- A party = friends who play together. Standing on a stage pad = ready.
--   Mode "Open" (default): everyone standing on the pad plays, party or not (players waiting on the
--     pad fill the run). A party on the pad waits up to WaitForPartySeconds for its members who are
--     still in the lobby before the countdown runs.
--   Mode "PartyOnly": the pad is taken by the party of the first player on it; others on the pad
--     are told to wait. (Orel + Nir's open question "friends only vs anyone": this is the switch.)
-- Note: WaveConfig.Run.PullAllPlayersIntoRun = true still pulls EVERYONE in the server into a run;
-- the party rules decide who is needed on the pad, not who gets pulled.

local PartyConfig = {
	Mode = "Open" :: "Open" | "PartyOnly",
	MaxSize = 4,
	InviteSeconds = 30, -- an invite expires after this
	InviteFriendsOnly = false, -- true: you can only invite your Roblox friends
	WaitForPartySeconds = 20,
}

return table.freeze(PartyConfig)

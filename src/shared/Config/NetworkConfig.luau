--!strict
-- Network settings: every remote the game uses, and how often each player may call it.
-- Data module pattern: one table per system, numbers here, logic elsewhere.
-- To add a remote: add one entry to Remotes, then register its handler on the server.

export type RemoteKind = "Event" | "Function"

export type RemoteSpec = {
	Kind: RemoteKind,
	MaxRequests: number, -- calls allowed per player inside one window
	WindowSeconds: number,
}

local NetworkConfig = {
	-- Folder the server creates in ReplicatedStorage. Unique name so it never collides with other content.
	FolderName = "CoreRemotes",
	ClientWaitSeconds = 10, -- how long the client waits for a remote before warning

	-- Orphan remotes left in the place file (QUINN, docs/qa/unify-1202.md): an old "Remotes" folder in
	-- ReplicatedStorage from before CoreRemotes, holding remotes that no script in src/ creates or
	-- handles. Clients could still fire them and nothing would answer. The server removes exactly these
	-- names at boot and logs each one; anything else in that folder is left alone and named in the log.
	Orphans = {
		FolderName = "Remotes",
		Names = { "BuyItem", "OpenShop", "CastSkill", "SkillFx", "ChopFx" },
	},

	Remotes = {
		-- Smoke test: the client asks, the server answers with its clock. Safe to keep for QA.
		Ping = { Kind = "Function", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: "I want to use action X, aiming this way". Cooldowns do the real gating.
		-- (actionId, aim [, lockOnTarget])
		AttackRequest = { Kind = "Event", MaxRequests = 10, WindowSeconds = 1 } :: RemoteSpec,
		-- ("Start", actionId, aim) | ("Release", aim). The server times the charge.
		-- Start + Release + up to 8 aim updates per second while charging (CombatConfig.Client).
		ChargeRequest = { Kind = "Event", MaxRequests = 14, WindowSeconds = 1 } :: RemoteSpec,
		-- ("Start") | ("Stop"). The server times the parry window.
		GuardRequest = { Kind = "Event", MaxRequests = 8, WindowSeconds = 1 } :: RemoteSpec,
		-- ("Start", downedCharacter) | ("Stop"). The server checks range and time.
		ReviveRequest = { Kind = "Event", MaxRequests = 4, WindowSeconds = 1 } :: RemoteSpec,
		-- Server -> clients only (no server handler): attack starts and hits, for feedback.
		CombatEvent = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Server -> clients only: wave started/cleared, room unlocked, run lost/won.
		StageEvent = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: ("Ask") | ("Confirm", token). The test-place "Start over" button, which
		-- resets THIS player's save (StartOverService decides who may, and issues the token).
		StartOverRequest = { Kind = "Event", MaxRequests = 3, WindowSeconds = 5 } :: RemoteSpec,
		-- Server -> one client: the one-time confirm token, or the refusal to show on the card.
		-- (Whether the button may show at all is a Player attribute, StartOverConfig.AllowedAttribute.)
		StartOverState = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: "I'm ready" during the pause between waves (no arguments).
		ReadyRequest = { Kind = "Event", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: "take me out of the arena run" (no arguments). Bug hunt 6.12: a kid had no way out of the Retrying loop.
		LeaveRunRequest = { Kind = "Event", MaxRequests = 1, WindowSeconds = 2 } :: RemoteSpec,
		-- Client -> server: party ("Invite"/"Accept"/"Decline"/"Kick", userId) | ("Leave") | ("Sync").
		PartyRequest = { Kind = "Event", MaxRequests = 4, WindowSeconds = 1 } :: RemoteSpec,
		-- Server -> one client: their party and pending invites (PartyService).
		PartyState = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: travel to this waystone (place id, WorldDiscoveryConfig). Server checks it all.
		WaystoneTravel = { Kind = "Event", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: stat points ("Add", statId) | ("Reset"). Returns { ok, message } (HeroStatsService).
		StatRequest = { Kind = "Function", MaxRequests = 8, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: "I want this class" (class id). Answers { ok, reason }.
		KitSelect = { Kind = "Function", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: save one setting (key, value); PrefsService validates. Cosmetic only.
		SettingsSave = { Kind = "Event", MaxRequests = 8, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: the gear bag's tap (item id): wear it, or take it off (GearLootService).
		GearEquip = { Kind = "Event", MaxRequests = 6, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: the first-time tutorial reached this step (number). Cosmetic only.
		TutorialStep = { Kind = "Event", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: claim today's daily login reward (no arguments). DailyService checks the day.
		DailyClaim = { Kind = "Event", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Client -> server: wear an owned title from the Legends Book (title id, "" = none). BookService.
		BookTitle = { Kind = "Event", MaxRequests = 2, WindowSeconds = 1 } :: RemoteSpec,
		-- Server -> clients only: gathering show (swing / hit / fall / crumble / regrow), GatherService.
		GatherFx = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Gauche 4: client -> server (slot 1-2, slot id) to change a skill button (validated against
		-- the hero's level and class); the result comes back as player attributes SkillSlot1/2.
		SkillLoadout = { Kind = "Event", MaxRequests = 6, WindowSeconds = 1 } :: RemoteSpec,
		-- Server -> one client only: the main story's cards and lines (StoryService).
		StoryEvent = { Kind = "Event", MaxRequests = 0, WindowSeconds = 1 } :: RemoteSpec,
		-- Lucky 3: client -> server, one frame rate / memory sample per minute (PerfProbe, PerfConfig.Probe).
		PerfSample = { Kind = "Event", MaxRequests = 1, WindowSeconds = 45 } :: RemoteSpec,
	} :: { [string]: RemoteSpec },
}

-- Freeze every level so no script can change the limits at runtime.
for _, spec in NetworkConfig.Remotes do
	table.freeze(spec)
end
table.freeze(NetworkConfig.Remotes)
table.freeze(NetworkConfig.Orphans.Names)
table.freeze(NetworkConfig.Orphans)

return table.freeze(NetworkConfig)

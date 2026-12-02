--!strict
-- Phone performance numbers (Grey 2). Open world only: Orel's arena is not touched.
-- Server: WorldPerf sweeps the open-world folders once they are built (and keeps sweeping new parts,
-- e.g. regrown trees). Client: phone caps for the creature outline and town chickens.

local PerfConfig = {
	World = {
		Enabled = true,
		-- Workspace folders of the open world. A new zone can be added here, or its folder can get the
		-- attribute PerfSweep = true and WorldPerf picks it up as well.
		Folders = { "Town", "WildLands", "Gathering" },
		SweepAttribute = "PerfSweep",
		-- Nothing in the game listens to .Touched, so static parts never need touch events.
		NoTouchOnAnchored = true,
		-- Small static pieces (largest side under this, in studs) cast no shadow: barely visible, and
		-- every shadow caster costs on phones.
		SmallShadowStuds = 3,
		-- Print one line per folder (parts, shadow casters, lights, emitters) after the first sweep.
		Report = true,
		ReportDelaySeconds = 8, -- after start, so late builders (shops, trader) are counted too
	},

	-- Client, touch-only devices (phones, tablets), outside a run (the open world).
	Phone = {
		-- Red creature outline: each Highlight is an extra render pass, heavy on phone GPUs.
		RimMaxCount = 6, -- PC keeps ArenaConfig.Readability.CreatureRim.MaxCount (20)
		RimRange = 90, -- studs; PC keeps 160
		-- Town chickens animate only when the camera is this close (PC: TownConfig.Chickens.UpdateRange).
		ChickenUpdateRange = 120,
	},

	-- Real-device numbers (Lucky 3). Studio on a PC can't tell how a phone runs, so every client
	-- measures its own frame rate and memory and sends one small sample per window. The server
	-- prints it ([PerfProbe] in the server log) and keeps the last ones in a DataStore; the cloud
	-- smoke test prints them (PHONE lines in the save-test-place log). No names are stored.
	Probe = {
		Enabled = true,
		FirstAfterSeconds = 45, -- skip the join (loading, building the world) before the first window
		WindowSeconds = 60, -- one sample per minute of play
		HitchSeconds = 0.1, -- a frame longer than this counts as a hitch (a visible stutter)
		PauseSeconds = 1, -- a frame longer than this is the app paused / in the background: not counted
		-- Server side
		StoreName = "PerfProbe_v1",
		Key = "recent",
		Keep = 80, -- newest samples kept in the store
		FlushSeconds = 180, -- at most one DataStore write per server this often (+ one on shutdown)
	},
}

return PerfConfig

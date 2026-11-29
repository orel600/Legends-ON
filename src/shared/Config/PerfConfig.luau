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
}

return PerfConfig

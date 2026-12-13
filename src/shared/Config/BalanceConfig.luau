--!strict
-- ONE place to tune difficulty across stages and party sizes (Nir 24.11). Multipliers on top of the
-- per-wave numbers in WaveConfig (counts, HealthScalePerExtraPlayer) and on top of the hub's
-- Normal / Nightmare choice (HubConfig.Difficulty). 1 = unchanged. Index by stage, then by the
-- wave's live player count ([1] = solo; above the end = the last entry).
--   Health: creature max health      Damage: creature (and hazard) damage to players
--   Count: how many creatures each spawn group sends (rounded; a group that sends any sends >= 1)

export type Scale = { Health: { number }, Damage: { number }, Count: { number } }

local BalanceConfig = {
	Stages = {
		[1] = { Health = { 1, 1, 1, 1 }, Damage = { 1, 1, 1, 1 }, Count = { 1, 1, 1, 1 } }, -- Orel's tuned stage
		[2] = { Health = { 1, 1, 1, 1 }, Damage = { 1, 1, 1, 1 }, Count = { 1, 1, 1, 1 } },
		[3] = { Health = { 1, 1, 1, 1 }, Damage = { 1, 1, 1, 1 }, Count = { 1, 1, 1, 1 } },
	} :: { [number]: Scale },

	-- SOLO PLAY IN STAGES 2-3. ON since 9.12 (Nir: Orel meant "hard alone", not "locked alone").
	-- On: one player may start or continue into stages 2-3 (their pads and the stage-to-stage
	-- continue ignore MinPlayers), and a SOLO wave in stage 2+ gets these extra multipliers.
	-- A single place can also turn it on with a Workspace attribute of this name set to true:
	-- the "save test place" workflow sets it on Nir's test place only, so Orel's place is unchanged.
	-- Enabled = true reaches the live game on purpose: solo may enter stages 2-3 but still faces
	-- bigger waves than stage 1; groups of 2+ get the unscaled waves.
	SoloLaterStages = {
		Enabled = true,
		-- Studio counts as a dev place. Studio already lets a lone player into stages 2-3
		-- (WaveDirector.stageBlock returns nil there); this adds the three multipliers below, so a
		-- solo test in Orel's own place fights the same waves as the published test place, instead
		-- of party-sized ones. It can never affect a live server: there is no Studio there.
		StudioAlways = true,
		PlaceAttribute = "SoloLaterStages",
		Health = 0.7,
		Damage = 0.75,
		Count = 0.75,
	},
}

local function deepFreeze(t: { [any]: any })
	for _, value in t do
		if type(value) == "table" and not table.isfrozen(value) then
			deepFreeze(value)
		end
	end
	table.freeze(t)
end

deepFreeze(BalanceConfig)
return BalanceConfig

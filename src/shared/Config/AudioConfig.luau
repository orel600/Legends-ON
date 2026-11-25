--!strict
-- Music per zone and UI sounds (Gauche, client only). Ids are free Roblox-licensed library audio
-- (DistrokidOfficial / APMOfficial / ProSoundEffects / Roblox), found in the Creator Store 24.11.
-- Each entry lists CANDIDATE ids: the first that loads is used; none = silent (never an error).
-- Placeholder picks: audition in Studio and swap freely.

export type Track = {
	Ids: { number },
	Volume: number,
}

local AudioConfig = {
	MusicVolume = 0.35, -- the "Music" SoundGroup
	UiVolume = 0.6, -- the "UiSFX" SoundGroup
	CrossfadeSeconds = 2.5,
	MuteKey = Enum.KeyCode.M, -- toggles the music on/off (UI sounds stay)
	-- Between waves the fight track keeps playing, a bit quieter.
	PauseVolumeScale = 0.6,

	-- Zone -> track. Out of a run: the player's "Zone" attribute (Finral's town: "Town" inside the
	-- walls, "Meadow" outside); Town turns TownNight at night (Shared.TownClock, when present).
	-- In a run: Stage1 / Stage2, and Boss while a Boss-role creature lives.
	Music = {
		Town = { Ids = { 121655004195658, 105576319104998, 128687420936677 }, Volume = 0.8 }, -- Peaceful Kingdom
		TownNight = { Ids = { 136852274854349, 116720741626448 }, Volume = 0.7 }, -- Medieval Twilight
		Meadow = { Ids = { 99458479340541, 73373485844370 }, Volume = 0.7 }, -- Leaves on the Old Bridge
		Stage1 = { Ids = { 139247281102583, 1837301451, 78682881927243 }, Volume = 0.7 }, -- Battle
		Stage2 = { Ids = { 136767646038064, 114620767725107, 73256241787367 }, Volume = 0.7 }, -- Chaos Engine
		Boss = { Ids = { 128007000574959, 132347366936691, 139997523791273 }, Volume = 0.85 }, -- Epic Boss Battle
	} :: { [string]: Track },
	-- Stage number (ReplicatedStorage Stage_Number) -> zone; anything else = Stage1.
	StageZones = { [1] = "Stage1", [2] = "Stage2" } :: { [number]: string },

	-- One-shots. Stings duck the music while they play.
	Stings = {
		Victory = { Ids = { 1836473422, 1836473398 }, Volume = 0.9 }, -- Victory Fanfare Sting
		Defeat = { Ids = { 9042992801, 9048278630 }, Volume = 0.8 }, -- Are You Sad? (sting)
	} :: { [string]: Track },
	StingDuckVolume = 0.15, -- music scale while a sting plays

	Ui = {
		Coins = { Ids = { 9116394545, 9116394876 }, Volume = 0.5 }, -- soft magic chime
		ForgeUp = { Ids = { 9113445305, 9113447467 }, Volume = 0.8 }, -- anvil hit
		LevelUp = { Ids = { 1839901345 }, Volume = 0.6 }, -- Powered Up Chimes
		Whoosh = { Ids = { 15675024286, 15675028888 }, Volume = 0.4 }, -- panels opening
		Wave = { Ids = { 9119751240, 9119750762 }, Volume = 0.6 }, -- sword whip at wave start
	} :: { [string]: Track },
	UiCooldown = 0.12, -- seconds between two plays of the same UI sound
}

return AudioConfig

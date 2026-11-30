--!strict
-- Our own CreativeClaw sounds (Zora 3, 30.11): save-as name -> Roblox audio asset id.
-- 0 = not uploaded yet: every slot that uses it falls back to its old library sound or stays silent.
-- After the upload from Nir's account (RonRonNoa29), paste each number here. Nothing else changes.
-- REMEMBER: a private audio plays only after it is granted to the experience
-- (Creator Dashboard > Development Items > Audio > Permissions > Experiences).
-- Source files and the measured notes: creativeclaw/game-assets/sounds-manifest.md.

local CustomAudioIds = {
	-- Gathering
	lo_chop_1 = 0,
	lo_chop_2 = 0,
	lo_mine_1 = 0,
	lo_mine_2 = 0,
	lo_crit = 0,
	lo_tree_crash = 0,
	lo_rock_burst = 0,
	lo_rare = 0,
	lo_frenzy = 0,
	lo_upgrade = 0,
	lo_golden = 0,
	-- UI and stings
	lo_levelup = 0,
	lo_coins = 0,
	lo_quest_done = 0,
	lo_unlock = 0,
	lo_zone_frost = 0,
	lo_zone_ember = 0,
	-- Boss and elites
	lo_boss_horn = 0,
	lo_boss_roar = 0,
	lo_boss_slam = 0,
	lo_elite_spawn = 0,
	lo_elite_death = 0,
	lo_trophy = 0,
	-- Ambience
	lo_amb_town_day = 0,
	lo_amb_town_night = 0,
	lo_amb_meadow = 0,
	lo_amb_frost_wind = 0,
	lo_amb_lava = 0,
	lo_amb_fountain = 0,
	lo_amb_forge = 0,
	lo_bell = 0,
	lo_bridge = 0,
	-- Music
	lo_mus_town = 0,
	lo_mus_town_night = 0,
	lo_mus_meadow = 0,
	lo_mus_frost = 0,
	lo_mus_ember = 0,
	lo_mus_boss = 0,
} :: { [string]: number }

local Ids = {}

-- The asset id of one of our sounds, or nil while it is 0 / unknown.
function Ids.get(name: string): number?
	local id = CustomAudioIds[name]
	return if id and id > 0 then id else nil
end

-- { id } or {}: for configs that take a list of numeric ids.
function Ids.list(name: string): { number }
	local id = Ids.get(name)
	return if id then { id } else {}
end

-- { "rbxassetid://id", ...fallback } for configs that take content strings (first that loads wins).
function Ids.content(names: { string }, fallback: { string }): { string }
	local out = {}
	for _, name in names do
		local id = Ids.get(name)
		if id then
			table.insert(out, `rbxassetid://{id}`)
		end
	end
	for _, content in fallback do
		table.insert(out, content)
	end
	return out
end

Ids.All = CustomAudioIds
return Ids

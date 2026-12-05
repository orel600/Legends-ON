--!strict
-- Special monsters of the wild lands (Nir 29.11, open world = Nir's area).
--   * Elites: when a camp wakes, sometimes one extra creature comes out as a rare ELITE with a
--     glowing aura, a name tag and one special power (an Affix). It hits harder, lives longer and
--     always drops a trophy gem plus coins.
--   * The world mini-boss: every few minutes a huge beast wakes at one of the Lairs in the forest.
--     Everyone in the server is told where. It has two special powers, calls in helpers at each
--     health phase, and drops the rare Warden Heart for everyone who fought it.
--   * Common drops: normal camp creatures drop their camp's trophy now and then.
-- Trophies are saved as data.WildTrophies = { [trophyId] = count } and mirrored to the player
-- attribute "Trophy_<id>". The Armory (Luck 2 thread, GearService) spends them on special gear.
-- Every power is telegraphed on the ground first (a glowing disc) so you can always dodge it.
-- All numbers are PROPOSALS: tune after a phone playtest.

export type Affix = {
	Name: string, -- player-facing prefix: "Blazing Biter"
	Color: Color3, -- aura, name tag, telegraph disc
	Trophy: string, -- Trophies key dropped on death
	Power: "FirePool" | "FrostNova" | "Lifesteal" | "Lightning",
	Cooldown: number, -- seconds between uses (Lifesteal: unused, it is passive)
	TellSeconds: number, -- the disc glows this long before it hits
	Radius: number,
	Damage: number, -- per hit (FirePool: per burn tick)
	BurnSeconds: number?, -- FirePool: the pool burns this long
	BurnTick: number?, -- FirePool: seconds between burn hits
	Targets: number?, -- Lightning: strikes up to this many players at once
	Range: number?, -- Lightning / FrostNova: only fires with a player this close
	StealFraction: number?, -- Lifesteal: heals this part of the damage it deals
}

export type Trophy = { Name: string, Color: Color3 }

export type Lair = { Name: string, Position: Vector3 }

local WildLooksConfig = require(script.Parent.WildLooksConfig)

local C = Color3.fromRGB
local V = Vector3.new
local BONE = C(232, 224, 200)
local BARK = C(70, 52, 38)
local MOSS = C(84, 126, 52)

-- Gnarlhorn's skin on the W10 greybox body (6 x 5.5 x 4.5, head ball 3 at the top front).
-- Offsets from the body centre: front = -Z, top = +Y (WildLooksConfig rules).
local function bossPieces(): { WildLooksConfig.Piece }
	local out: { WildLooksConfig.Piece } = {
		-- moss mantle over the back
		{ Shape = "Block", Size = V(6.4, 0.7, 4.2), At = V(0, 2.7, 0.5), Color = MOSS, Material = Enum.Material.Grass },
		-- glowing eyes on the head front
		{ Shape = "Ball", Size = V(0.55, 0.55, 0.55), At = V(0.6, 3.1, -2.15), Color = C(150, 255, 110), Glow = true },
		{ Shape = "Ball", Size = V(0.55, 0.55, 0.55), At = V(-0.6, 3.1, -2.15), Color = C(150, 255, 110), Glow = true },
	}
	for _, side in { 1, -1 } do
		-- two great curled horns
		table.insert(out, {
			Shape = "Wedge",
			Size = V(0.6, 2.6, 1),
			At = V(side * 1.4, 4.9, -0.9),
			Angles = V(0, 0, side * -32),
			Color = BONE,
		})
		table.insert(out, {
			Shape = "Wedge",
			Size = V(0.45, 1.6, 0.7),
			At = V(side * 2.5, 6.2, -0.6),
			Angles = V(0, 0, side * -70),
			Color = BONE,
		})
		-- tusks under the head
		table.insert(out, {
			Shape = "Wedge",
			Size = V(0.35, 1.1, 0.45),
			At = V(side * 0.9, 1.6, -2.5),
			Angles = V(180, 0, 0),
			Color = BONE,
		})
		-- stump legs
		for _, z in { -1.4, 1.4 } do
			table.insert(out, {
				Shape = "Block",
				Size = V(1.5, 1.6, 1.5),
				At = V(side * 2.6, -2.4, z),
				Color = BARK,
				Material = Enum.Material.Wood,
			})
		end
	end
	-- thorn spikes down the back, glowing tips
	for i, z in { -0.4, 0.7, 1.8 } do
		for _, x in { -1.6, 0, 1.6 } do
			table.insert(out, {
				Shape = "Wedge",
				Size = V(0.6, 1.4 + (if x == 0 then 0.6 else 0), 0.9),
				At = V(x, 3.6 + (if x == 0 then 0.3 else 0), z),
				Color = if i == 2 and x == 0 then C(150, 255, 110) else BARK,
				Glow = i == 2 and x == 0,
			})
		end
	end
	return out
end

local WildEliteConfig = {
	TickSeconds = 0.25,

	-- ── elites ──────────────────────────────────────────────────────
	EliteChanceDay = 0.25, -- per camp wake: one extra creature comes out as an elite
	EliteChanceNight = 0.5,
	EliteHealthScale = 3, -- x the camp's health scale
	EliteDamageScale = 1.4, -- every hit it lands (its normal attacks and its power)
	EliteCoins = 20, -- to the player who finishes it (x WildConfig.NightCoinScale at night)
	EliteXp = 40, -- extra hero XP to that player (only if LevelService is in the place)
	-- which affixes a camp may roll (camp Id -> list); a camp not listed may roll any
	CampAffixes = {
		WolfDen = { "Vampiric", "Blazing" },
		Bog = { "Blazing", "Frost" },
		Ridge = { "Frost", "Storm" },
		Grove = { "Storm", "Vampiric" },
		-- world zones (Sekke): ice camps roll frost, fire camps roll blazing
		Icehowl = { "Frost" },
		FrozenSpire = { "Frost", "Storm" },
		CinderNest = { "Blazing" },
		MagmaThrone = { "Blazing", "Vampiric" },
	} :: { [string]: { string } },

	Affixes = {
		Blazing = {
			Name = "Blazing",
			Color = C(255, 120, 40),
			Trophy = "EmberCore",
			Power = "FirePool",
			Cooldown = 6,
			TellSeconds = 0.9,
			Radius = 6,
			Damage = 6,
			BurnSeconds = 4,
			BurnTick = 0.5,
			Range = 30,
		},
		Frost = {
			Name = "Frost",
			Color = C(120, 210, 255),
			Trophy = "FrostShard",
			Power = "FrostNova",
			Cooldown = 7,
			TellSeconds = 1.1,
			Radius = 12,
			Damage = 18,
			Range = 12,
		},
		Vampiric = {
			Name = "Bloodthirsty",
			Color = C(210, 30, 60),
			Trophy = "BloodFang",
			Power = "Lifesteal",
			Cooldown = 0,
			TellSeconds = 0,
			Radius = 0,
			Damage = 0,
			StealFraction = 1.5, -- heals 150% of what it deals: keep the pressure on it
		},
		Storm = {
			Name = "Stormcaller",
			Color = C(250, 230, 90),
			Trophy = "StormHorn",
			Power = "Lightning",
			Cooldown = 5,
			TellSeconds = 1.0,
			Radius = 4,
			Damage = 16,
			Targets = 2,
			Range = 40,
		},
	} :: { [string]: Affix },

	-- Elite name when the creature type has no forest look (WildLooksConfig.Creatures), e.g. the
	-- world-zone camps' W6/W7/W8: "Frost Ironhide".
	TypeNames = {
		W1 = "Biter",
		W2 = "Spitter",
		W3 = "Charger",
		W4 = "Swooper",
		W5 = "Splitter",
		W6 = "Ironhide",
		W7 = "Grabber",
		W8 = "Warder",
		W9 = "Brute",
		W10 = "Tyrant",
	} :: { [string]: string },

	-- ── common drops (normal camp creatures) ─────────────────────────
	CommonDropChance = 0.08, -- per normal camp creature you finish
	CampTrophy = { -- camp Id -> trophy; a camp not listed drops a random one of the four
		WolfDen = "BloodFang",
		Bog = "EmberCore",
		Ridge = "FrostShard",
		Grove = "StormHorn",
		Icehowl = "FrostShard",
		FrozenSpire = "FrostShard",
		CinderNest = "EmberCore",
		MagmaThrone = "EmberCore",
	} :: { [string]: string },
	CommonTrophies = { "EmberCore", "FrostShard", "BloodFang", "StormHorn" },

	Trophies = {
		EmberCore = { Name = "Ember Core", Color = C(255, 120, 40) },
		FrostShard = { Name = "Frost Shard", Color = C(120, 210, 255) },
		BloodFang = { Name = "Blood Fang", Color = C(210, 30, 60) },
		StormHorn = { Name = "Storm Horn", Color = C(250, 230, 90) },
		WardenHeart = { Name = "Warden Heart", Color = C(110, 255, 140) },
	} :: { [string]: Trophy },

	-- ── loot gems ───────────────────────────────────────────────────
	Loot = {
		Size = 1.3,
		Height = 2.2, -- floats this high over the ground
		PickupRange = 7, -- walk this close to collect it
		Seconds = 45, -- then it flies to its owners anyway (nobody loses a drop)
		Spread = 4, -- several gems scatter this far from the body
	},

	-- ── the world mini-boss ─────────────────────────────────────────
	Boss = {
		Name = "Gnarlhorn the Forest Tyrant",
		Type = "W10", -- reuses the arena boss body + its 3 phases (leap, charge); dressed in its own skin
		Room = 130, -- its own leash room (ArenaService.setRegion), moved to the lair it wakes at
		LeashHalfSize = 55,
		LeashHeight = 40,
		FirstSeconds = 180, -- after the server starts
		IntervalSeconds = 420, -- after it is beaten or goes back to sleep
		SleepSeconds = 90, -- nobody within ActiveRange this long: it goes back to sleep (comes back later)
		ActiveRange = 150,
		RewardRange = 120, -- everyone this close when it dies gets the reward
		HealthScale = 0.4, -- x W10's 1500 for one player near it when it wakes...
		HealthScalePerPlayer = 0.3, -- ...plus this per extra player (up to 4 counted)
		DamageScale = 1, -- its own swing is already W10's
		Affixes = { "Storm", "Blazing" },
		Coins = 150, -- each player near when it dies
		Xp = 300, -- extra hero XP each (only if LevelService is in the place)
		Trophies = { "WardenHeart" }, -- each player near...
		BonusTrophies = 2, -- ...plus this many random common trophies
		-- at each phase (WaveConfig W10 Phases) it roars and calls helpers
		Minions = { Type = "W1", Count = 3 },
		-- Its real 3D model, if the place has one: ServerStorage.Models.Creatures.<Template> (imported
		-- in Studio, not in Rojo). It is scaled to fit inside Size (studs, X wide / Y tall / Z deep) and
		-- stands on the ground; the hit box stays the W10 body. No template = the dressed box below.
		Visual = {
			Template = "Gnarlhorn",
			Size = Vector3.new(14, 11, 8), -- Studio check 29.11: 11 studs tall = about 1.9x a hero
			-- Its clips (client BossAnimator). A rigged model only; a static one just stands.
			Tag = "WildBossVisual", -- CollectionService tag on the boss while it wears the model
			RoarAttribute = "BossRoar", -- the server bumps it at each phase: the clients roar
			BarAttribute = "BarOffsetY", -- health bar height above the root (client HealthBars)
			BarGap = 0.8, -- studs between the top of the model and the bar
			Clips = {
				Walk = { Name = "GnarlhornWalk", Speed = 0.65 }, -- Meshy's walk is a brisk human walk: slowed
				Roar = { Name = "GnarlhornRoar", Speed = 1 },
			},
			-- Clip name -> uploaded animation id. Uploaded 4.12 by Orel's team to the LegendsOn group (from ARI's
			-- art/creatures/gnarlhorn KFS, root pose "Armature"), so they play in the group place.
			AssetIds = {
				GnarlhornWalk = 102749685723272,
				GnarlhornRoar = 120639529211185,
			} :: { [string]: number },
			StudioClipsFolder = "BossClips", -- ReplicatedStorage.<this>: KeyframeSequences, Studio only
			ClipRootName = "Armature", -- the clip files' root pose; renamed to the model's root part
			-- The model streams to the client in pieces: how long BossAnimator keeps looking for it.
			PartWaitSeconds = 10,
			BoneWaitTries = 40,
			BoneWaitSeconds = 0.25,
			-- While a clip plays: the Hips' translation is dropped and the lowest of these bones is kept at
			-- its rest height (Asta 4.12: the 6.5x scale made the walk's hip bob fly 20-40 studs up)
			GroundBones = { "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase" },
			GroundLockMaxPortion = 0.35, -- of the body height, at most
			ClipBlendSeconds = 0.2, -- an attack / the fall starting over a clip blends in this long
			WalkMinSpeed = 1, -- studs per second of the body before the walk plays
			AnimateMaxDistance = 150, -- studs from the camera; farther = no walk (phones)
			UpdateSeconds = 0.15,
			Fade = 0.25,
			-- Attack and death have no clip: they are posed in code (shared MonsterMotion, the same
			-- motion as the zone monsters), so nothing extra is bought or uploaded.
			Motion = {
				Attack = "Slam", -- "Slam" (two fists) or "Swipe" (one claw)
				AttackMinSeconds = 0.9, -- the whole attack never plays faster; the blow lands with the hit
				BlendPortion = 0.12, -- of the attack: easing in from / out to the rest pose
				DeathSeconds = 1.1, -- knees buckle, it falls on its back
				ClipFade = 0.1, -- the walk / roar fade out this fast when an attack starts
				AuthoredArmDropDegrees = 53, -- the arm rest the motion was written for (zone monsters)
				CorpseFadeDelay = 1.2, -- seconds: the corpse turns see-through only after the fall
			},
			-- Studio shots 30.11: the boss aura (green light 2 / range 22) tinted the whole model green.
			ModelAura = { LightBrightness = 0.5, LightRange = 10, ParticleRate = 10 },
			-- The attack warning fills the model this see-through (the arena 0.35 hid the texture).
			WindupFillTransparency = 0.8,
		},
		Look = {
			Body = C(74, 60, 46),
			BodyMaterial = Enum.Material.Wood,
			Head = C(60, 48, 38),
			Pieces = bossPieces(),
		},
		Lairs = {
			{ Name = "the Old Stones", Position = Vector3.new(-170, 0, -150) },
			-- Playtest 3.12: "the Sunken Glade" (230, 0, -130) is gone. Its leash box (55) covered half of the
			-- Stone Quarry (GatherConfig, 188, 0, -196): a new player gathering stone met Gnarlhorn's
			-- lightning and died in seconds. The east side has no free spot that clears the quarry, the
			-- Spitter Bog and the Rotting Grove, so it wakes at the other three.
			{ Name = "the Thornwood", Position = Vector3.new(-150, 0, 160) },
			{ Name = "the Bone Field", Position = Vector3.new(-40, 0, 240) },
		} :: { Lair },
	},

	Text = {
		EliteAppears = "A rare {name} guards the camp!",
		Trophy = "+1 {trophy}",
		EliteSlain = "{name} slain!  +{coins} coins",
		BossAwake = "{name} has woken at {lair}! Beat it together for a Warden Heart.",
		BossPhase = "{name} roars and calls the pack!",
		BossSlain = "{name} is beaten!  +{coins} coins",
		BossSleep = "{name} went back to sleep.",
		BossCallFaded = "A world boss stirs and the altar's call fades. Call again after it falls.",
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

deepFreeze(WildEliteConfig)
return WildEliteConfig

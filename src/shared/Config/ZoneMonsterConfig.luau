--!strict
-- Zone monsters: rigged 3D monsters (Meshy rigs, 24 bones) that replace the greybox body of some
-- creatures in the world-zone camps. Looks only: hit boxes, AI, damage and pathing do not change.
--   ServerStorage.Models.Creatures.<Template>  -> the rigged model, imported into the place
-- A missing template is normal: the creature then keeps its usual look.
-- The motion (idle, walk, attack, death) is written in code (shared MonsterMotion), so no animation
-- is uploaded: every client poses the bones itself.

export type Monster = {
	Template: string, -- model name in ServerStorage.Models.Creatures
	DisplayName: string,
	Height: number, -- studs, feet to top of the model's box
	Attack: "Slam" | "Swipe",
	Glow: Glow?, -- optional light carried by one bone (for glowing parts the texture lost)
	Flame: Flame?, -- optional small fire carried by one bone (a flame the 3D model could not keep)
}

export type Glow = {
	Bone: string, -- bone name in the Meshy rig, e.g. "Head"
	Color: Color3,
	Brightness: number,
	Range: number, -- studs
}

export type Flame = {
	Bone: string, -- the bone it rides on (follows the posed bone)
	At: Vector3, -- from that bone at rest, as a FRACTION of the monster's height, in the model frame
	-- (x = the monster's left, y = up, z = front)
	Size: number, -- flame size in studs at the base
	Color: Color3,
}

local ZoneMonsterConfig = {
	-- How long start() waits for workspace.Creatures (CreatureService makes it, and starts first).
	-- An uncapped wait would stall every service started after this one, so it gives up and says so.
	FolderWaitSeconds = 10,
	Tag = "ZoneMonster", -- CollectionService tag on a creature that wears a zone monster
	MonsterAttribute = "ZoneMonster", -- on the creature: the Monsters key
	HeightAttribute = "ZoneMonsterHeight", -- on the creature: the fitted height in studs
	BarOffsetAttribute = "BarOffsetY", -- on the creature: read by the client HealthBars
	BarGap = 0.8, -- studs between the top of the monster and its health bar
	-- Windup warning fill on a real model: lighter than the greybox default so the texture still shows
	-- (read by the client CombatFeedback, same fix as the wild boss).
	WindupFillTransparency = 0.8,
	-- Invisible hit box sized to the dressed model, so arrows and spells hitting the visible body
	-- (head, arms) count. Fraction of the model's box; a little smaller so melee still feels fair.
	HitBoxName = "ZoneMonsterHitBox",
	HitBoxWidthScale = 0.8, -- width and depth
	HitBoxHeightScale = 0.95,
	FrameAttribute = "ZoneMonsterFrame", -- on each visual part that owns Bones: the model frame in part space

	Monsters = {
		Rimeclaw = {
			Template = "Rimeclaw",
			DisplayName = "Rimeclaw",
			Height = 6, -- first Studio test: 5 read as player-sized
			Attack = "Swipe",
		},
		Cindermaw = {
			Template = "Cindermaw",
			DisplayName = "Cindermaw",
			Height = 6.5,
			Attack = "Slam",
		},
		-- Forest camps (wild lands)
		MossbackBrute = {
			Template = "MossbackBrute",
			DisplayName = "Mossback Brute",
			Height = 7.5, -- the hardest forest camp: bigger than the zone monsters
			Attack = "Slam",
			-- the dark stone body hides in the forest: a soft moss-green light from the eyes
			Glow = { Bone = "Head", Color = Color3.fromRGB(190, 255, 120), Brightness = 1.2, Range = 9 },
		},
		ThornhideCharger = {
			Template = "ThornhideCharger",
			DisplayName = "Thornhide Charger",
			Height = 6,
			Attack = "Swipe",
		},
		Bogspitter = {
			Template = "Bogspitter",
			DisplayName = "Bogspitter",
			Height = 5.5,
			Attack = "Swipe",
			-- the throat pouch lost its glow in the 3D model: a toxic-green light under the jaw
			Glow = { Bone = "Head", Color = Color3.fromRGB(120, 255, 90), Brightness = 0.8, Range = 5 },
		},
		-- Ember Wastes (4.12): the W8 buffer, a hunched basalt guardian with a gold ward crystal in its chest
		-- (Meshy 7.1). Replaces the block-built Warder look at Magma Throne.
		Warder = {
			Template = "Warder",
			DisplayName = "Warder",
			Height = 6.5, -- squat and wide: as tall as Cindermaw, reads heavier
			Attack = "Slam",
			-- the ward crystal: a soft gold light from the chest (kept weak, see Bogspitter)
			Glow = { Bone = "Spine02", Color = Color3.fromRGB(255, 190, 80), Brightness = 0.8, Range = 6 },
			-- the fire bowl on its back came out of Meshy with no flame: a small particle fire in the bowl.
			-- At measured in Studio (Asta 3, 4.12): the Meshy head bone sits off centre, to the monster's left.
			Flame = {
				Bone = "Head",
				At = Vector3.new(-0.072, 0.02, -0.08),
				Size = 1.8,
				Color = Color3.fromRGB(255, 150, 50),
			},
		},
	} :: { [string]: Monster },

	-- Camp id (WildConfig.Camps) -> creature type -> { monster, height scale }.
	Camps = {
		Icehowl = { W6 = { Monster = "Rimeclaw", Scale = 1 } },
		FrozenSpire = { W7 = { Monster = "Rimeclaw", Scale = 1.1 } },
		CinderNest = { W6 = { Monster = "Cindermaw", Scale = 1 } },
		Bog = { W2 = { Monster = "Bogspitter", Scale = 1 } },
		Ridge = { W3 = { Monster = "ThornhideCharger", Scale = 1 } },
		Hollow = {
			W9 = { Monster = "MossbackBrute", Scale = 1 },
			W3 = { Monster = "ThornhideCharger", Scale = 1 }, -- night extra
		},
		MagmaThrone = {
			W9 = { Monster = "Cindermaw", Scale = 1.2 },
			W6 = { Monster = "Cindermaw", Scale = 0.9 },
			W8 = { Monster = "Warder", Scale = 1 },
			-- night extra: the only W3 left on the block-built Bark Boar look (4.12). Same Charger as on
			-- the ridge, so players read "this one charges" the same way everywhere.
			W3 = { Monster = "ThornhideCharger", Scale = 1 },
		},
	} :: { [string]: { [string]: { Monster: string, Scale: number } } },

	-- Client animation
	AnimateMaxDistance = 110, -- studs from the camera; farther monsters hold their last pose
	AnimateMaxDistanceTouch = 80, -- phones
	MaxAnimated = 6, -- nearest monsters posed per frame
	MaxAnimatedTouch = 4,
	WalkSpeedThreshold = 0.8, -- studs / s: slower than this is standing
	StridePerHeight = 1.15, -- one full walk cycle covers this many body heights
	WalkBlendPerSecond = 6, -- how fast idle and walk cross-fade
	AttackBlendPortion = 0.1, -- of the attack: blending in from / out to the walk or idle pose
	AttackMinSeconds = 0.75, -- the whole attack motion never plays faster than this
	DefaultWindupSeconds = 0.45, -- only if the creature type has no AttackWindup
	DeathSeconds = 0.9,
	BoneWaitTries = 40, -- a model still streaming in: look for its bones again this many times
	BoneWaitSeconds = 0.25,
	AuthoredArmDropDegrees = 53, -- measured on both rigs the motion was written on (arms below level)
	BackwardsDot = -0.4, -- moving against its facing more than this: the walk cycle runs in reverse

	-- Real clips (Moon Animator 2, made by Orel's team on the shared 24-bone Meshy rig, 4.12).
	-- The idle on every zone monster; the rest only on world bosses (model attribute WildBoss).
	-- An empty id = the code motion as before.
	-- A clip plays INSTEAD of the code pose: while one plays, the code writes no bones.
	BossClips = {
		-- clip name -> uploaded animation id (LegendsOn group, Orel's team, 4.12; root pose "char1")
		AssetIds = {
			BossHeavyWalk = 114033329624367, -- 1.6 s loop
			BossCataclysmTell = 100535661224335, -- 2.3 s, fists hit at 1.9 s
			BossRoar = 123884113008081, -- 2.4 s (the intro pause), roar peak at 0.78
			MonsterIdle = 99198683010418, -- 3.0 s loop
			BossDeath = 81288166682580, -- 2.6 s, ends lying down
			BossHeavyWalkLong = 101692090936104, -- 1.6 s loop, ~30 % longer steps (Hoarfang, Cindervault)
		} :: { [string]: number },
		HeavyWalk = {
			Name = "BossHeavyWalk",
			-- studs / s of the body per stud of height at which the clip plays at speed 1: the planted
			-- foot covers ~5 studs / s on the 16-stud Mossback at speed 1 (Asta 4.12)
			NominalSpeedPerHeight = 5 / 16,
			-- per monster: how far its planted foot travels per cycle vs Mossback's (Asta 4.12: at the same
			-- clip speed Hoarfang's feet slid ~32 %, Cindervault's ~38 %, so their clip plays faster)
			-- Hoarfang (Rimeclaw) and Cindervault (Cindermaw) took short quick steps with the walk (Asta
			-- 4.12): they wear the long-step walk instead
			ClipByMonster = {
				Rimeclaw = "BossHeavyWalkLong",
				Cindermaw = "BossHeavyWalkLong",
			},
			StrideScale = { -- with the long walk: the measured 0.68 / 0.62 x ~1.3 longer steps
				MossbackBrute = 1,
				Rimeclaw = 0.88,
				Cindermaw = 0.81,
			},
			MinSpeed = 0.6, -- clip speed limits (above MaxSpeed the feet slide a little)
			MaxSpeed = 3.6, -- Hoarfang / Cindervault need ~3.5 at their pace: check it does not look frantic
		},
		CataclysmTell = {
			Name = "BossCataclysmTell",
			HitAt = 1.9, -- seconds into the clip where the fists hit the ground (its speed fits the tell)
			MaxSpeed = 2, -- a shorter tell than this would play it too fast: code pose instead
		},
		Roar = { Name = "BossRoar" }, -- plays when the server bumps the roar attribute (intro, rage)
		Idle = { Name = "MonsterIdle" }, -- standing still, not attacking
		Death = {
			Name = "BossDeath",
			FreezeBeforeEnd = 0.05, -- seconds before its end the clip stops moving (no snap back)
		},
		TellAttribute = "SlamTell", -- the server bumps it when a big ground slam's tell starts
		TellSecondsAttribute = "SlamTellSeconds",
		GroundBones = { "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase" }, -- kept on the ground
		StaleTellSeconds = 0.4, -- a tell seen later than this (boss was not posed) does not start the clip
		BlendSeconds = 0.2, -- clip <-> code switches blend from the last drawn pose this long
		GroundLockMaxPortion = 0.35, -- the ground lock moves the Hips at most this part of the height
		ControllerWaitSeconds = 1, -- a server-sent AnimationController is waited for this long
	},
}

return ZoneMonsterConfig

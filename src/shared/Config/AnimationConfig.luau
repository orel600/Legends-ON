--!strict
-- Attack and state clips for RIGGED visuals (docs/tech/rigged-visuals.md section 4), played on the
-- visual's Animator by the client (CharacterAnimator). Client only; nothing is sent to the server.
--
-- WHERE THE CLIPS COME FROM (no uploads):
--   * Studio only: ARI's KeyframeSequences (art/char/warrior/anims/kfs, synced by Rojo into
--     ReplicatedStorage.<StudioClipsFolder>) are registered on each client through
--     KeyframeSequenceProvider:RegisterKeyframeSequence -> temporary local ids. Gated on
--     RunService:IsStudio(): a live server never registers anything.
--   * AssetIds: uploaded animation ids by clip name. EMPTY until Orel approves an upload. A clip with
--     no id (live) does not play: the action falls back to today's behaviour (the Stormrend grip-weld
--     swing, the stock movement only).
--
-- Clip names = ARI's file names (kfs/README.md). An attack is written in ONE of two shapes:
--   * AttackClips: three phase clips that must join without a pose jump, played back to back.
--   * FullClip (ARI 2.12, about 150 clips down to about 55): one clip for the whole attack, plus the
--     two split times IN CLIP SECONDS. The player fits each segment to the action's Windup / Active /
--     Recovery exactly as it fits three clips, so a balance change never desyncs the strike, and
--     there are no seams to author. Markers are not used: AnimationTrack says when a marker is
--     PASSED but never where it is, so a segment's speed cannot be computed from markers alone.
-- Both shapes work at once, per attack, so a kit can be converted on its own.
--
-- The split times describe the CLIP, not the balance: if ARI re-exports a clip with different
-- internal timing, these two numbers move with it. A pair that does not fit the clip is ignored
-- with one warning and the action falls back (nothing plays), so a wrong number never half-plays.

-- Lead: seconds the windup clip is played FASTER (in Windup - Lead) and the recover slower, so a
-- cut that comes late in the clip lands on the hit moment; the hit timing itself never moves.
export type AttackClips = { Windup: string, Strike: string, Recover: string, Lead: number? }
export type FullClip = {
	Full: string,
	WindupEnd: number, -- clip seconds: where the windup ends and the strike begins
	ActiveEnd: number, -- clip seconds: where the strike ends and the recovery begins
	Lead: number?, -- as AttackClips.Lead
	-- One clip that holds several actions (ARI's sample-move clips: Warrior_WB has all three combo
	-- cuts): this action plays only [Start, End] of it (clip seconds; defaults 0 and the clip's end).
	-- A combo step whose Start is the previous step's End carries straight on in the same track.
	Start: number?,
	End: number?,
}
export type AttackAnim = AttackClips | FullClip
-- An action that is not part of a combo: its clips directly, or by the pick that changes the SWING
-- (the Tank's EarthBreaker leaps in one variant and slams in the other, so it needs two clips).
export type ActionAnim = AttackAnim | { Pick: string, ByChoice: { [string]: AttackAnim } }
export type StateClips = { Enter: string, Loop: string }
-- A state's clips: by the pick that owns the state, or directly when the state has no pick to key
-- on (the archer's charge is always Piercing; the warrior's is Spin or Overhead).
export type StateAnim = StateClips | { Pick: string, ByChoice: { [string]: StateClips } }

local AnimationConfig = {
	-- Play the uploaded clips on the PLAIN R15 avatar too (no hero model): Orel's clips use R15 part
	-- names and fit it (Asta 3, 3.12). false = only rigged hero models play clips (HeroPose swings).
	PlainAvatarClips = true,
	-- The weapon's hold while a clip swings it on the PLAIN avatar, in the hand's space: the blade (the
	-- weapon's +Y) and its edge (+X). The clips were authored with Stormrend blade forward and 45 deg
	-- down, edges front / back (art/char/warrior/anims/kfs/README.md, measured in RootPart space at
	-- rest); the R15 hand at rest is aligned with the root. Kits not listed keep their grip.
	PlainClipGrip = {
		Warrior = { Blade = Vector3.new(0, -0.712, -0.702), Edge = Vector3.new(0, 0.702, -0.712) },
	} :: { [string]: { Blade: Vector3, Edge: Vector3 } },
	PlainClipGripBlendSeconds = 0.1, -- into (at most half the windup) and out of that hold
	PlainClipGripHoldSeconds = 0.3, -- kept this long after a swing (a combo's next hit continues it)
	-- A rigged hero's carry hold (ModelSwapConfig RigCarryRotationDegrees): the sword follows the weight
	-- of its attack / skill / guard clips from carry to the attack hold, smoothed with this time
	-- constant (seconds; ~3x it to settle), so it never snaps (Asta 3 on #230: a 72 deg flip in 0.07 s).
	RigCarrySmoothSeconds = 0.06,
	RigCarryRunSpeed = 12, -- studs/s (flat) from which the run carry hold is used
	StudioLocalClips = true, -- Studio: register the KeyframeSequences locally (false = Studio acts live)
	-- Studio only: the local KeyframeSequences WIN over the uploaded ids of the same name, so the
	-- Warrior demo (Orel 3.12: "everything new") plays ARI's v2 clips before they are uploaded.
	-- false = the uploaded id wins, as a live server plays it. Off since 4.12 (MAX): every Warrior and
	-- Tank clip is uploaded (de-spiked), and the old local KFS of the same names hid them in tests.
	StudioPreferLocalClips = false,
	-- ReplicatedStorage.<each of these> (default.project.json mounts one folder per kit).
	StudioClipsFolders = { "WarriorClips", "TankClips", "ArcherClips", "MageClips", "AssassinClips" },
	-- clip name -> uploaded id. Warrior + Tank uploaded to group LegendsOn 3.12 (Nir's OK); they play
	-- only on a rigged visual, so nothing changes while ModelSwapConfig.HeroVisuals is off.
	AssetIds = {
		-- Tank v2 (ARI, art/tank-anims-v2 41f5a8f: the approved rods in his fists; uploaded to LegendsOn
		-- 3.12, art/import/tank-anim-ids.json). Only the _Full clips and the loops are used; the phase
		-- clips (_Windup / _Strike / _Recover) are uploaded too, should a seam ever be wanted.
		Tank_Combo1_Full = 130820601111621, -- 4.12 re-upload (ARI 4d9e069: READY-idle start, forearm roll de-spiked); was 96870472797932
		Tank_Combo2_Full = 86480186602593, -- 4.12 de-spiked re-upload (tank 61690e6); was 78497940531498
		Tank_Combo3_Full = 125263436456647, -- 4.12 de-spiked re-upload (tank 61690e6); was 93372935288437
		Tank_EarthBreaker_ChargeHold = 110683714285503,
		Tank_EarthBreaker_ChargeStart = 122639720412916,
		Tank_EarthBreaker_Release_Full = 108386022138822, -- 4.12 de-spiked re-upload (tank 61690e6); was 132410725019253
		Tank_Guard_Loop = 109621337531404,
		Tank_Guard_Raise = 131973733651993,
		Tank_Hook_Full = 127168483829828, -- 4.12 de-spiked re-upload (tank 61690e6); was 101666503169429
		Tank_Idle = 71869121644702,
		Tank_Parry_Full = 107751366825369, -- 4.12 de-spiked re-upload (tank 61690e6); was 121135657891073
		Tank_Run = 119813888790425,
		Tank_Skill_IronBulwark_Full = 116684337627520, -- 4.12 de-spiked re-upload (tank 61690e6); was 75773406349115
		Tank_Skill_QuakeStomp_Full = 107981754592008, -- 4.12 de-spiked re-upload (tank 61690e6); was 113786737747435
		Tank_Skill_TitanSlam_Full = 73032640436705, -- 4.12 de-spiked re-upload (tank 61690e6); was 76587642325625
		Tank_Throw_Full = 85087222498981, -- 4.12 de-spiked re-upload (tank 61690e6); was 111687806467217
		Tank_Walk = 92819741267989,
		Warrior_Combo3_Hit1_Recover = 116260632049359, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 133203897540969
		Warrior_Combo3_Hit1_Strike = 105211621894185, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 135204153919728
		Warrior_Combo3_Hit1_Windup = 85172174424839, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 127151677980779
		Warrior_Combo3_Hit2_Recover = 130567915947528, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 92424491051069
		Warrior_Combo3_Hit2_Strike = 102356861090841, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 90391121632174
		Warrior_Combo3_Hit2_Windup = 133493540504701, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 77702164356806
		Warrior_Combo3_Hit3 = 81514757017394, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 117601904357564
		-- WB-B (ARI's natural pass, art/sample-moves a0a12d7, uploaded to LegendsOn 12-04): all three combo
		-- cuts in one 3.24 s clip. Windup markers 0.10 / 0.58 / 1.07 s, Hit markers 0.50 / 0.98 / 1.57 s.
		Warrior_WB = 131840609416938,
		Warrior_Guard_Loop = 109083595450893,
		Warrior_Guard_Raise = 137421455399042,
		Warrior_Lunge_Recover = 136079170579547,
		Warrior_Lunge_Strike = 102781329563594,
		Warrior_Lunge_Windup = 133003805156182,
		Warrior_Whirlwind_ChargeHold = 124113847843927,
		Warrior_Whirlwind_ChargeStart = 73603262517426,
		Warrior_Whirlwind_Release_Recover = 96164153097861,
		Warrior_Whirlwind_Release_Strike = 125595146729462,
		Warrior_Whirlwind_Release_Windup = 119894979694376,
		-- Archer / Assassin / Mage (ARI's kfs @ 4dc05fe), uploaded to LegendsOn 4.12 (Nir's OK).
		Archer_Combo1 = 77094469359648,
		Archer_Combo2 = 132385408498067,
		Archer_Combo3 = 86389781275492,
		Archer_Escape_Back = 87528150163263,
		Archer_Net = 72621141844914,
		Archer_Pierce_ChargeHold = 104435409507869,
		Archer_Pierce_ChargeStart = 86072785282047,
		Archer_Pierce_Release = 104867179459799,
		Assassin_Stab1 = 96200456060211,
		Assassin_Stab2 = 139637231848484,
		Assassin_Stab3 = 94576266722583,
		Assassin_Stab4 = 127609387391052,
		Mage_Combo1 = 124001913058607,
		Mage_Combo2 = 133178843498095,
	} :: { [string]: number },
	-- The Tank's v1 uploads (3.12, Storm Maces era), kept for a rollback: not registered.
	TankAssetIds_v1 = {
		Tank_Combo1 = 124978939078194,
		Tank_Combo2 = 80620753355092,
		Tank_Combo3 = 117642227496615,
		Tank_EarthBreaker_ChargeHold = 74207989504301,
		Tank_EarthBreaker_ChargeStart = 133620216294087,
		Tank_EarthBreaker_Release = 109367809992001,
		Tank_Guard_Loop = 72556357499498,
		Tank_Guard_Raise = 120030096525692,
		Tank_Hook = 138607559606910,
		Tank_Throw = 125475122734459,
	} :: { [string]: number },
	-- Character attributes that switch a kit's Locomotion on and off (Kits.<kit>.LocomotionWhen).
	LocomotionAttributes = { "WeaponDrawn" },
	-- ARI's Warrior clips v2 (art/warrior-fx-assets 1402e10: punchier combo and Lunge, a "Hit" marker
	-- at frame 0 of every *_Strike, Idle / Run loops, Parry, the three skills). Filled with the upload
	-- ids after ARI's Studio check; each one OVERRIDES the AssetIds entry of the same name while
	-- UseWarriorClipsV2 is on. The AssetIds above stay untouched: they are the legacy set, and
	-- UseWarriorClipsV2 = false plays them again (one flag, config only).
	UseWarriorClipsV2 = true,
	-- ARI's 33 final clips, LegendsOn group (art/group-model-ids @ b06841f, from 84aa31e; 1 "Hit"
	-- marker on each of the 9 *_Strike clips).
	WarriorClipIds_v2 = {
		Warrior_Guard_Loop = 118645005786691,
		Warrior_Guard_Raise = 101942829096390, -- 4.12 de-spiked re-upload (warrior c031b88); was 117718822093010
		Warrior_Idle = 82191681998588,
		Warrior_Lunge_Recover = 121162954479379, -- 4.12 de-spiked re-upload (warrior c031b88); was 125429572586313
		Warrior_Lunge_Strike = 74270421410553, -- 4.12 de-spiked re-upload (warrior c031b88); was 117923834697618
		Warrior_Lunge_Windup = 87364740908115, -- 4.12 de-spiked re-upload (warrior c031b88); was 86465772976634
		Warrior_Parry_Recover = 96992618405602, -- 4.12 de-spiked re-upload (warrior c031b88); was 72587004622436
		Warrior_Parry_Strike = 81085219830972, -- 4.12 de-spiked re-upload (warrior c031b88); was 84313187834863
		Warrior_Parry_Windup = 134510860170920, -- 4.12 de-spiked re-upload (warrior c031b88); was 97050590472321
		Warrior_Run = 138213823431650,
		Warrior_Skill_BattleCry_Recover = 90707938893543, -- 4.12 de-spiked re-upload (warrior c031b88); was 92832648573053
		Warrior_Skill_BattleCry_Strike = 115787770829784, -- 4.12 de-spiked re-upload (warrior c031b88); was 113115214753391
		Warrior_Skill_BattleCry_Windup = 71245278567381, -- 4.12 de-spiked re-upload (warrior c031b88); was 100181410480163
		Warrior_Skill_Skyfall_Recover = 88093854225849, -- 4.12 de-spiked re-upload (warrior c031b88); was 90506108183732
		Warrior_Skill_Skyfall_Strike = 114449419857074, -- 4.12 de-spiked re-upload (warrior c031b88); was 79203269046171
		Warrior_Skill_Skyfall_Windup = 79566267650402, -- 4.12 de-spiked re-upload (warrior c031b88); was 115402868148401
		Warrior_Skill_Whirlwind_Recover = 86991124956025, -- 4.12 de-spiked re-upload (warrior c031b88); was 135335810879893
		Warrior_Skill_Whirlwind_Strike = 91446229955660, -- 4.12 de-spiked re-upload (warrior c031b88); was 123758932804596
		Warrior_Skill_Whirlwind_Windup = 133444780063919, -- 4.12 de-spiked re-upload (warrior c031b88); was 130416818277349
		Warrior_Whirlwind_ChargeHold = 84638833809689,
		Warrior_Whirlwind_ChargeStart = 128673016906778, -- 4.12 frame 0 matches Warrior_Idle (ARI a5a00e3); was 75047862437723
		Warrior_Whirlwind_Release_Recover = 136993080666745, -- 4.12 de-spiked re-upload (warrior c031b88); was 76742622210107
		Warrior_Whirlwind_Release_Strike = 133927666068439, -- 4.12 de-spiked re-upload (warrior c031b88); was 95530613960836
		Warrior_Whirlwind_Release_Windup = 93162489957992, -- 4.12 de-spiked re-upload (warrior c031b88); was 109289487864269
	} :: { [string]: number },
	-- ARI's v2 combo uploads, NOT registered: the combo plays #170's no-snap clips (padded, ClipEnds,
	-- hit 3 one Full clip; main 0403c43), which the v2 phase clips would undo (their lengths do not
	-- fit those ClipEnds). Kept for a later pass that merges both.
	WarriorComboIds_v2_unused = {
		Warrior_Combo3_Hit1_Recover = 139086303219234,
		Warrior_Combo3_Hit1_Strike = 95074486282977,
		Warrior_Combo3_Hit1_Windup = 96806553765557,
		Warrior_Combo3_Hit2_Recover = 136163132246821,
		Warrior_Combo3_Hit2_Strike = 106722312818518,
		Warrior_Combo3_Hit2_Windup = 131797015454269,
		Warrior_Combo3_Hit3_Recover = 100935474137520,
		Warrior_Combo3_Hit3_Strike = 136462095117890,
		Warrior_Combo3_Hit3_Windup = 85230626080955,
	} :: { [string]: number },
	LoadTimeoutSeconds = 5, -- a clip still at Length 0 after this is treated as missing
	FadeIn = 0.06, -- into a combo opener from the kit's own idle clip (a 0.15 s windup: keep it short)
	-- Into everything else on a rigged visual: a state's entry (Guard_Raise, ChargeStart), skills, the
	-- Lunge, and any attack from the holstered stock idle (the Tank drawing his rods). At 0.06 those
	-- turned 30-53 deg a frame (QUINN 4.12). The plain R15 avatar keeps FadeIn.
	FadeInSlow = 0.13,
	-- State entries that keep FadeIn: one whose frame 0 rolls a joint ~180 deg from the idle clip, where a
	-- longer blend flips it in a frame (Warrior_Whirlwind_ChargeStart, 147 deg, QUINN 4.12, until ARI
	-- matched its frame 0 to Warrior_Idle in a5a00e3). Empty = every entry uses FadeInSlow.
	FastEntryClips = {} :: { string },
	-- A combo opener fades in with FadeIn only while the kit's own loops (Locomotion) hold the bones at
	-- least this much (summed current weight); the Tank drawing his rods for this very attack does not.
	LoopsHoldWeight = 0.9,
	-- Attack phases wait for the clip's own time; past phase + this a phase moves on anyway (a stuck clip).
	MaxClipLagSeconds = 0.5,
	-- At a phase boundary the one-clip shape may seek forward this much at most (a frame's overshoot).
	MaxSeekSeconds = 0.05,
	AnimLogSeconds = 1.5, -- Studio "/dbg animlog on": log the hero's tracks this long after each attack
	FadeOut = 0.15, -- out of the recover / a state's loop
	PhaseFade = 0, -- between the phase clips (they join exactly)
	EndHoldMargin = 0.03, -- the recover clip freezes this long before its end, then fades out (no snap)
	-- A combo step cut from the same clip as the next step (FullClip Start/End) holds its last frame
	-- this long for that step to carry straight on, then fades out (covers the AttackStarted latency).
	CarryHoldSeconds = 0.2,
	MinPhaseSeconds = 0.05, -- a phase never plays faster than its clip squeezed into this

	-- Clips padded with their last pose held past the authored end (art/char/warrior/anims/pad_end.py):
	-- the seconds where the motion ends. A non-looped clip that reached its own end kept fading at
	-- 0.3-0.6 weight under the next clip and ignored Stop (Asta 3, #170), so these never reach it.
	ClipEnds = {
		Warrior_Combo3_Hit1_Windup = 0.15,
		Warrior_Combo3_Hit1_Strike = 0.1,
		Warrior_Combo3_Hit1_Recover = 0.15,
		Warrior_Combo3_Hit2_Windup = 0.15,
		Warrior_Combo3_Hit2_Strike = 0.1,
		Warrior_Combo3_Hit2_Recover = 0.15,
		Warrior_Combo3_Hit3 = 0.7,
	} :: { [string]: number },

	-- Per kit; attacks are picked by the kit's live Choices (Studio "/dbg kit" included). A pick with
	-- no entry (e.g. Combo "Four", Charge "Overhead") has no clips: that action uses the fallback.
	Kits = {
		Warrior = {
			Combo = {
				-- WB-B (picks-final: Warrior basic WB B): ARI's one sample-move clip, cut at its own markers. Each
				-- step runs from its Windup marker (step 1 from 0) to the next step's, and its strike segment
				-- starts on the clip's Hit marker, so the hit lands on the clip's hit at any balance timing.
				-- The previous cuts (#170's Warrior_Combo3_* clips) are kept in AssetIds.
				Three = {
					{ Full = "Warrior_WB", Start = 0, WindupEnd = 0.5, ActiveEnd = 0.54, End = 0.5833 },
					{ Full = "Warrior_WB", Start = 0.5833, WindupEnd = 0.9833, ActiveEnd = 1.025, End = 1.0667 },
					{ Full = "Warrior_WB", Start = 1.0667, WindupEnd = 1.5667, ActiveEnd = 1.65 },
				},
			} :: { [string]: { AttackAnim } },
			Special = {
				Lunge = {
					Windup = "Warrior_Lunge_Windup",
					Strike = "Warrior_Lunge_Strike",
					Recover = "Warrior_Lunge_Recover",
				},
			} :: { [string]: AttackAnim },
			Charge = { -- the release (WarriorCharge's AttackStarted)
				Spin = {
					Windup = "Warrior_Whirlwind_Release_Windup",
					Strike = "Warrior_Whirlwind_Release_Strike",
					Recover = "Warrior_Whirlwind_Release_Recover",
				},
			} :: { [string]: AttackAnim },
			-- The class skills (ids ClassWarrior*: ARI's clips v2). Timings are the skills' own.
			ByAction = {
				ClassWarriorWhirl = {
					Windup = "Warrior_Skill_Whirlwind_Windup",
					Strike = "Warrior_Skill_Whirlwind_Strike",
					Recover = "Warrior_Skill_Whirlwind_Recover",
				},
				ClassWarriorCry = {
					Windup = "Warrior_Skill_BattleCry_Windup",
					Strike = "Warrior_Skill_BattleCry_Strike",
					Recover = "Warrior_Skill_BattleCry_Recover",
				},
				ClassWarriorSkyfall = {
					Windup = "Warrior_Skill_Skyfall_Windup",
					Strike = "Warrior_Skill_Skyfall_Strike",
					Recover = "Warrior_Skill_Skyfall_Recover",
				},
			} :: { [string]: ActionAnim },
			-- Played once, upper body, on the parrier when a parry lands (CombatEvent "Parried").
			Parry = "Warrior_Parry_Full",
			-- On a rigged visual: these replace the stock Animate script's tracks of that name
			-- (idle / run; the stock walk blends under the run) on the visual, with its speed and weight.
			Locomotion = { idle = "Warrior_Idle", run = "Warrior_Run" } :: { [string]: string },
			-- ActionState loops, by state, then by the pick that owns the state.
			States = {
				Charging = {
					Pick = "Charge",
					ByChoice = {
						Spin = { Enter = "Warrior_Whirlwind_ChargeStart", Loop = "Warrior_Whirlwind_ChargeHold" },
					} :: { [string]: StateClips },
				},
				Guarding = {
					Pick = "Guard",
					ByChoice = { -- upper body only: the walk plays under it
						Partial = { Enter = "Warrior_Guard_Raise", Loop = "Warrior_Guard_Loop" },
					} :: { [string]: StateClips },
				},
			},
		},

		-- MAGE (ARI, art/mage-attacks): the basic attack only, for now. Her combo keeps the generic
		-- id (MageCombo1..2), so it needs no ComboId. Both clips key ONLY the upper joints, because
		-- she is not slowed while casting (her combo sets no MoveSpeedMultiplier) - the walk plays
		-- underneath on its own, which needs no code either way.
		Mage = {
			Combo = {
				-- the default pick, a 90-degree staff sweep at 10 studs; "Bolts" has no clips yet
				StaffShock = {
					{ Full = "Mage_Combo1", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.20
					{ Full = "Mage_Combo2", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.20
				},
			} :: { [string]: { AttackAnim } },
			States = {},
		},

		-- ASSASSIN (ARI, art/assassin-attacks): the basic attack only, for now. Her ids are
		-- AssassinStab1..4, hence ComboId. 0.25 s a stab is the fastest chain in the game and she is
		-- never slowed (no MoveSpeedMultiplier anywhere in her kit, and she walks at 1.15x), so these
		-- key the upper joints only and her legs keep running.
		Assassin = {
			ComboId = "AssassinStab",
			Combo = {
				-- the default pick; "LatchFourth" (the 4th stab lands you behind) has no clips yet
				FourStabs = {
					{ Full = "Assassin_Stab1", WindupEnd = 0.1, ActiveEnd = 0.2 }, -- 0.10 / 0.10 / 0.05
					{ Full = "Assassin_Stab2", WindupEnd = 0.1, ActiveEnd = 0.2 },
					{ Full = "Assassin_Stab3", WindupEnd = 0.1, ActiveEnd = 0.2 },
					{ Full = "Assassin_Stab4", WindupEnd = 0.1, ActiveEnd = 0.2 },
				},
			} :: { [string]: { AttackAnim } },
			States = {},
		},

		-- ARCHER (ARI, art/archer-attacks). Her action ids are not the generic ones - the combo is
		-- ArcherShot1..3 and the charge is ArcherPierce - so ComboId names the combo's prefix and the
		-- charge is listed by id. Splits checked against ARI's splits.json, and each attack's three
		-- segments equal the action's own Windup / Active / Recovery in ArcherKitConfig.
		-- NOTE: those seconds are still "BOB PLACEHOLDER" in that config, not tuned - if DANA changes
		-- the RATIOS these clips have to be re-exported, not just re-numbered here (MAX knows).
		Archer = {
			ComboId = "ArcherShot",
			Combo = {
				-- the default pick, 3 shots standing still; "TwoMoving" has no clips yet
				Three = {
					{ Full = "Archer_Combo1", WindupEnd = 0.15, ActiveEnd = 0.25 }, -- 0.15 / 0.10 / 0.20
					{ Full = "Archer_Combo2", WindupEnd = 0.15, ActiveEnd = 0.25 }, -- 0.15 / 0.10 / 0.20
					{ Full = "Archer_Combo3", WindupEnd = 0.1, ActiveEnd = 0.2 }, -- 0.10 / 0.10 / 0.10
				},
			} :: { [string]: { AttackAnim } },
			Special = {
				-- "Rain" has no clips yet: that pick falls back
				Net = { Full = "Archer_Net", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.30
			} :: { [string]: AttackAnim },
			ByAction = {
				-- The charged pierce: this is the RELEASE; the draw is the Charging state below.
				ArcherPierce = { Full = "Archer_Pierce_Release", WindupEnd = 0.1, ActiveEnd = 0.2 },
				-- The backflip has NO active phase (Active = 0, the 12-stud dash is its windup), so
				-- ActiveEnd == WindupEnd on purpose: a zero-length strike segment, which the player
				-- holds for one MinPhaseSeconds instead of scrubbing.
				ArcherEscape = { Full = "Archer_Escape_Back", WindupEnd = 0.25, ActiveEnd = 0.25 },
			} :: { [string]: ActionAnim },
			States = {
				-- No pick: her charge is always Piercing, so the clips are given directly.
				Charging = {
					Enter = "Archer_Pierce_ChargeStart",
					Loop = "Archer_Pierce_ChargeHold",
				} :: StateAnim,
				-- No Guarding: the archer cannot guard at all (CanGuard = false in her kit).
			},
		},

		-- TANK v2 (ARI, art/tank-anims-v2, docs/art/tank-anims/attach-spec.md). One _Full clip per
		-- attack: the split times are CLIP seconds (kfs_v2/splits.json) and match the action's own
		-- Windup / Active / Recovery one to one (TankKitConfig, ClassSkillConfig), so nothing is
		-- stretched. Titan Slam's four lashes are inside its windup (0.167-0.467 s), the landing at 0.55.
		Tank = {
			-- In combat (rods in the fists, KitVisuals' "WeaponDrawn"): his own idle / walk / run.
			-- Out of combat the stock loops play, the rods crossed on his back.
			Locomotion = { idle = "Tank_Idle", walk = "Tank_Walk", run = "Tank_Run" },
			LocomotionWhen = "WeaponDrawn",
			Parry = "Tank_Parry_Full", -- once over the guard loop when a parry lands (upper body)
			Combo = {
				-- the default pick; TwoHeavy has no clips yet, so it falls back
				ThreeAlternating = {
					{ Full = "Tank_Combo1_Full", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.20
					{ Full = "Tank_Combo2_Full", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.20
					{ Full = "Tank_Combo3_Full", WindupEnd = 0.35, ActiveEnd = 0.45 }, -- 0.35 / 0.10 / 0.35, knockdown
				},
			} :: { [string]: { AttackAnim } },
			-- The Tank's other attacks have their own action ids (TankEarthBreaker, TankHook,
			-- TankThrow, the class skills ClassTank*), not the generic Special / Charge.
			ByAction = {
				TankEarthBreaker = {
					Pick = "EarthBreaker", -- "Leap" has no clip yet: that variant falls back
					ByChoice = {
						InPlace = { Full = "Tank_EarthBreaker_Release_Full", WindupEnd = 0.15, ActiveEnd = 0.25 },
					} :: { [string]: AttackAnim },
				},
				TankHook = { Full = "Tank_Hook_Full", WindupEnd = 0.3, ActiveEnd = 0.4 }, -- 0.30 / 0.10 / 0.30
				-- Active here is the flight (Throw.Seconds 0.4), not a 0.1 contact: 0.10 / 0.40 / 0.40
				TankThrow = { Full = "Tank_Throw_Full", WindupEnd = 0.1, ActiveEnd = 0.5 },
				ClassTankQuake = { Full = "Tank_Skill_QuakeStomp_Full", WindupEnd = 0.35, ActiveEnd = 0.45 },
				ClassTankBulwark = { Full = "Tank_Skill_IronBulwark_Full", WindupEnd = 0.15, ActiveEnd = 0.2 },
				ClassTankTitan = { Full = "Tank_Skill_TitanSlam_Full", WindupEnd = 0.55, ActiveEnd = 0.65 },
			} :: { [string]: ActionAnim },
			States = {
				Charging = {
					Pick = "EarthBreaker",
					ByChoice = {
						InPlace = {
							Enter = "Tank_EarthBreaker_ChargeStart",
							Loop = "Tank_EarthBreaker_ChargeHold",
						},
					} :: { [string]: StateClips },
				},
				Guarding = {
					Pick = "Guard",
					ByChoice = { -- upper body only, as the warrior's
						X = { Enter = "Tank_Guard_Raise", Loop = "Tank_Guard_Loop" },
					} :: { [string]: StateClips },
				},
			},
		},
	},

	-- An attack's clips stop at once when the owner enters one of these states (interrupted).
	InterruptStates = { "Stunned", "Frozen", "KnockedDown", "Grabbed", "Downed", "Dead" },
}

return AnimationConfig

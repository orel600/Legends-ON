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
	-- The recovery plays at the clip's own pace and goes on past the action's end (a SampleClip with
	-- no EndAt); Root = the root path to follow (a SampleClip's clip). Set by CharacterAnimator.
	Tail: boolean?,
	Root: string?,
}
-- One of ARI's sample-move clips (art/char/sample_moves, natural pass), cut at its OWN markers, which
-- live in SampleMovePaths (generated from ARI's json): when ARI re-times a clip, re-run
-- tools/sample-moves/gen_paths.py and nothing here changes. The action plays:
--   from Start: 0 for Hit 1, else the Windup marker of its Hit (FromWindup: that marker for Hit 1 too,
--     e.g. a charge's release, whose charge is in the clip's first part),
--   strike at Hits[Hit],
--   to Windups[EndAt] (the next combo step carries on there in the same track), else the clip's end:
--     the recovery then plays at the clip's own pace past the server's Recovery (the follow-through),
--     until it ends, the hero moves, or a new attack blends over it (clip-hit-timing.md).
-- Root: the local hero's HumanoidRootPart follows the clip's root path (false = never; actions that
-- move the hero themselves - Movement, Lunge, Launch, RepositionBehind - never do).
export type SampleClip = {
	Sample: string,
	Hit: number,
	EndAt: number?,
	FromWindup: boolean?,
	Root: boolean?,
	-- plan d: a charged action's charge part is its own clip (<Sample>_Charge). It plays once while
	-- Charging and holds its last frame; the release (this clip, from 0) plays on the release.
	Charge: string?,
}
export type AttackAnim = AttackClips | FullClip | SampleClip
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
		-- 9.12 Tank overhaul: heavy heel-to-toe stride (rig-animator gait on TankRig, built in an empty
		-- Baseplate), arms keep the idle's rods-up hold. Was 92819741267989 (short shuffle).
		Tank_Walk = 124544647971098,
		Warrior_Combo3_Hit1_Recover = 116260632049359, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 133203897540969
		Warrior_Combo3_Hit1_Strike = 105211621894185, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 135204153919728
		Warrior_Combo3_Hit1_Windup = 85172174424839, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 127151677980779
		Warrior_Combo3_Hit2_Recover = 130567915947528, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 92424491051069
		Warrior_Combo3_Hit2_Strike = 102356861090841, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 90391121632174
		Warrior_Combo3_Hit2_Windup = 133493540504701, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 77702164356806
		Warrior_Combo3_Hit3 = 81514757017394, -- v6 padded, 4.12 de-spiked re-upload (warrior c031b88, see ClipEnds); was 117601904357564
		-- WB-B (ARI's plan-d re-time, per-class refit: art/sample-moves 5722594, LegendsOn 12-04): all three combo cuts in
		-- one clip, each first Hit marker on the server windup (Hits 0.15 / 0.55 / 1.03 s).
		Warrior_WB = 75224453685148,
		-- ARI's plan-d sample moves, re-solved per class on its own visual rig so the feet stay on
		-- the floor (art/char/sample_moves/anim-ids.json, art/sample-moves @ bde2244 bone-space re-export, group LegendsOn, 12-04)
		Archer_AR1 = 87212362672298,
		Archer_AR2 = 82293893814548,
		Archer_AR2_Charge = 92255608224996, -- plan d: the charge part, held on its last frame
		Archer_AR3 = 104696161940941,
		Archer_AR4 = 74201352842391,
		Archer_AR5 = 118159289138410,
		Archer_AR6 = 119527652960873,
		Archer_AR7 = 107573368474504,
		Archer_AR8 = 140126580890372,
		Assassin_AS1 = 126524498144880,
		Assassin_AS2 = 97636971036565,
		Assassin_AS2_Charge = 125869667439863, -- plan d: the charge part, held on its last frame
		Assassin_AS3 = 88869789024781,
		Assassin_AS4 = 108907720181849,
		Assassin_AS5 = 126780356579260,
		Assassin_AS6 = 136706710274922,
		Assassin_AS7 = 123874268234921,
		Mage_MG1 = 72013992532920,
		Mage_MG2 = 128158909592145,
		Mage_MG2_Charge = 77833237031184, -- plan d: the charge part, held on its last frame
		Mage_MG3 = 140355382701251,
		Mage_MG4 = 124852953681314,
		Mage_MG4_Charge = 82335493114261, -- plan d: the charge part, held on its last frame
		Mage_MG5 = 110291057564731,
		Mage_MG6 = 122405849898005,
		Mage_MG7 = 109880395415389,
		Mage_MG8 = 98742977498338,
		Tank_TN1 = 99436913873704,
		Tank_TN2 = 105878546758995,
		Tank_TN3 = 119779795419422,
		Tank_TN4 = 96483438816101,
		Tank_TN4_Charge = 116776402053285, -- plan d: the charge part, held on its last frame
		Tank_TN5 = 84076588044086,
		Tank_TN6 = 128160941481625,
		Tank_TN7 = 104981677725652,
		Tank_TN8 = 120119153341603,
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
		-- Warrior AAA (rig-animator, Stormforged rig; uploaded to the LegendsOn group 12-10)
		WAAA_BattleCry = 113817949918559,
		WAAA_Block_Impact = 71060977303419,
		WAAA_Combo = 75791852857083,
		WAAA_Death = 130810669306981,
		WAAA_Dodge = 116736776667580,
		WAAA_Fall = 118233320203098,
		WAAA_Guard_Loop = 134606764999789,
		WAAA_Guard_Raise = 108111935894853,
		WAAA_HitReact = 120988125625102,
		WAAA_Idle = 124911223932626,
		WAAA_Jump = 108783865228532,
		WAAA_Knockback = 74141375245460,
		WAAA_Land = 75225474263228,
		WAAA_Lunge = 81688861946653,
		WAAA_Parry = 104302267226674,
		WAAA_Run = 101653230530883,
		WAAA_Skyfall = 113739448722730,
		WAAA_Spin_Charge = 119380549397855,
		WAAA_Spin_Release = 115614989040598,
		WAAA_Sprint = 126997238407018,
		WAAA_Stagger = 102148377338137,
		WAAA_Turn_L = 136697960814459,
		WAAA_Turn_R = 89691669387589,
		WAAA_Walk = 74910691210855,
		WAAA_Whirlwind = 98066812837302,
		-- Warrior V6 body motion (rig-animator on SwordFighterRigV6, 12-11; creative-work/warrior-v6/rig).
		-- Run / walk: stride matched to the ground at the V6 visual's 1.25 scale under Stride.Kits.Warrior
		-- (the 12-10 run's feet were planted 9-11% of the frames at 16 studs/s, this one 26-35%).
		V6_Run = 71835586320098, -- not wired: Orel 12-11 kept Nir's shared run (RunClip) for the Warrior
		V6_Walk = 93543748132686,
		V6_Knockdown = 110768913896556, -- dropped to one knee on the sword, held until GetUp
		V6_GetUp = 78289564082920,
		-- Fire Mage (rig-animator on the skinned MageRig, 12-11; art/char/mage/anims/kfs, checked in Moon
		-- Animator 2; uploaded to LegendsOn, art/char/mage/anims/fm-anim-ids.json)
		FM_Bolt1 = 105375042991970,
		FM_Bolt2 = 108629304862968,
		FM_Bolt3 = 85552619463877,
		FM_Eruption = 121113753000666,
		FM_Eruption_Charge = 126781202671876,
		FM_Tsunami = 106893471010355,
		FM_Solar = 132773576253713,
		FM_Solar_Charge = 117830837318527,
		FM_Step = 81988837320745,
		FM_Vortex = 120163363268656,
		FM_Barrier = 137604613541548,
		FM_Meteors = 131464578783455,
		FM_Idle = 82638847432568,
		-- Fire Mage V2 (Orel 12-11 brief: staff in both fists, body drives the spell; rig-animator on the MageRig,
		-- creative-work/fire-mage/anim/v2; art/char/mage/anims/kfs/FM2_*, fm2-anim-ids.json). Wired below.
		FM2_Barrier = 119777749225195,
		FM2_Bolt1 = 121708653578555,
		FM2_Bolt2 = 103251059742651,
		FM2_Bolt3 = 88051658075512,
		FM2_Eruption = 73653571339642,
		FM2_Eruption_Charge = 103756796399945,
		FM2_Idle = 85395179964448,
		FM2_Meteors = 120370504918538,
		FM2_Solar = 86375132974328,
		FM2_Solar_Charge = 135103746398788,
		FM2_Step = 103696281773434,
		FM2_Tsunami = 102516482920842,
		FM2_Vortex = 84330559167881,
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
		Warrior_Guard_Raise = 138160157932090, -- 12-09 rig-animator polish (warrior-overhaul); was 101942829096390
		Warrior_Idle = 82191681998588,
		Warrior_Lunge_Recover = 121162954479379, -- 4.12 de-spiked re-upload (warrior c031b88); was 125429572586313
		Warrior_Lunge_Strike = 74270421410553, -- 4.12 de-spiked re-upload (warrior c031b88); was 117923834697618
		Warrior_Lunge_Windup = 87364740908115, -- 4.12 de-spiked re-upload (warrior c031b88); was 86465772976634
		Warrior_Parry_Recover = 131271794513824, -- 12-09 rig-animator polish (warrior-overhaul); was 96992618405602
		Warrior_Parry_Strike = 137075710903652, -- 12-09 rig-animator polish (warrior-overhaul); was 81085219830972
		Warrior_Parry_Windup = 131788833534538, -- 12-09 rig-animator polish (warrior-overhaul); was 134510860170920
		Warrior_Run = 138213823431650,
		Warrior_Skill_BattleCry_Recover = 118211924188862, -- 12-09 rig-animator polish (warrior-overhaul); was 90707938893543
		Warrior_Skill_BattleCry_Strike = 117076272902554, -- 12-09 rig-animator polish (warrior-overhaul); was 115787770829784
		Warrior_Skill_BattleCry_Windup = 83710486207630, -- 12-09 rig-animator polish (warrior-overhaul); was 71245278567381
		Warrior_Skill_Skyfall_Recover = 132751438498091, -- 12-09 rig-animator polish (warrior-overhaul); was 88093854225849
		Warrior_Skill_Skyfall_Strike = 110102930073972, -- 12-09 rig-animator polish (warrior-overhaul); was 114449419857074
		Warrior_Skill_Skyfall_Windup = 70495769196323, -- 12-09 rig-animator polish (warrior-overhaul); was 79566267650402
		Warrior_Skill_Whirlwind_Recover = 97860735305043, -- 12-09 rig-animator polish (warrior-overhaul); was 86991124956025
		Warrior_Skill_Whirlwind_Strike = 123216099321420, -- 12-09 rig-animator polish (warrior-overhaul); was 91446229955660
		Warrior_Skill_Whirlwind_Windup = 79736612531665, -- 12-09 rig-animator polish (warrior-overhaul); was 133444780063919
		Warrior_Whirlwind_ChargeHold = 84638833809689,
		Warrior_Whirlwind_ChargeStart = 128499626154446, -- 12-09 rig-animator polish (warrior-overhaul); was 128673016906778
		Warrior_Whirlwind_Release_Recover = 115605290822635, -- 12-09 rig-animator polish (warrior-overhaul); was 136993080666745
		Warrior_Whirlwind_Release_Strike = 132795777716253, -- 12-09 rig-animator polish (warrior-overhaul); was 133927666068439
		Warrior_Whirlwind_Release_Windup = 135557570392069, -- 12-09 rig-animator polish (warrior-overhaul); was 93162489957992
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
	FastEntryClips = { "WAAA_Guard_Raise" } :: { string }, -- (its raise is the guard's own 0.15 s)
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
	-- A SampleClip's strike segment: from its Hit marker, this long (clip s), or half the way to its end.
	SampleActiveSeconds = 0.1,
	-- A SampleClip's follow-through (Tail) stops with FadeOut once the hero moves faster than this
	-- (studs/s, the root's flat speed), so the legs go back to the walk.
	TailStopMoveSpeed = 2,
	MinPhaseSeconds = 0.05, -- a phase never plays faster than its clip squeezed into this
	-- Feet on the floor (Orel 12-04: "now he walks in the air"; QUINN: both ankles +0.25-0.44 over idle
	-- mid-combo on the refit clips). Each frame the visual drops until the lower boot's sole touches the
	-- raycast floor (QUINN 12-04: against the rest pose did nothing, the rig floats at rest too).
	-- Never in the air (jumps, leaps keep their height); SkipClips for a clip that hovers on the
	-- ground on purpose. CharacterAnimator.
	FootPlant = {
		-- PROTOTYPE for an in-game A/B (12-04): off by default. In Play, workspace attribute "FootPlant"
		-- (true / false) overrides this live, e.g. workspace:SetAttribute("FootPlant", true).
		Enabled = false,
		Attribute = "FootPlant",
		MaxDrop = 1.5, -- studs: never more than this
		Deadband = 0.03, -- studs: less than this is left alone (idle sway)
		Feet = { "LeftFoot", "RightFoot" }, -- the rig's foot Bones
		-- the worn boot on each foot Bone (ArmorSetConfig piece model names): its lowest corner is the sole
		Soles = { LeftFoot = "Boot_L", RightFoot = "Boot_R" } :: { [string]: string },
		AnkleToSole = 0.3, -- studs below the foot Bone when no boot is worn
		Clearance = 0, -- studs the sole stays above the floor
		GroundTolerance = 0.5, -- studs over the standing root height that still count as on the floor
		SkipClips = {} :: { string }, -- clips that leave the ground on purpose (a hover)
	},

	-- Run feel (Nir 6.12): rigged heroes lean into their run and bank into turns, tilted about the
	-- point under their feet (the feet stay put). Written on the same root weld as FootPlant.
	-- In Play, workspace attribute "RunLean" (true / false) overrides Enabled live.
	RunLean = {
		Enabled = true,
		Attribute = "RunLean",
		FullSpeed = 18, -- studs/s that gives the full lean (heroes run ~16)
		ForwardDeg = 7, -- forward lean at full speed
		SideDeg = 3, -- lean toward a sideways step at full speed
		BackDeg = 3, -- most backward lean while back-pedalling
		AccelDegPerUnit = 0.12, -- extra lean per stud/s² of speed change (a start leans in, a stop settles back)
		AccelMaxDeg = 4,
		BankDegPerRad = 4, -- lean into a turn, per rad/s of turning, at full speed
		BankMaxDeg = 6,
		AirScale = 0.5, -- lean kept while in the air
		Response = 9, -- how fast the lean follows (1/s; higher = snappier)
	},

	-- Walk / run playback speed per kit, on top of the stock Animate's own speed sync, so a kit's
	-- stride matches the ground (no foot sliding). 1 = unchanged. In Play, workspace attribute
	-- "RunStride_<Kit>" (a number, e.g. RunStride_Warrior = 1.15) overrides the kit's value live.
	Stride = {
		Default = 1,
		-- Asta 3, 6.12, on the Superhero run (RunClip): best between 1.0 and ~1.2; Tank (slower) ~1.35
		Kits = { Warrior = 1, Tank = 1.3, Archer = 1.1, Mage = 1.1, Assassin = 1 } :: { [string]: number },
		-- Walk only, where a kit's own walk wants another speed than its run (Orel 12-11: the Warrior keeps
		-- Nir's shared run; V6_Walk is stride-matched at 0.84 on the V6 visual's 1.25 scale)
		WalkKits = { Warrior = 0.84 } :: { [string]: number },
		AttributePrefix = "RunStride_",
	},

	-- The run every hero plays (Nir 6.12 picked it from Asta's side-by-side of Roblox's own free runs:
	-- least foot sliding on all 5 classes). Roblox's "Superhero" run. Replaces the stock run and the
	-- kits' own runs (Warrior_Run, Tank_Run); idle / walk unchanged. 0 = off (the old runs).
	RunClip = 616117076,

	-- While running, the weapon arms swing less (people holding a weapon do), so the weapon stays
	-- steadier: each listed arm Bone keeps only (1 - Damp) of its swing around its own average pose.
	-- Off during attack / state clips. Sides by the hand(s) holding a weapon (ModelSwapConfig).
	SteadyArms = {
		Damp = 0.6,
		MinSpeed = 4, -- studs/s (flat) from which it applies
		Kits = {
			Warrior = { "Right" },
			Mage = { "Right" },
			Archer = { "Left" },
			Assassin = { "Right", "Left" },
			Tank = { "Right", "Left" },
		} :: { [string]: { string } },
		Bones = { "UpperArm", "LowerArm" }, -- per side: "RightUpperArm", ...
		-- Kits whose long weapon hit the floor on the shared run (Asta 3, 6.12: Warrior sword tip-down,
		-- Tank drawn rods): their weapon arms (and hands) hold the kit's own idle ready-pose instead
		-- (Nir-approved hold), recorded while the kit's idle clip plays, at HoldWeight. Only while the
		-- kit's own loops are on (Tank: rods drawn).
		HoldFromIdle = { Warrior = true, Tank = true } :: { [string]: boolean },
		HoldWeight = 0.85,
		HoldBones = { "UpperArm", "LowerArm", "Hand" },
	},

	-- Studio A/B only: workspace attribute holding a run AnimationId (number) that every hero's run
	-- plays instead (e.g. Roblox's own Rthro run 2510198475). Unset = normal.
	RunClipTestAttribute = "RunClipTest",

	-- Fade for the idle / walk / run loops (softer start and stop than the other mirrored tracks).
	LocomotionFade = 0.2,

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
			-- Warrior AAA (Phase 2, rig-animator on the Stormforged rig, art/char/warrior/anims/kfs/WAAA_*).
			-- Every Hit marker sits on the server's own windup time (docs/art/warrior-aaa/phase0-audit.md),
			-- so each segment plays at 1x and no gameplay timing moves. Rollback: the block in git history
			-- before this one (WB-B combo, Warrior_* v2 clips).
			Combo = {
				-- one clip, three hits: forehand flat slash, backhand rising cut, two-hand overhead cleave
				Three = {
					{ Sample = "WAAA_Combo", Hit = 1, EndAt = 2, Root = false },
					{ Sample = "WAAA_Combo", Hit = 2, EndAt = 3, Root = false },
					{ Sample = "WAAA_Combo", Hit = 3, Root = false },
				},
			} :: { [string]: { AttackAnim } },
			Special = {
				Lunge = { Sample = "WAAA_Lunge", Hit = 1, Root = false }, -- WN4: the thrust lands as the dash ends
			} :: { [string]: AttackAnim },
			Charge = { -- the release (WarriorCharge's AttackStarted); the coil plays while charging
				Spin = { Sample = "WAAA_Spin_Release", Hit = 1, Root = false, Charge = "WAAA_Spin_Charge" },
			} :: { [string]: AttackAnim },
			ByAction = {
				ClassWarriorWhirl = { Sample = "WAAA_Whirlwind", Hit = 1, Root = false },
				ClassWarriorCry = { Sample = "WAAA_BattleCry", Hit = 1, Root = false },
				ClassWarriorSkyfall = { Sample = "WAAA_Skyfall", Hit = 1, Root = false },
			} :: { [string]: ActionAnim },
			-- Played once, upper body, on the parrier when a parry lands (CombatEvent "Parried").
			Parry = "WAAA_Parry",
			-- the kit's own loops in place of the stock Animate tracks of that name (idle / walk / run /
			-- jump / fall); OwnRun = true would keep a kit's own run instead of the shared RunClip
			Locomotion = {
				idle = "WAAA_Idle",
				walk = "V6_Walk", -- run: Nir's shared RunClip (Orel 12-11)
				jump = "WAAA_Jump",
				fall = "WAAA_Fall",
			} :: { [string]: string },
			-- things that happen TO the hero (CharacterAnimator hookReactions; presentation only)
			Reactions = {
				Hit = "WAAA_HitReact",
				Blocked = "WAAA_Block_Impact",
				Knockback = "WAAA_Knockback",
				Stagger = "WAAA_Stagger",
				Knockdown = "V6_Knockdown", -- held on its kneel until the status ends
				GetUp = "V6_GetUp",
				Land = "WAAA_Land",
				Death = "WAAA_Death",
			} :: { [string]: string },
			-- ActionState loops, by state, then by the pick that owns the state.
			States = {
				Charging = {
					Pick = "Charge",
					ByChoice = {
						Spin = { Enter = "WAAA_Spin_Charge", Loop = "WAAA_Spin_Charge" },
					} :: { [string]: StateClips },
				},
				Guarding = {
					Pick = "Guard",
					ByChoice = { -- upper body only: the walk plays under it
						Partial = { Enter = "WAAA_Guard_Raise", Loop = "WAAA_Guard_Loop" },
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
				StaffShock = { -- MG1 (3 hit markers; the 2nd step's follow-through holds the 3rd)
					{ Sample = "Mage_MG1", Hit = 1, EndAt = 2, Root = false },
					{ Sample = "Mage_MG1", Hit = 2, Root = false },
				},
			} :: { [string]: { AttackAnim } },
			-- ARI's sample moves (picked style A). Root = false: MageFX moves her along the clip's root
			-- path itself (feat/mage-fx, Cfg.Clip). Wall and Collapse: the release (their charge is the
			-- clip's first part, so it starts at the hit's Windup marker).
			ByAction = {
				MageWall = { Sample = "Mage_MG2", Hit = 1, FromWindup = true, Root = false, Charge = "Mage_MG2_Charge" },
				MageCold = { Sample = "Mage_MG3", Hit = 1, Root = false },
				MageCollapse = {
					Sample = "Mage_MG4",
					Hit = 1,
					FromWindup = true,
					Root = false,
					Charge = "Mage_MG4_Charge",
				},
				MageBlink = { Sample = "Mage_MG5", Hit = 1, Root = false },
				ClassMageMissiles = { Sample = "Mage_MG6", Hit = 1, Root = false },
				ClassMageWell = { Sample = "Mage_MG7", Hit = 1, Root = false },
				ClassMageMeteor = { Sample = "Mage_MG8", Hit = 1, Root = false },
				-- FIRE MAGE (Orel 12-11, rig-animator on the MageRig: creative-work/fire-mage/anim, art/char/mage/anims/kfs
				-- FM_*). Every Hit marker sits on the server's Windup (MageKitConfig.Fire), so each plays at 1x. The held
				-- casts play their charge clip (last pose held) while Charging, then the release.
				MageFireBolt1 = { Sample = "FM2_Bolt1", Hit = 1, Root = false },
				MageFireBolt2 = { Sample = "FM2_Bolt2", Hit = 1, Root = false },
				MageFireBolt3 = { Sample = "FM2_Bolt3", Hit = 1, Root = false },
				MageEruption = { Sample = "FM2_Eruption", Hit = 1, Root = false, Charge = "FM2_Eruption_Charge" },
				MageTsunami = { Sample = "FM2_Tsunami", Hit = 1, Root = false },
				MageSolar = { Sample = "FM2_Solar", Hit = 1, Root = false, Charge = "FM2_Solar_Charge" },
				MageStep = { Sample = "FM2_Step", Hit = 1, Root = false },
				ClassMageVortex = { Sample = "FM2_Vortex", Hit = 1, Root = false },
				ClassMageBarrier = { Sample = "FM2_Barrier", Hit = 1, Root = false },
				ClassMageMeteors = { Sample = "FM2_Meteors", Hit = 1, Root = false },
			} :: { [string]: ActionAnim },
			-- the Fire Mage's own breathing idle (staff held); walk and run stay the shared ones
			Locomotion = { idle = "FM2_Idle" } :: { [string]: string },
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
				FourStabs = { -- AS1
					{ Sample = "Assassin_AS1", Hit = 1, EndAt = 2 },
					{ Sample = "Assassin_AS1", Hit = 2, EndAt = 3 },
					{ Sample = "Assassin_AS1", Hit = 3, EndAt = 4 },
					{ Sample = "Assassin_AS1", Hit = 4 },
				},
			} :: { [string]: { AttackAnim } },
			-- ARI's sample moves (picked style C). Backstab: the release after its charge.
			ByAction = {
				AssassinBackstab = {
					Sample = "Assassin_AS2",
					Hit = 1,
					FromWindup = true,
					Charge = "Assassin_AS2_Charge",
				},
				AssassinSmoke = { Sample = "Assassin_AS3", Hit = 1 },
				AssassinDash = { Sample = "Assassin_AS4", Hit = 1 },
				ClassAssassinStep = { Sample = "Assassin_AS5", Hit = 1 },
				ClassAssassinVenom = { Sample = "Assassin_AS6", Hit = 1 },
				ClassAssassinReaper = { Sample = "Assassin_AS7", Hit = 1 },
			} :: { [string]: ActionAnim },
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
				Three = { -- AR1
					{ Sample = "Archer_AR1", Hit = 1, EndAt = 2 },
					{ Sample = "Archer_AR1", Hit = 2, EndAt = 3 },
					{ Sample = "Archer_AR1", Hit = 3 },
				},
			} :: { [string]: { AttackAnim } },
			Special = {
				-- "Rain" has no clips yet: that pick falls back
				Net = { Full = "Archer_Net", WindupEnd = 0.2, ActiveEnd = 0.3 }, -- 0.20 / 0.10 / 0.30
			} :: { [string]: AttackAnim },
			ByAction = {
				-- The charged pierce: this is the RELEASE; the draw is the Charging state below.
				-- ARI's sample moves (picked style B), ahead of the older clips below for the same picks
				ArcherSpecial = {
					Pick = "Special",
					ByChoice = {
						Net = { Sample = "Archer_AR3", Hit = 1 },
						Rain = { Sample = "Archer_AR4", Hit = 1 },
					} :: { [string]: AttackAnim },
				},
				ClassArcherFan = { Sample = "Archer_AR6", Hit = 1 },
				ClassArcherMark = { Sample = "Archer_AR7", Hit = 1 },
				ClassArcherStorm = { Sample = "Archer_AR8", Hit = 1 },
				ArcherPierce = { Sample = "Archer_AR2", Hit = 1, FromWindup = true, Charge = "Archer_AR2_Charge" }, -- (was Archer_Pierce_Release)
				-- The backflip has NO active phase (Active = 0, the 12-stud dash is its windup), so
				-- ActiveEnd == WindupEnd on purpose: a zero-length strike segment, which the player
				-- holds for one MinPhaseSeconds instead of scrubbing.
				ArcherEscape = { Sample = "Archer_AR5", Hit = 1 }, -- (was Archer_Escape_Back, 0.25 / 0 / ...)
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
				ThreeAlternating = { -- TN1
					{ Sample = "Tank_TN1", Hit = 1, EndAt = 2 },
					{ Sample = "Tank_TN1", Hit = 2, EndAt = 3 },
					{ Sample = "Tank_TN1", Hit = 3 },
				},
			} :: { [string]: { AttackAnim } },
			-- The Tank's other attacks have their own action ids (TankEarthBreaker, TankHook,
			-- TankThrow, the class skills ClassTank*), not the generic Special / Charge.
			ByAction = {
				TankEarthBreaker = {
					Pick = "EarthBreaker",
					ByChoice = {
						-- the TN4 sample's leap is vertical, in the clip (its root barely moves): InPlace
						InPlace = { Sample = "Tank_TN4", Hit = 1, FromWindup = true, Charge = "Tank_TN4_Charge" },
						Leap = { Sample = "Tank_TN4", Hit = 1, FromWindup = true, Charge = "Tank_TN4_Charge" },
					} :: { [string]: AttackAnim },
				},
				-- ARI's sample moves (picked style C); the _Full clips stay registered in AssetIds
				TankHook = { Sample = "Tank_TN5", Hit = 1, EndAt = 2 }, -- TN5 holds the hook, then the throw
				-- Active here is the flight (Throw.Seconds 0.4), not a 0.1 contact: 0.10 / 0.40 / 0.40
				TankThrow = { Sample = "Tank_TN5", Hit = 2 },
				ClassTankQuake = { Sample = "Tank_TN6", Hit = 1 },
				ClassTankBulwark = { Sample = "Tank_TN7", Hit = 1 },
				ClassTankTitan = { Sample = "Tank_TN8", Hit = 1 },
			} :: { [string]: ActionAnim },
			States = {
				Charging = {
					Pick = "EarthBreaker",
					ByChoice = {
						InPlace = {
							Enter = "Tank_EarthBreaker_ChargeStart",
							Loop = "Tank_EarthBreaker_ChargeHold",
						},
						Leap = {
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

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

export type AttackClips = { Windup: string, Strike: string, Recover: string }
export type FullClip = {
	Full: string,
	WindupEnd: number, -- clip seconds: where the windup ends and the strike begins
	ActiveEnd: number, -- clip seconds: where the strike ends and the recovery begins
}
export type AttackAnim = AttackClips | FullClip
export type StateClips = { Enter: string, Loop: string }

local AnimationConfig = {
	StudioLocalClips = true, -- Studio: register the KeyframeSequences locally (false = Studio acts live)
	StudioClipsFolder = "WarriorClips", -- ReplicatedStorage.<this> (default.project.json)
	AssetIds = {} :: { [string]: number }, -- clip name -> uploaded id (Orel's yes first)
	LoadTimeoutSeconds = 5, -- a clip still at Length 0 after this is treated as missing
	FadeIn = 0.06, -- into the windup / a state's entry
	FadeOut = 0.15, -- out of the recover / a state's loop
	PhaseFade = 0, -- between the phase clips (they join exactly)
	MinPhaseSeconds = 0.05, -- a phase never plays faster than its clip squeezed into this

	-- Per kit; attacks are picked by the kit's live Choices (Studio "/dbg kit" included). A pick with
	-- no entry (e.g. Combo "Four", Charge "Overhead") has no clips: that action uses the fallback.
	Kits = {
		Warrior = {
			Combo = {
				Three = {
					{
						Windup = "Warrior_Combo3_Hit1_Windup",
						Strike = "Warrior_Combo3_Hit1_Strike",
						Recover = "Warrior_Combo3_Hit1_Recover",
					},
					{
						Windup = "Warrior_Combo3_Hit2_Windup",
						Strike = "Warrior_Combo3_Hit2_Strike",
						Recover = "Warrior_Combo3_Hit2_Recover",
					},
					{
						Windup = "Warrior_Combo3_Hit3_Windup",
						Strike = "Warrior_Combo3_Hit3_Strike",
						Recover = "Warrior_Combo3_Hit3_Recover",
					},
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
	},

	-- An attack's clips stop at once when the owner enters one of these states (interrupted).
	InterruptStates = { "Stunned", "Frozen", "KnockedDown", "Grabbed", "Downed", "Dead" },
}

return AnimationConfig

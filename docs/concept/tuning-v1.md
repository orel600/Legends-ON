# Tuning v1 — the numbers BOB asked DANA for

**לאורל ולניר בשורה אחת:** זה דף עבודה פנימי ל-BOB. הוא לא מבקש מכם שום החלטה, והוא לא משנה אף דבר שאתם בחרתם.

**What this is:** every field marked `BOB PLACEHOLDER` in the configs, with its current value, the value DANA proposes, and the reason in one line. BOB copies the proposed column in.

**Where they live:** `src/shared/Config/TankKitConfig.luau`, `WaveConfig.luau`, `CombatConfig.luau`, and `WarriorKitConfig.luau` (on `feat/warrior-kit`, not yet on main).

| Mark | Meaning |
|---|---|
| ✔️ | **Keep BOB's value.** It was a good guess; the reason records why, so it is not re-guessed later. |
| ⚠️ | **Change.** DANA proposes a different value, reason given. |
| 🔒 | **Test-measured. Do not change without QUINN.** Changing it changes whether a fight is fair. |

**One rule above all the numbers:** `Active = 0.1` everywhere. A hit is a moment; weight comes from the windup and recovery around it. Do not vary it per move.

---

## 0. The one real conflict found — read this first

**As it stands, W6 cannot be staggered, and that kills the mage's only armour answer.** The chain in `mage-kit-v1.md` §3 is: wall entry applies `Staggered` → cold turns `Staggered` into `Frozen` → a direct hit shatters and breaks armour. If W6 cannot be staggered it can never be frozen, so the mage can never break its armour — and that chain is exactly what Orel is being asked to approve as mage question 4.

**But fixing it needs a code change first, not a value change.** Today one flag, `CanBeStaggered`, drives both `CannotBeStaggered` and `CannotBeKnockedDown`. Flipping it to `true` for W6 would also make a 3.4-stud armoured quadruped knock down like a swarm creature, which is wrong.

**BOB: please split the flag into two.**

| Step | What |
|---|---|
| 1 | Split `CanBeStaggered` into **`CanBeStaggered`** and **`CanBeKnockedDown`**, each driving only its own immunity. |
| 2 | W6: `CanBeStaggered = true`, **`CanBeKnockedDown = false`**. It stumbles, it never goes down. |
| 3 | W9 and W10: both `false`, as now. |
| 4 | Everything else: both `true`, as now. |

**Why these are two different things:** stagger is a one-second interruption that the co-op system needs as a *handle* — it is the only way into `Frozen`. Knockdown is a creature lying on the floor. A heavy creature should be interruptible without being floorable, and keeping them on one flag means we cannot say that. Armour is what protects W6, not immunity to stumbling.

---

## 1. `CombatConfig.luau` — global

| Field | Current | Proposed | Why |
|---|---|---|---|
| ✔️ `PlayerMaxHealth` | 100 | 100 | Fallback only, for a player with no class. Every kit overrides it (tank 200, warrior 120, archer 90, mage 80, assassin 70). |
| ⚠️ `PlayerRespawnSeconds` | 5 | 5, **lobby only** | Not a change in value but in scope: **inside a run nothing respawns on a timer.** A Dead player returns at the next wave start (`stage1-waves-v1.md` §3.1) and the wave director owns that. If this timer runs during a wave it breaks the loss condition. |
| ✔️ `Guard.DamageMultiplier` | 0.5 | 0.5 | Generic default = the warrior's Partial guard. Roles that differ carry their own (tank blocks 100% frontal). |
| 🔒 `Guard.ParryWindowSeconds` | 0.2 | 0.2 | The generic parry window. Measured under 150 ms latency; the tank's 0.3 is its documented exception. |
| 🔒 `Guard.ParryStunSeconds` | 1 | 1 | Long enough for one punish, short enough that parry-locking a creature is not a strategy. |
| ✔️ `Downed.BleedoutSeconds` | 20 | 20 | From the doc. Only matters while another player is alive (§3.1). |
| ✔️ `Downed.ReviveSeconds` | 3 | 3 | From the doc. Long enough that reviving mid-wave is a real risk. |
| ⚠️ `Downed.ReviveHealthFraction` | 0.3 | **0.3, plus a separate wave-end value of 0.5** | The doc says 50% and the code says 30%, and **both are right for different cases**: an ally reviving you mid-wave is a rescue under fire, so 30%; the automatic revive at wave end is a reset, so 50%. Two fields, not one compromise. |

---

## 2. `TankKitConfig.luau`

| Field | Current | Proposed | Why |
|---|---|---|---|
| ✔️ `Combo.WindowSeconds` | 0.6 | 0.6 | Longer than the longest combo recovery (0.5), so the chain forgives a late press under lag. Same value as the warrior's — one number for players to learn. |
| ✔️ `Combo.KnockdownSeconds` | 1 | 1 | Matches `Staggered` elsewhere; one "you are on the floor" duration across the game. |
| ✔️ `TwoHeavy.Windup` / `Recovery` | {0.35, 0.45} / {0.35, 0.6} | same | Heavy and slow is the point of this option. Not the built default. |
| ✔️ `ThreeAlternating.Windup` / `Recovery` | {0.2, 0.2, 0.35} / {0.2, 0.2, 0.5} | same | ~1.95 s for the full 46-damage chain. The built default, and the one to animate. |
| ✔️ `Active` (both combos) | 0.1 | 0.1 | The global rule. |
| ✔️ `EarthBreaker.Windup` | 0.15 | 0.15 | The beat between release and impact that sells the weight. |
| ✔️ `EarthBreaker.Cooldown` | 2 | 2 | With 1.2 s charge and 0.6 s recovery that is a ~3.8 s cycle. Deliberately slower than the warrior's spin (1 s) — the tank's version hits harder and wider. |
| ✔️ `EarthBreaker.KnockdownSeconds` | 1.5 | 1.5 | Longer than the combo's 1 s because this is the big area knockdown; it is the tank's crowd answer. |
| ✔️ `EarthBreaker.LeapHeight` / `LeapSeconds` | 5 / 0.5 | same | Only if Orel picks Leap. Do not tune further until he does. |
| ✔️ `Guard.ParryKnockbackSeconds` | 0.2 | 0.2 | Same as everywhere; one push duration. |
| ✔️ `Hook.Windup` / `Active` / `Recovery` | 0.3 / 0.1 / 0.3 | same | Slower windup than a basic hit, so the hook is committed and readable. |
| ✔️ `Hook.LiftHeight` | 3 | 3 | Chest height: readable, and the target is clearly *held*. Deliberately lower than the warrior's launcher (4), which throws a target up rather than holding it. |
| ✔️ `Hook.HoldDistance` | 3 | 3 | In front, not overhead, so teammates can hit it. |
| ✔️ `Hook.PullSeconds` | 0.3 | 0.3 | Matches the windup, so pull and lift read as one motion. |
| ✔️ `Hook.SelfPullStopDistance` | 3 | 3 | Lands in melee range, not inside the enemy. Only matters if Orel picks PullSelf. |
| ✔️ `Hook.BreakOnHolderDamage` | 20 | 20 | Well chosen: a W9 hit (32) drops the grab, two W1 bites (10 each) do not. A serious hit interrupts; chip damage does not. |
| ✔️ `Hook.MaxCarryDistance` | 6 | 6 | Stops the tank walking a held enemy across the room. |
| ✔️ `Throw.Distance` / `Height` / `Seconds` | 10 / 4 / 0.4 | same | An arc you can see coming and step out of. |
| ✔️ `Throw.ImpactRadius` | 5 | 5 | Matches the doc's "10 damage to whoever it lands on" being a real but small area. |
| ✔️ `Throw.Windup` / `Recovery` | 0.1 / 0.4 | same | Quick to release, slow to recover: the throw is the commitment. |

---

## 3. `WarriorKitConfig.luau` (on `feat/warrior-kit`)

| Field | Current | Proposed | Why |
|---|---|---|---|
| ✔️ `Combo.WindowSeconds` | 0.6 | 0.6 | Same as the tank, on purpose. |
| ✔️ `Three.Windup` / `Recovery` | {0.15, 0.15, 0.25} / {0.15, 0.15, 0.35} | same | Clearly faster than the tank's, which is the difference between the two melee roles. The built default. |
| ✔️ `Four.Windup` / `Recovery` / `StabStepStuds` | {0.15×3, 0.25} / {0.15×3, 0.4} / 3 | same | Not the default; the 3-stud step is what makes the fourth hit feel like a thrust. |
| ✔️ `Active` | 0.1 | 0.1 | The global rule. |
| ✔️ `Spin.Windup` | 0.1 | 0.1 | Short: the charge time already provides the commitment. |
| ✔️ `Spin.Cooldown` | 1 | 1 | Shorter than the tank's 2 s because it does less damage over a smaller radius, and the warrior is the faster character. |
| ✔️ `Overhead.Windup` | 0.15 | 0.15 | Same beat as the tank's slam; both are overhead commits. |
| ✔️ `Lunge.Seconds` | 0.25 | 0.25 | 14 studs in 0.25 s reads as a lunge rather than a teleport. |
| ✔️ `Lunge.PathWidth` | 3 | 3 | Narrow, so passing through the intended target is a decision and not a sweep. |
| ✔️ `Lunge.Recovery` | 0.3 | 0.3 | Enough exposure that a missed lunge is punished, per the doc's "a missed heavy leaves you open". |
| ✔️ `Launcher.LiftHeight` | 4 | 4 | Higher than the tank's hold (3): this one knocks a target up rather than holding it. |
| ✔️ `Launcher.Range` / `Width` | 6 / 4 | same | Shorter than the combo's 8 reach, so it is a positioning move. |
| ✔️ `Launcher.Windup` / `Recovery` | 0.2 / 0.4 | same | Slower than a combo hit; it is a setup, not a filler. |
| ⚠️ `Guard.Heavy.MoveSpeedMultiplier` | 0.2 | **0.3** | At 0.2 the warrior's Heavy guard is the tank's Wall guard exactly, and `warrior-kit-v1.md` §1.4 says the contrast with the tank *is* the design: the tank absorbs and stops, the warrior absorbs less and keeps moving. 0.3 is still far heavier than Partial's 0.5 without making him a tank clone. |
| ✔️ `Guard.ParryKnockbackSeconds` | 0.2 | 0.2 | Same as everywhere. |

---

## 4. `WaveConfig.luau`

### Shared

| Field | Current | Proposed | Why |
|---|---|---|---|
| ⚠️ `MELEE_WINDUP` | 0.35 | **0.45** 🔒 | This is the telegraph before every melee creature hit, and 0.35 s is about 10 frames. In a dark room with low mist that is very little time to read a tell, and "a hit you did not see coming" is the top thing we are asking Orel and Nir to report. **QUINN measures this in the greybox under the real fog before it is final.** |
| ✔️ `AGGRO` | 400 | 400 | Arena-wide on purpose: a creature that cannot find you is a wave that never ends. |
| ⚠️ `LEASH` | 500 | 500, **as a safety net only** | Not a value change: the real leash is **the room** (`stage1-waves-v1.md` §1.1), and 500 studs is effectively no leash. Keep it as a backstop for a creature that escapes the room check. |

### Per slot

| Slot | Field | Current | Proposed | Why |
|---|---|---|---|---|
| W1 | `AttackRange` / `AttackWindup` | 4 / 0.25 | same | Shorter tell than the shared 0.45 is correct: W1 is the fast nuisance, and its threat is numbers, not any single bite. |
| W2 | `AttackRange` | 40 | 40, **capped by fog** | Must stay inside the verified fog distance, or it shoots you from somewhere you cannot see — the same rule as the archer's range (`archer-kit-v1.md` §2.1). |
| W2 | `AttackWindup` / `PreferredRange` | 0.6 / 25 | same | A long tell for a ranged attack, and it holds its distance instead of closing. |
| W3 | `ChargeTelegraphSeconds` | 0.8 | 0.8 🔒 | **The whole fight is this number.** W3 exists to teach timed guard; too short and it is unfair, too long and it is free. Do not change without QUINN. |
| W3 | `AttackWindup` / `AttackRange` | 0.1 / 4 | same | The telegraph already did the warning; the impact itself is immediate. |
| W3 | `ChargeDistance` / `ChargeTriggerRange` | 20 / 18 | same | Correct as set: it overshoots by 2 studs, so stepping aside works. |
| W3 | `AttackInterval` | 3 | 3 | Time to recover and re-telegraph, so a charger is a rhythm and not a blender. |
| W4 | `PostDiveLowSeconds` | 1.5 | 1.5 🔒 | **The clip that makes wave 4 possible for a melee-only party** (`party-coop-v1.md` §4.2). Shortening it re-opens that gap. |
| W4 | `HoverHeight` | 10 | 10 🔒 | Must stay ≤ 12 so the tank's hook can reach it; at 13 the tank stops being an answer to the flyer. |
| W4 | `AttackWindup` / `DiveCooldown` / `AttackInterval` | 0.6 / 3 / 3 | same | A visible dive, then a pause long enough to punish it. |
| W5 | `AttackInterval` / `AttackRange` | 1.4 / 4.5 | same | Middling on both: W5's threat is what it leaves behind, not its attack. |
| W5 halves | `AttackInterval` / `AttackRange` / `AttackWindup` | 0.9 / 4 / 0.25 | same | Deliberately identical to W1: the halves *are* a swarm, and reusing the numbers makes that read. |
| W6 | `AttackInterval` / `AttackRange` | 1.8 / 5 | same | Slow and long-reaching; you lose to it by standing still, not by being out-sped. |
| W6 | `CanBeStaggered` / `CanBeKnockedDown` | `false` (one flag) | **`true` / `false`** ⚠️ | See §0 — needs the flag split first. It stumbles, it never goes down. |
| W7 | `AttackInterval` | 6 | 6 | Time between grab attempts. Long, because a successful grab is already a crisis. |
| W7 | `AttackRange` / `AttackWindup` | 4.5 / 0.5 | same | The 0.5 s reach is the only warning you get, so it is longer than a normal melee tell. |
| W8 | `AttackInterval` / `AttackRange` | 2 / 4.5 | same | Its damage is incidental; the shield is the threat. |
| W9 | `AttackInterval` / `AttackRange` / `AttackWindup` | 2.5 / 6 / 0.6 | same | Big, slow and readable — it is meant to be fought like a player. |
| W9 | `GuardArcDegrees` | 120 | 120 | Matches the tank's X guard, so "get behind it" is the same lesson in both directions. |
| W9 | `CanBeStaggered` / `CanBeKnockedDown` | `false` | both `false` | Correct. Stagger-locking the elite would delete the fight it exists to be. |
| W10 | `AttackInterval` / `AttackRange` / `AttackWindup` | 2.5 / 8 / 0.8 | same | Unchanged until Orel answers whether W10 is a boss at all. |
| W10 | `CanBeStaggered` / `CanBeKnockedDown` | `false` | both `false` | A boss that can be staggered is a boss that can be held still. |

### Limits, flow and AI

| Field | Current | Proposed | Why |
|---|---|---|---|
| ✔️ `SpawnTickSeconds` | 0.5 | 0.5 | With `MaxSpawnsPerTick` this is what stops 15 creatures appearing in one frame. |
| ✔️ `CorpseDespawnSeconds` | 3 | 3 | Long enough to see what you killed, short enough that a swarm wave does not pile up on a phone. |
| ✔️ `StuckMoveStuds` | 2 | 2 | Below this in the stuck window = not making progress. Vertical rooms make this necessary. |
| ✔️ `FallDepth` | 12 | 12 | This far below the room floor = fallen. This is the recover-Y from `stage1-waves-v1.md` §1.1; normal platform hops must stay well inside it. |
| ⚠️ `LoseDelaySeconds` | 3 | 3, **display only** | Scope, not value: **the loss is decided the instant no player is living.** These 3 seconds are the pause before the retry screen, never part of deciding. |
| ✔️ `WinReturnSeconds` | 10 | 10 | Time to see you won before the lobby. |
| ✔️ `ReadyKey` | `Y` | `Y` | Matches the build; the docs were corrected to Y. |
| ✔️ `AI.TickSeconds` | 0.2 | 0.2 | Five decisions a second is plenty for these behaviours and cheap at 24 creatures. QUINN measures it on the phone simulator. |
| ✔️ `AI.PathRecomputeSeconds` | 1 | 1 | Creatures do not need to re-path faster than a player changes direction. |
| ✔️ `FlyerDiveTriggerRange` | 12 | 12 | Dives when you are roughly under it, which is what makes the dive dodgeable. |
| ⚠️ `JumpHeight` | 7.2 | 7.2, **check in the greybox** | Roblox's default, and fine as a number — but it decides whether creatures can reach the platforms. If a platform is under 7.2 studs, a swarm follows the archer up and her high ground stops existing. That is a greybox check, not a number change. |

---

## 5. v1.1 — four fields found after the first pass

Three live in `src/shared/Creatures/init.luau` and apply to **every** creature rather than per slot; one is in `CharacterSelectConfig.luau`.

| Field | Current | Proposed | Why |
|---|---|---|---|
| ✔️ `MELEE_RECOVERY` | 0.4 | 0.4, **with a ceiling of 0.55** | This is the punish window: a creature that commits is open for 0.4 s afterwards, which is what makes stepping in after its miss a real play. **The ceiling is arithmetic, not taste:** `AttackInterval` must stay ≥ windup + 0.1 + recovery, or a creature begins its next attack while still recovering. The tightest slots are W1 and the W5 halves at 0.25 + 0.1 + 0.4 = 0.75 against a 0.9 s interval, so anything above about 0.55 breaks them. |
| ⚠️ `CHARGE_KNOCKDOWN` | 1 | 1, **plus knockdown immunity of 2 s** | The 1 s is right; the count is the problem. W3 arrives 5 to 11 at a time, so several chargers can keep one player on the floor continuously, and chain-knockdown is the most unfair-feeling thing a game like this can do. The fix has a precedent already in the docs — grab immunity for ~3 s after release — so: **a player who gets up cannot be knocked down again for 2 s.** QUINN measures it with a full 4-player W3 wave. |
| ✔️ `GRAB_BREAK_DAMAGE` | 15 | 15 | Well chosen, and the arithmetic holds across all five roles: tank or warrior frees a friend in 2 hits, the assassin in 3 stabs, and every role manages it well inside W7's 3 s hold. Freeing a teammate costs a real moment without ever being slow. |
| ✔️ `PadCountdownSeconds` | 5 | 5 | Long enough that a second player walking onto the pad is not left behind, short enough to live with across dozens of test runs. It starts when **anyone** stands on the pad, so this is also the window a late player has to get on. |

**One naming note, not a value:** `MELEE_RECOVERY` is used as the recovery for every creature attack — including the spitter's shot and the flyer's dive — and as the grabber's `ReleaseRecovery`. The name says melee but the behaviour is universal, so either rename it `CREATURE_RECOVERY` or give the ranged roles their own value later. Nothing is wrong today; it just reads narrower than it is.

---

## Self-check (DANA)

1. **Does this answer what was asked?** Yes: every `BOB PLACEHOLDER` field in the four configs, with current value, proposed value and a one-line reason, ready to copy. The gameplay-critical ones are marked 🔒.
2. **What is missing?** (a) **No number here has been played.** Every reason is design logic, not measurement — the 🔒 marks are precisely where that is not good enough. (b) The archer, mage and assassin have no config yet, so their fields will need the same pass. (c) I did not touch anything marked "doc": those are the kit tables Orel is still deciding on.
3. **Is this already covered, and what is the risk?** The values existed as BOB's guesses; what was missing was a reason for each, which is what makes them safe to change later. **Risks:** (a) **Most of this doc says "keep".** That is the honest result — BOB's guesses were sound — but it means the real value here is the four changes and the three scope corrections, not the length. (b) `MELEE_WINDUP` at 0.45 slows every melee creature slightly and could make early waves too easy; it is marked for measurement rather than asserted. (c) The W6 stagger fix is the one thing in here that silently breaks a feature if it is skipped, which is why it is §0 and not buried in the table. **It is also the only item that needs a code change and not a value change,** since stagger and knockdown currently share one flag — so it cannot be done by copying a column, and that is said in §0 rather than left for BOB to discover.

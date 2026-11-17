# Animation list v1 — what every move needs

**What this is:** the animation each move needs, its length, its key timing, and whether it loops. For ARI (who makes them) and BOB (who plays them at the right moment).
**Motion and timing only.** No looks, no silhouettes, no colours — those are NOVA's and ARI's.
**The timing contract, and it overrides everything else in this doc:** the **config in the code is the source of truth**, not this page and not the kit docs. Clips are timed **to the config**, through markers. Where a number below disagrees with the config, the config wins and this page is wrong.

- The tank's numbers in §3 are the real values from `src/shared/Config/TankKitConfig.luau`.
- The other four roles say **"time to config"** instead of carrying frame numbers that would go stale. **All five configs now exist** — `WarriorKitConfig`, `ArcherKitConfig`, `MageKitConfig` and `AssassinKitConfig` beside `TankKitConfig` — so every clip below can be timed today; the generic action timings live in `src/shared/Config/CombatConfig.luau`.
- **`Active` is 0.1 s — 3 frames — for every attack in the code.** The hit is a moment, not a swing. Length and weight come from the windup and the recovery around it.

Frames are at **30 fps**. 0.5 s = 15 frames. Where a value does not land on a whole frame, the seconds are authoritative.

---

## 1. Rules that apply to everything

1. **No root motion.** The server moves every character and creature (dash, lunge, pull, throw, charge, dive). An animation that travels in its own right will fight the server and desync. Animations rotate and pose; the server translates.
2. **Three parts to every attack: windup → active → recovery, and the config decides all three.** `Active` is 0.1 s (3 frames) everywhere in the code, so a clip's character lives in its windup and recovery. Never time a clip from this page alone: open the config.
3. **Mark the hit frame, do not count it.** Each attack carries a keyframe marker (`Hit`, and `Release` for a charge, `Land` for a jump). BOB listens for the marker instead of hard-coding a frame. This is what makes rule 2 survivable: every number in the config is still a placeholder, so clips will be re-timed more than once, and a marker turns that into a re-time instead of a code change.
4. **A hold is its own loop.** Charge-hold and guard-hold last as long as the player holds the button, so each is a short seamless loop between an "in" and an "out" clip. Never one long clip.
5. **Keep lengths at or just under the config number.** An animation slightly shorter than its window can be held on the last frame; one slightly longer gets cut mid-motion and reads as a glitch.
6. **Hit-react never interrupts a committed move.** Per the kit docs, charged attacks and specials cannot be cancelled. The react plays on the upper body only, or not at all, during those.
7. **Every character needs the same base set** (§2). Only the moves differ.

---

## 2. The base set — all five roles and every creature

**No config governs these**, because none of them is an attack with a hit window. The frames below are a starting point and ARI's call; only `Land` has a hard constraint, since a landing must stay inside the 3 s airborne flag the anti-cheat uses.

| Animation | Frames | Timing | Loops |
|---|---|---|---|
| Idle | 60 | — | **yes** |
| Walk | 30 at speed 1.0 | scale by the role's speed: tank 0.85 → 35, assassin 1.15 → 26 | **yes** |
| Run | 24 at speed 1.0, same scaling | — | **yes** |
| Jump (up) | 12 | leaves the ground on frame 1 | no |
| Fall | 20 | — | **yes** |
| Land | 10 | `Land` marker on frame 1; must stay under the 3 s airborne flag | no |
| Hit react | 9 | upper body; blends over whatever is playing | no |
| Downed (fall) | 20 | plays once when health hits 0 with an ally able to revive | no |
| Downed (hold) | 40 | the whole bleedout, up to 20 s | **yes** |
| Get up (revive) | 20 | must finish inside the ally's 3 s revive | no |
| Death | 30 | last frame holds; the body fades per `CorpseDespawnSeconds` | no |

**Note on Downed:** two clips, not one. The fall is a one-off, the hold loops for up to 20 s, and the get-up is triggered by the server at revive or at wave end (`stage1-waves-v1.md` §3.1).

---

## 3. The tank — the minimum set for the first playable

**This is the only role that must be complete for the first playable.** ARI already has the free rig and the jump trial, so the base set is partly done.

**Every number here is read from `src/shared/Config/TankKitConfig.luau`,** not from the doc. Windup/active/recovery are given in seconds (authoritative) and frames.

⭐ = **the value BOB has built as the default.** The other row is the alternative Orel has not picked yet.

| Animation | Windup / active / recovery | Frames | Total | Loops |
|---|---|---|---|---|
| Combo `TwoHeavy`, hit 1 | 0.35 / 0.1 / 0.35 | 11 / 3 / 11 | 24 | no |
| Combo `TwoHeavy`, hit 2 | 0.45 / 0.1 / 0.6 | 14 / 3 / 18 | 35 | no |
| ⭐ Combo `ThreeAlternating`, hit 1 | 0.2 / 0.1 / 0.2 | 6 / 3 / 6 | 15 | no |
| ⭐ Combo `ThreeAlternating`, hit 2 | 0.2 / 0.1 / 0.2 | 6 / 3 / 6 | 15 | no |
| ⭐ Combo `ThreeAlternating`, hit 3 (knocks down 1 s) | 0.35 / 0.1 / 0.5 | 11 / 3 / 15 | 29 | no |
| Earthbreaker, charge in | — | 8 | 8 | no |
| **Earthbreaker, charge hold** | hold is `ChargeSeconds` 1.2 s minimum | 20 per loop | ≥36 held | **yes** |
| ⭐ Earthbreaker `InPlace`, release | 0.15 / 0.1 / 0.6 | 5 / 3 / 18 | 26 | no |
| Earthbreaker `Leap`, release | same, plus server movement up to 15 studs; `Land` before the active | 5 / 3 / 18 | 26 | no |
| ⭐ Guard `X`, in | raise 0.15 s | 5 | 5 | no |
| Guard `Wall`, in | raise 0.3 s | 9 | 9 | no |
| **Guard, hold** | — | 40 per loop | held | **yes** |
| Guard, parry | window 0.3 s; stun 1 s; knockback 6 studs over 0.2 s | 9 | 9 | no |
| Guard, out | — | 4 | 4 | no |
| Hook, throw | 0.3 / 0.1 / 0.3 | 9 / 3 / 9 | 21 | no |
| ⭐ Hook `PullEnemy`, pull | server drags the target on a clamped path | 9 | 9 | no |
| Hook `PullSelf`, self-pull | server moves the tank; `Land` marker | 9 | 9 | no |
| **Hook, carry (lifted)** | `HoldSeconds` 2 s; target sits 3 studs up, 3 studs in front | 20 per loop | ≤60 held | **yes** |
| Hook, throw release | 0.1 / — / 0.4 | 3 / — / 12 | 15 | no |

**Minimum for the first playable:** the base set (§2), plus every ⭐ row. That is the built default kit, so it is the set that can be animated today without guessing.

**Do not animate yet:** `TwoHeavy`, `Leap`, `Wall` and `PullSelf`. Each exists only if Orel picks it, and he has not. **The ⭐ rows are our recommendations that BOB wired as switches — they are not Orel's answers** (see `questions-for-orel-2026-11-16.md`). If he picks differently, the ⭐ moves, and animating both sides now wastes roughly half the work.

---

## 4. The other four roles — after the tank

**All four configs are now built** (`WarriorKitConfig`, `ArcherKitConfig`, `MageKitConfig`, `AssassinKitConfig`), so "time to config" is an instruction ARI can follow today rather than a wait. This section lists **which clips exist and how they move**; the lengths stay off the page on purpose — the frame counts in its first version were derived from the design doc, did not match the code, and are gone rather than corrected.

**The fields to read, per role:** `Combo.Windup` and `Combo.Recovery` (one value per step, where the config lists them per hit), then `ChargeSeconds`, `Windup` and `Recovery` on the charged and special moves. `Active` is 0.1 s everywhere.

**All of this can wait** until its role is built.

### Warrior (`warrior-kit-v1.md`)

| Animation | Length | Motion and timing | Loops |
|---|---|---|---|
| Combo hit 1 (diagonal) | time to config | `Hit` marker; active 0.1 s | no |
| Combo hit 2 (reverse side) | time to config | `Hit` marker | no |
| Combo hit 3 (overhead) | time to config | the chain's **final** hit staggers | no |
| Combo hit 4 *(only if Orel picks 4 hits)* | time to config | step-in thrust; becomes the final hit | no |
| Spin *(2A)*: charge in / **hold** / release | time to config | hold loops until release | hold **yes** |
| Overhead *(2B)*: charge in / **hold** / release | time to config (`Charged.ChargeSeconds`) | **same three-clip shape as the spin** — **the sword** (Stormrend, held in both hands) raised above the head for as long as the player holds, then the release. Not one long clip | hold **yes** |
| Lunge *(3A)* | time to config | server moves 14 studs; passes through one target | no |
| Launcher *(3B)* | time to config | `Hit` lifts the target 1.2 s | no |
| Guard in / **hold** / parry / out | time to config | generic parry window is 0.2 s; the tank's own 0.3 s is its exception | hold **yes** |

### Archer (`archer-kit-v1.md`)

| Animation | Length | Motion and timing | Loops |
|---|---|---|---|
| Shot (standing) | time to config | `Release` marker spawns the arrow; the server owns the flight | no |
| Shot (fast third) | time to config | the third shot of the rhythm is the quick one | no |
| Shot (moving) *(1B)* | time to config | blends over walk; speed drops while shooting | no |
| Charge in / **hold** / release | time to config | `Release` spawns the piercing arrow | hold **yes** |
| Net throw *(2A)* | time to config | `Release` marker; a netted flyer is pulled to the floor | no |
| Arrow rain *(2B)* | time to config | aims up; the pulses are server-side, not animated | no |
| Backflip escape | time to config | server moves her back; no root motion | no |

### Mage (`mage-kit-v1.md`)

| Animation | Length | Motion and timing | Loops |
|---|---|---|---|
| Bolt *(1A)* | time to config | `Release` spawns the bolt; same projectile rules as the arrow | no |
| Staff pulse *(1B)* | time to config | `Hit` marker; instant cone, no projectile | no |
| Charge in / **hold** / release (wall) | time to config | `Release` plants the wall; the staff goes into the ground | hold **yes** |
| Cold | time to config | `Hit` marker is the area query | no |
| Blink out / in | time to config | two clips; the server teleports between them | no |
| **Collapse: charge in / hold / release** *(the signature, `mage-signature-v1.md`)* | **2 s hold** (`Collapse.ChargeSeconds`) | three clips like every hold: into the pose, a **loop while the sphere builds**, then the release. She is at 30% speed during the hold, so the loop must read while walking | hold **yes** |
| **Collapse cancel** | under 0.3 s | a short drop out of the pose. It fires on an early release, a blink, going Downed or the wave ending — **a cancel that looks like a cast will be read as a bug** | no |

### Assassin (`assassin-kit-v1.md`)

| Animation | Length | Motion and timing | Loops |
|---|---|---|---|
| Stab 1–4 | time to config | the fastest rhythm of any role; a `Hit` marker in each | no |
| Stab 4, latch-around *(1B)* | time to config | server moves him behind the target | no |
| Charge in / **hold** / release (backstab) | time to config | the server checks the angle at the `Hit` marker | hold **yes** |
| Smoke | time to config | the `Hit` marker is when creatures drop their target | no |
| Dash | time to config | server moves him; frequent, it is his only defence | no |
| Dash, ledge latch *(3B)* | time to config | server lifts him to the ledge; `Land` marker | no |

---

## 5. The ten creature slots

Slot ids only — **NOVA owns the names, the looks and the silhouettes.** Behaviour and timing from `stage1-waves-v1.md`. Every creature also needs the base set (§2), minus jump unless noted.

**Timings live in `src/shared/Config/WaveConfig.luau`,** per slot. The fields to read are `AttackWindup` (the telegraph before the hit), `AttackInterval` (the cycle), and where they exist `ChargeTelegraphSeconds`, `DiveCooldown`, `PostDiveLowSeconds` and `HoldSeconds`. Time every clip to those; the two called out below are the ones where the timing *is* the gameplay.

| Slot | Role | Clips needed | Timing | Loops |
|---|---|---|---|---|
| W1 | swarm biter | bite | time to `AttackWindup` / `AttackInterval` | — |
| W2 | ranged spitter | spit | `Release` marker spawns the projectile | — |
| W3 | charger | **telegraph**, charge run, impact | **`ChargeTelegraphSeconds` = 0.8 s.** The telegraph is the entire tell and **must read in a dark, foggy room**; the run loops while the server moves it | run **yes** |
| W4 | flyer | hover, dive, climb | **`PostDiveLowSeconds` = 1.5 s, `HoverHeight` = 10.** The low phase is what lets a melee-only party clear wave 4 — **do not shorten it for looks**, and the hover must stay within the tank's 12-stud hook range | hover **yes** |
| W5 | splitter | strike, and a death that splits | the death is its own clip; halves spawn on its last frame | — |
| W6 | armoured | slow swing, plus an **armour-break react** | the break react is a one-off, played when a charged hit lands | — |
| W7 | grabber | reach, **hold**, release | the hold loops for `HoldSeconds` | hold **yes** |
| W8 | buffer | weak swipe, plus an **aura idle** | the aura idle replaces the normal idle while it shields others | aura **yes** |
| W9 | elite | heavy swing, **guard hold**, parry | it guards and parries like a player, so it needs the same three-clip guard set | guard **yes** |
| W10 | boss or final wave | depends on Orel's answer | **not yet specified** — question 1 in `stage1-waves-v1.md` | — |

**Minimum for the first playable:** W1, and whichever creature BOB builds first. **Can wait:** everything else, and all of W10 until the boss question is answered.

---

## 6. Order of work

1. **Tank base set** (§2) — partly done from ARI's rig and jump trial.
2. **Tank moves** (§3), only the options Orel picks.
3. **W1** (§5) — the first creature in the first wave.
4. The remaining creatures, in wave order, as BOB builds them.
5. The other four roles (§4), each when its role is built.

**Do not animate both halves of an open A/B choice.** Four of the tank's clips and seven across the other roles exist only under one answer. The question bundle (`questions-for-orel-2026-11-16.md`) lists what is still open; tank question 1 and question 3 are the two that change this list most.

---

## Self-check (DANA)

1. **Does this answer what was asked?** Yes: every move of all five roles and all ten creature slots, loop flags, and a marked minimum set for the tank. No looks anywhere. **Corrected after QA:** the first version's frame counts were derived from the design docs and disagreed with the built code. The contract is now explicit — **the config is the source of truth** — the tank's table is read from `TankKitConfig`, the creature timings point at `WaveConfig` fields, and the four roles with no config yet say "time to config" instead of carrying numbers that would be wrong.
2. **What is missing?** (a) **Facial and hair motion are not here** — they are not timing, and they belong with NOVA's concepts. (b) No transition blends are specified (idle↔walk, land↔run); they are a one-line engine setting rather than animations, so BOB sets them. (c) W10 is unspecified because the boss question is unanswered. (d) Phone performance: twelve W1 creatures playing a 4-clip set at once has not been measured, and that is QUINN's, not ARI's.
3. **Does it already exist, and what is the risk?** ARI has the free rig and the jump trial, which covers part of §2 for the tank. **Risks:** (a) **the real risk is animating something Orel then changes.** Eleven clips across the five roles exist only under one answer to an open question, which is why §6 ends with "do not animate both halves". (b) If a kit number changes after an animation is made, the clip is wrong — rule 3 (markers instead of counted frames) is what keeps that a re-time rather than a code change. (c) The W3 telegraph and the W4 dive window are the two clips where timing *is* the gameplay; if either reads badly in a dark, foggy room, the fight feels unfair, and both are listed as such.

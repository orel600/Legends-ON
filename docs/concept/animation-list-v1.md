# Animation list v1 — what every move needs

**What this is:** the animation each move needs, its length, its key timing, and whether it loops. For ARI (who makes them) and BOB (who plays them at the right moment).
**Motion and timing only.** No looks, no silhouettes, no colours — those are NOVA's and ARI's.
**All timings come from the kit docs.** Where a kit still has an open A/B choice, both are listed. If Orel's answer changes a number, the animation needs re-timing, so §1's rules exist to make that cheap.

Frames are at **30 fps**. 0.5 s = 15 frames.

---

## 1. Rules that apply to everything

1. **No root motion.** The server moves every character and creature (dash, lunge, pull, throw, charge, dive). An animation that travels in its own right will fight the server and desync. Animations rotate and pose; the server translates.
2. **Three parts to every attack: windup → active → recovery.** The numbers in the kit docs are the contract. The **active** part is where the hit lands, and it is the part BOB reads.
3. **Mark the hit frame, do not count it.** Each attack carries a keyframe marker (`Hit`, and `Release` for a charge, `Land` for a jump). BOB listens for the marker instead of hard-coding a frame, so a re-timed animation does not need a code change.
4. **A hold is its own loop.** Charge-hold and guard-hold last as long as the player holds the button, so each is a short seamless loop between an "in" and an "out" clip. Never one long clip.
5. **Keep lengths at or just under the config number.** An animation slightly shorter than its window can be held on the last frame; one slightly longer gets cut mid-motion and reads as a glitch.
6. **Hit-react never interrupts a committed move.** Per the kit docs, charged attacks and specials cannot be cancelled. The react plays on the upper body only, or not at all, during those.
7. **Every character needs the same base set** (§2). Only the moves differ.

---

## 2. The base set — all five roles and every creature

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

Numbers from `tank-kit-v1.md`.

| Animation | Frames | Windup / active / recovery | Loops |
|---|---|---|---|
| Combo A, hit 1 *(if Orel picks A: 2 heavy hits)* | 20 | 8 / 4 / 8 | no |
| Combo A, hit 2 | 27 | 10 / 5 / 12 | no |
| Combo B, hit 1 *(if Orel picks B: 3 alternating)* | 15 | 6 / 3 / 6 | no |
| Combo B, hit 2 | 15 | 6 / 3 / 6 | no |
| Combo B, hit 3 (both rods, knocks down) | 24 | 9 / 5 / 10 | no |
| Charge, in | 12 | raises both rods overhead | no |
| **Charge, hold** | 20 | **loops** until release; minimum total charge is 1.2 s = 36 frames | **yes** |
| Charge, release (ground slam) | 24 | `Release` + `Hit` on frame 4 / active 6 / recovery 18 = 0.6 s | no |
| Charge, leap *(only if Orel picks 2B)* | 30 | server moves up to 15 studs; `Land` marker, then the slam's active | no |
| Guard, in | 5 | 0.15 s for option A (X); option B (wall) is 9 frames | no |
| **Guard, hold** | 40 | **loops** while held | **yes** |
| Guard, parry | 9 | 0.3 s window; chain whips forward, attacker stunned 1 s | no |
| Guard, out | 4 | — | no |
| Hook, throw | 10 | resolves at active start; the flying chain is visual only | no |
| Hook, pull *(4A)* | 15 | server drags the target along a clamped path | no |
| **Hook, carry (lifted)** | 20 | **loops** up to 2 s = 60 frames | **yes** |
| Hook, throw release | 12 | `Hit` for the landing impact | no |
| Hook, self-pull *(4B)* | 18 | server moves the tank; `Land` marker | no |

**Minimum for the first playable:** the base set (§2) plus combo (whichever option wins), charge in/hold/release, guard in/hold/parry/out, and the hook. **Can wait:** the leap variant and the self-pull variant, since each only exists if Orel picks that option — do not animate both.

---

## 4. The other four roles — after the tank

Numbers from each kit doc. **All of this can wait** until its role is built.

### Warrior (`warrior-kit-v1.md`)

| Animation | Frames | Windup / active / recovery | Loops |
|---|---|---|---|
| Combo hit 1 (diagonal) | 18 | 7 / 4 / 7 | no |
| Combo hit 2 (reverse) | 18 | 7 / 4 / 7 | no |
| Combo hit 3 (overhead, staggers) | 24 | 9 / 5 / 10 | no |
| Combo hit 4 *(only if Orel picks 4 hits)* | 20 | 8 / 4 / 8 | no |
| Charge in / hold / release — spin *(2A)* | 10 / 20 loop / 24 | min charge 0.8 s = 24; recovery 0.5 s = 15 | hold **yes** |
| Charge release — overhead *(2B)* | 30 | min charge 1.0 s = 30; recovery 0.7 s = 21 | no |
| Lunge *(3A)* | 20 | server moves 14 studs; passes through one target | no |
| Launcher *(3B)* | 22 | `Hit` lifts the target for 1.2 s | no |
| Guard in / hold / parry / out | 5 / 40 loop / 6 / 4 | parry window 0.2 s = 6 frames | hold **yes** |

### Archer (`archer-kit-v1.md`)

| Animation | Frames | Timing | Loops |
|---|---|---|---|
| Shot (standing) | 13 | fits the 0.45 s rhythm; `Release` spawns the arrow | no |
| Shot (fast third) | 9 | the 0.3 s third shot | no |
| Shot (moving) *(1B)* | 15 | blends over walk; speed drops to 0.8 | no |
| Charge in / hold / release | 12 / 20 loop / 15 | min charge 1.0 s = 30; `Release` spawns the piercing arrow | hold **yes** |
| Net throw *(2A)* | 18 | `Release` at frame 8 | no |
| Arrow rain *(2B)* | 20 | aims up; the 3 pulses are server-side, not animated | no |
| Backflip escape | 15 | server moves 12 studs back | no |

### Mage (`mage-kit-v1.md`)

| Animation | Frames | Timing | Loops |
|---|---|---|---|
| Bolt *(1A)* | 15 | 0.5 s rhythm; `Release` spawns the bolt | no |
| Staff pulse *(1B)* | 15 | `Hit` at frame 6; instant cone | no |
| Charge in / hold / release (wall) | 12 / 20 loop / 18 | min charge 1.0 s = 30; `Release` plants the wall | hold **yes** |
| Cold | 24 | `Hit` at frame 10, the area query | no |
| Blink out / in | 8 / 8 | server teleports between them | no |

### Assassin (`assassin-kit-v1.md`)

| Animation | Frames | Timing | Loops |
|---|---|---|---|
| Stab 1–4 | 8 each | 0.25 s rhythm; `Hit` at frame 3 | no |
| Stab 4, latch-around *(1B)* | 18 | server moves him behind the target | no |
| Charge in / hold / release (backstab) | 8 / 20 loop / 15 | min charge 0.6 s = 18; recovery 0.5 s | hold **yes** |
| Smoke | 15 | `Hit` at frame 6 | no |
| Dash | 10 | server moves 10 studs | no |
| Dash, ledge latch *(3B)* | 18 | server lifts up to 8 studs; `Land` marker | no |

---

## 5. The ten creature slots

Slot ids only — **NOVA owns the names, the looks and the silhouettes.** Behaviour and timing from `stage1-waves-v1.md`. Every creature also needs the base set (§2), minus jump unless noted.

| Slot | Role | Attack animation | Frames | Timing | Extra |
|---|---|---|---|---|---|
| W1 | swarm biter | bite | 18 | 6 / 3 / 9, on a 0.9 s cycle | — |
| W2 | ranged spitter | spit | 24 | windup 10, `Release` at 11, recovery 13, on a 2 s cycle | — |
| W3 | charger | **telegraph**, then charge | 30 + 20 loop + 18 | telegraph is the whole tell and **must be visible in fog**; the charge run loops while the server moves it | charge run **yes** |
| W4 | flyer | hover, dive, climb | 40 loop / 20 / 20 | dive `Hit` on impact; **stays low 1.5 s = 45 frames**, which is the window melee roles need | hover **yes** |
| W5 | splitter | strike, and a death that splits | 20 / 24 | the death is its own clip; the halves spawn on its last frame | — |
| W6 | armoured | slow swing, plus an **armour-break react** | 36 / 15 | 14 / 6 / 16; the break react is a separate one-off when a charged hit lands | — |
| W7 | grabber | reach, hold, release | 20 / 30 loop / 15 | the hold loops up to 3 s = 90 frames | hold **yes** |
| W8 | buffer | weak swipe, plus an **aura idle** | 18 / 60 | the aura idle replaces the normal idle while it is shielding others | aura **yes** |
| W9 | elite | heavy swing, **guard hold**, **parry** | 36 / 40 loop / 12 | it guards and parries like a player, so it needs the same three-clip guard set | guard **yes** |
| W10 | boss or final wave | depends on Orel's answer | — | **not yet specified** — question 1 in `stage1-waves-v1.md` | — |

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

1. **Does this answer what was asked?** Yes: every move of all five roles and all ten creature slots, with frame lengths at 30 fps, windup/active/recovery tied to the kit numbers, loop flags, and a marked minimum set for the tank. No looks anywhere.
2. **What is missing?** (a) **Facial and hair motion are not here** — they are not timing, and they belong with NOVA's concepts. (b) No transition blends are specified (idle↔walk, land↔run); they are a one-line engine setting rather than animations, so BOB sets them. (c) W10 is unspecified because the boss question is unanswered. (d) Phone performance: twelve W1 creatures playing a 4-clip set at once has not been measured, and that is QUINN's, not ARI's.
3. **Does it already exist, and what is the risk?** ARI has the free rig and the jump trial, which covers part of §2 for the tank. **Risks:** (a) **the real risk is animating something Orel then changes.** Eleven clips across the five roles exist only under one answer to an open question, which is why §6 ends with "do not animate both halves". (b) If a kit number changes after an animation is made, the clip is wrong — rule 3 (markers instead of counted frames) is what keeps that a re-time rather than a code change. (c) The W3 telegraph and the W4 dive window are the two clips where timing *is* the gameplay; if either reads badly in a dark, foggy room, the fight feels unfair, and both are listed as such.

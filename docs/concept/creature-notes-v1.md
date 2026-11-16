# Creature notes v1 — tells, hit boxes and animation per slot

**For BOB and ARI.** One entry per W-slot: what telegraphs the attack, what the hit box should be now that the models are not cubes, whether `BodySize` needs changing, and the minimum animation set.

**What this is written from:** the ten type descriptors (small nuisance, horned charger, armoured quadruped, flying siren, quill runner, jaw jumper, serpent, floating core, root long-arms, plated brute), the behaviour in `stage1-waves-v1.md`, and the current values in `WaveConfig.luau`. **NOVA's concept images are not in the repo and I have not seen them.** Where a note disagrees with the actual model, the model wins and this page is wrong — tell MAX and I will correct it.

**Slot mapping** is the proposal in `stage1-waves-v1.md` §1.3. If NOVA swapped any pair, the notes swap with them.

---

## Two rules that apply to all ten

1. **The hit box follows the body, not the silhouette.** Wings, quills, horns, tails and reaching arms are visual. If the collision and damage box covers the wingspan or the quills, players get hit by something that looked like a clear miss, and that is the complaint we are most likely to hear first.
2. **`AttackRange` is measured centre-to-centre, which breaks on long creatures.** For the serpent and the root it must be measured **from the attacking part** (head, arm tip), or a long body either reaches absurdly far or cannot reach at all. This matters for W2 and W7 specifically.

**Every current `BodySize` is a near-cube** — they are greybox placeholders. The real models are not cubes, so every slot below needs a pass. The sizes proposed here keep the *hittable* volume roughly as it is, so the balance QUINN already measured does not move.

---

## Per slot

| Slot | Type | Attack tell | Hit box / `BodySize` | Minimum animation |
|---|---|---|---|---|
| **W1** | small nuisance | Gathers and crouches before the bite. Its windup is 0.25 s, the shortest in the game, so the tell has to be a whole-body dip rather than a detail — nobody reads a detail on a creature this small at 15 at once | Keep `1.6 × 1.6 × 2.4`. **Do not widen it:** at 15 alive, overlapping boxes make an area attack feel like it missed things it visually hit | idle, run, bite, hit react, death |
| **W2** | serpent | **The head rears back and the mouth opens.** The body stays coiled, so the tell is entirely in the head | **Change: `1.6 × 1.6 × 6`** (long, low, narrow) instead of `2 × 2.4 × 2`. And per rule 2, **spawn the spit from the head and measure the 40-stud range from the head**, not the body centre | coiled idle (loop), rear-and-spit, hit react, death (collapses along its length) |
| **W3** | horned charger | **The horns lower** and the front feet scrape. This is the 0.8 s telegraph, the single most important tell in stage 1 — it must read in a dark, foggy room | Keep `2.4 × 2.4 × 3.2`. **The charge impact box sits at the horns, not the centre, and must not extend behind it** — being behind a charger has to be safe, or dodging stops working | telegraph (horns lower), charge run (loop), impact, turn-around, hit react, death |
| **W4** | flying siren | **The wings fold** before the dive, then spread again to climb | Keep the body at `2.6 × 1 × 2` but **the box is the body, not the wingspan** (rule 1). **The low phase must bring it within reach:** creature melee uses a 5-stud hit height, so during `PostDiveLowSeconds` its body needs to sit at **≤ 4 studs** above the ground, or the 1.5 s window that lets a melee-only party clear wave 4 does not actually connect | hover (loop), wings-fold dive, low phase (loop, 1.5 s), climb, hit react, death (falls) |
| **W5** | quill runner | Quills rise along the back, then it lunges | Keep `2.6³` and the halves at `1.6³`. **Spawn the two halves offset about 1.3 studs to each side,** not both at the parent's centre, or they begin inside one another and shove each other apart | run, quill-raise strike, death-and-split (its own clip), hit react. The halves reuse W1's set |
| **W6** | armoured quadruped | Plants its feet and the plates flare before a slow swing (0.45 s) | Keep `3.4³`. **Also needs a stagger that keeps it standing:** per `tuning-v1.md` §0 it can be staggered but never knocked down, so the stagger is a stumble, not a fall | idle, slow walk, swing, **stumble (stagger)**, **plate-break react** (when a charged hit lands), hit react, death |
| **W7** | root long-arms | **The arms spread and reach** before the grab. The reach *is* the tell, and it is the only warning — 0.5 s, longer than a normal melee tell for that reason | **Change: `2.4 × 5 × 2.4`** (tall) instead of `2.4 × 3 × 2.4`, and **the box starts at ground level** so a low area attack still catches it. Per rule 2, the 4.5-stud reach is **arm length**, so the arms must visibly extend that far or the grab looks like it came from nothing | sway idle (loop), arms reach and grab, **hold (loop, up to 3 s)**, release, hit react, death |
| **W8** | floating core | The core brightens before its weak swipe. More important: **the shield link to each creature it protects must be visible at all times** — without it a player cannot tell why their damage is low | Keep `2.4 × 3.2 × 2.4`. It has no `HoverHeight` today, which is correct: **if the model floats, give it a small offset of 2–3 studs and no more,** so it stays inside the 5-stud melee height. It must never float out of melee reach like W4 | float idle (loop), **aura idle (loop)** replacing the normal idle while shielding, swipe, hit react, death (core goes dark and drops) |
| **W9** | jaw jumper | **The jaw opens** before the heavy swing (0.6 s). It also guards and parries like a player, so it needs a **guard pose that clearly faces one direction** — its guard is a 120° frontal arc, and "get behind it" is unreadable if the pose looks symmetrical | Keep `3.6 × 4.6 × 3`. **The leap-in landing needs its own impact box**, separate from the swing | idle, walk, leap-in and land, heavy swing (jaw opens), **guard hold (loop)**, parry, hit react, death |
| **W10** | plated brute | Winds up with the whole body, because at this size a limb tell is invisible from the range you fight it at | Keep `6 × 8 × 5` and `CanBeGrabbed = false` as set. **No further tuning until Orel answers whether W10 is a boss at all** (`stage1-waves-v1.md` question 1) | not yet specified — blocked on that answer |

---

## What changes in the config

Three `BodySize` values, and nothing else:

| Slot | From | To | Why |
|---|---|---|---|
| W2 | `2 × 2.4 × 2` | `1.6 × 1.6 × 6` | A serpent is long and low, not a cube |
| W7 | `2.4 × 3 × 2.4` | `2.4 × 5 × 2.4` | A root creature is tall |
| W4 | — | add a low-phase height of ≤ 4 studs | So the dive window is actually reachable by melee |

W2's and W7's changes both depend on rule 2 being implemented first (range measured from the attacking part), or the longer bodies will reach further than intended.

---

## Self-check (DANA)

1. **Does this answer what was asked?** Yes: a tell, hit-box notes, a `BodySize` verdict and a minimum animation list for each of the ten slots, short, in English.
2. **What is missing?** (a) **I have not seen NOVA's images** — they are not in the repo — so every note is derived from the type descriptors and the behaviour, and is stated as correctable. The three most likely to be wrong are the ones where I guessed at proportion: W2's length, W7's height, and whether W8's model floats at all. (b) No colours, materials or silhouettes: NOVA's and ARI's. (c) W10 is deliberately untouched.
3. **Is this already covered, and what is the risk?** `animation-list-v1.md` has the clip list and timing; this adds *what telegraphs what* and the hit-box consequences of real models, which nothing covered. **Risks:** (a) **the W4 low-phase height is the one number here that silently breaks a feature** — if the dive window sits above 4 studs, melee swings pass under it and the wave-4 gap re-opens exactly as it was before `PostDiveLowSeconds` existed. (b) Rule 1 is easy to skip, and skipping it produces "I was hit by its wings" complaints that read as lag rather than as a hit box. (c) Changing W2 and W7 without rule 2 makes them reach further than the numbers QUINN measured.

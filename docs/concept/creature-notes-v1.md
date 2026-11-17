# Creature notes v1 — tells, hit boxes and animation per slot

**For BOB and ARI.** One entry per W-slot: what telegraphs the attack, what the hit box should be now that the models are not cubes, whether `BodySize` needs changing, and the minimum animation set.

**Size comes from the proof sheets, not from this page.** `art/creatures/renders/*_proof.png` carry each model's measured silhouette, and that measurement is the source of truth — the same contract the animation list has with the config. Everything here is built on QUINN's measurements of those sheets.

**This replaces two earlier rounds of guesswork.** Sizes were first written from a one-word type name, then from a sentence of description, and both were wrong for most slots. They are now measured.

**Slot mapping** is the proposal in `stage1-waves-v1.md` §1.3. If NOVA swapped any pair, the notes swap with them.

---

## Two rules that apply to all ten

1. **The hit box follows the body, not the silhouette.** Wings, quills, horns, tails and reaching arms are visual. If the collision and damage box covers the wingspan or the quills, players get hit by something that looked like a clear miss, and that is the complaint we are most likely to hear first. **This needs two numbers per slot, which is why every row below gives both:** `BodySize` is what gets hit, and `VisualSize` (to be added to `ModelSwapConfig`) is what the model is fitted to. The siren is the clearest case — 2.6 studs of that width is wing.
2. **`AttackRange` is measured centre-to-centre, which breaks on long creatures.** For the serpent and the root it must be measured **from the attacking part** (head, arm tip), or a long body either reaches absurdly far or cannot reach at all. This matters for W2 and W7 specifically.

All sizes below are **width × height × length**, matching the proof sheets.

---

## Per slot

| Slot | What it is | Attack tell | Hit box / `BodySize` | Minimum animation |
|---|---|---|---|---|
| **W1** | small low critter, six spindly legs, spiky back, fangs | Gathers low and the fangs come forward. Its windup is 0.25 s, the shortest in the game, so the tell must be a whole-body dip — nobody reads a detail on something this small with fifteen on screen | Keep `1.6 × 1.6 × 2.4`. **The six legs and the back spikes are visual** (rule 1), and **do not widen it:** at 15 alive, overlapping boxes make an area attack feel like it missed what it visibly hit | idle, run, bite, hit react, death |
| **W2** | coiled snake rearing up, knobby tail | **The head rears further back and the mouth opens.** The coil stays put, so the whole tell is in the head | Measured `1.22 × 1.52 × 2.0`. **`BodySize` → `1.5 × 1.8 × 2.4`**, `VisualSize` = measured. It is **small**, not the towering coil I described: at 1.5 studs tall the head sits low, so the 40-stud spit is nearly flat and easy to miss in fog — the mouth flash matters more than the pose | coiled idle (loop), rear-and-spit, hit react, death (the coil collapses) |
| **W3** | bull with two dark horns and stone plates on its back | **The horns lower** and the front feet scrape. This is the 0.8 s telegraph and the most important tell in stage 1 — it must read in a dark, foggy room | Keep `2.4 × 2.4 × 3.2`; a bull fits it. **The charge impact box sits at the horns and must not extend behind it** — being behind a charger has to be safe, or dodging stops working | telegraph (horns lower), charge run (loop), impact, turn-around, hit react, death |
| **W4** | winged woman, large feathered wings, flowing dress, floats **upright** | **The wings fold** before the dive, then spread again to climb | Measured `2.6 × 2.6 × 1.08`, and **the 2.6 width is wingspan, not body.** `VisualSize` = measured; **`BodySize` → `1.2 × 2.6 × 1.1`** — the figure only. **She is 2.6 tall, not the 5 I wrote.** This is rule 1's headline case: fit the model to 2.6 wide and hit the 1.2 that is actually her | hover upright (loop), wings-fold dive, low phase (loop, 1.5 s), climb, hit react, death (falls) |
| **W5** | lean wolf/hound, blue quills along the back, spiky tail | The quills rise along the back, then it lunges | **`BodySize` -> `1.4 × 1.7 × 3`**, `VisualSize` per the proof sheet. **Quills and tail are visual** and add to the silhouette only. Halves stay `1.6³`, and **spawn them offset about 1.3 studs to each side** or they begin inside one another | run, quill-raise lunge, death-and-split (its own clip), hit react. The halves reuse W1's set |
| **W6** | big grey stone-shelled quadruped, turtle-like, narrow and long | Plants its feet and the shell plates flare before a slow swing (0.45 s) | Measured `1.83 × 1.97 × 3.4`: **narrow and long, not low and wide** - my v2 had this backwards. **`BodySize` -> `2 × 2.2 × 3.6`**, `VisualSize` = measured. Its melee box takes `max(BodySize.X, 3)`, so at 2 wide that falls back to the 3-stud minimum rather than the 4 I claimed. **It also needs a stagger that keeps it standing:** per `tuning-v1.md` §0 it staggers but never goes down, so that clip is a stumble | idle, slow walk, swing, **stumble (stagger)**, **plate-break react** when a charged hit lands, hit react, death |
| **W7** | hunched tree-man with very long clawed arms | **The arms spread and reach.** The reach *is* the tell and the only warning — 0.5 s, longer than a normal melee tell for that reason | Measured `2.4 × 2.75 × 1.52`: **hunched, not tall** - 2.75 studs, not the 5 I wrote. **`BodySize` -> `2.4 × 2.8 × 1.6`**, `VisualSize` = measured. Per rule 2 the 4.5-stud reach is **arm length**, well beyond its 1.6 depth, so the arms must visibly extend or the grab looks like it came from nowhere | sway idle (loop), arms reach and grab, **hold (loop, up to 3 s)**, release, hit react, death |
| **W8** | orange crystal held between two rock shell halves, clawed arms, floats slightly | The crystal brightens before the swipe. More important: **the shield link to every creature it protects must be visible at all times** — without it a player cannot tell why their damage is low | Keep `2.4 × 3.2 × 2.4`. It floats, so give it **2 studs and no more**, measured to its centre. It must never drift out of the 5-stud melee height the way W4 does — a buffer you cannot reach is a wave that cannot be won | float idle (loop), **aura idle (loop)** replacing the normal idle while shielding, swipe, hit react, death (crystal goes dark, shell drops) |
| **W9** | big olive toad, huge toothed mouth, **low and wide** | **The jaw opens** before the heavy swing (0.6 s). It also guards, so it needs a **guard pose that clearly faces one way** — the guard is a 120° frontal arc, and "get behind it" is unlearnable if the pose looks symmetrical | **`BodySize` -> `3.4 × 1.4 × 3.4`**, confirmed against the proof sheet; `VisualSize` the same. **My v1 kept it tall, which was wrong.** Two consequences: the 6-stud attack reach now comes from the **mouth**, not from a tall body, so the lunge has to carry it; and a low wide toad reads naturally as un-knockdownable, which matches its `CanBeKnockedDown = false`. **The leap-in landing needs its own wide impact box** | idle, hop/walk, leap-in and land, heavy swing (jaw opens), **guard hold (loop)**, hit react, death. **No parry clip** - see the note under the table |
| **W10** | hulking rock golem, rust-coloured plates, huge fists | Winds up with the **whole body** — at this size a limb tell is invisible from the range you fight it at | Measured shorter than assumed: **`BodySize` -> `6 × 5.5 × 4.5`** from `6 × 8 × 5`, `VisualSize` the same. `CanBeGrabbed = false` stays. **No further tuning until Orel answers whether W10 is a boss at all** (`stage1-waves-v1.md` question 1) | not yet specified — blocked on that answer |

---

### W9 does not parry — correction (17.11)

An earlier version of this page said W9 "guards and parries like a player" and asked for a parry clip. **That was wrong: W9 has no parry in code.** Its only defence is the passive `GuardPercent = 0.6` over a `GuardArcDegrees = 120` frontal arc, and `tuning-v1-3-stage1.md` adds a 2 s guard break on a charged hit against that passive guard.

**Do not animate a parry for W9.** If one is ever added it is new behaviour and gets its own round; the rule to write then is that a parry beats a charged hit, or an active defence means nothing.

## What changes in the config

Seven `BodySize` values, from QUINN's measurements of the proof sheets, plus a `VisualSize` per slot in `ModelSwapConfig` so the model can be fitted to the silhouette while the hit box stays on the body.

| Slot | `BodySize` from | `BodySize` to | Measured silhouette → `VisualSize` |
|---|---|---|---|
| W2 | `2 × 2.4 × 2` | **`1.5 × 1.8 × 2.4`** | `1.22 × 1.52 × 2.0` |
| W4 | `2.6 × 1 × 2` | **`1.2 × 2.6 × 1.1`** | `2.6 × 2.6 × 1.08` — the width is **wingspan** |
| W5 | `2.6³` | **`1.4 × 1.7 × 3`** | per proof sheet; quills and tail are silhouette only |
| W6 | `3.4³` | **`2 × 2.2 × 3.6`** | `1.83 × 1.97 × 3.4` |
| W7 | `2.4 × 3 × 2.4` | **`2.4 × 2.8 × 1.6`** | `2.4 × 2.75 × 1.52` |
| W9 | `3.6 × 4.6 × 3` | **`3.4 × 1.4 × 3.4`** | same |
| W10 | `6 × 8 × 5` | **`6 × 5.5 × 4.5`** | same |

W1, W3 and W8 keep their current values. W2's and W7's attack ranges still depend on rule 2 (measured from the attacking part), and W7 needs it most: a 4.5-stud reach from a body only 1.6 deep is nearly three times its own depth.

### `HoverHeight` — resolved, and smaller than I thought

My previous version warned that a tall siren could sit outside the tank's hook. **The measurements close that:** she is **2.6 studs tall, not 5**, and the proof sheets state the models' **origin is the body centre**, so `HoverHeight` already measures to the centre. At hover 10 her centre is 10 and her top is 11.3 — comfortably inside the 12-stud hook and the 12-stud `MaxHoverHeight`. No change needed, and the earlier warning was overstated.

**What still holds** is the low phase: creature melee uses a 5-stud hit height, so during `PostDiveLowSeconds` her **centre must sit at 4 studs or lower**. At 2.6 tall that puts her between 2.7 and 5.3, which a ground-up melee box catches. Higher than 4 and swings start passing under her, and the 1.5 s window that lets a melee-only party clear wave 4 stops connecting.

---

## Self-check (DANA)

1. **Does this answer what was asked?** Yes: a tell, hit-box notes, a `BodySize` verdict and a minimum animation list for each of the ten slots, short, in English.
2. **What is missing?** (a) `VisualSize` does not exist yet — BOB is adding it to `ModelSwapConfig`, and until then the model fit and the hit box are the same number, which is wrong for the siren above all. (b) No colours or materials: NOVA's and ARI's. (c) W10's behaviour stays untouched until the boss question is answered; only its size changed. (d) W1, W3 and W8 were not in QUINN's measured list, so their values are unverified rather than confirmed.
3. **Is this already covered, and what is the risk?** `animation-list-v1.md` has the clip list and timing; this adds what telegraphs what, and the hit boxes. **Risks:** (a) **The real lesson is about process, not these numbers.** Sizes were written twice from words — once from a one-word type name, once from a sentence — and most of them were wrong both times, in both directions: the serpent was never long, the siren is 2.6 tall rather than 5, the root is hunched rather than tall, the turtle is narrow and long rather than low and wide. **Measurements settle size; descriptions do not.** That is why the proof sheets are named as the source of truth at the top, the same way the config is for timing. (b) Rule 1 is easy to skip, and skipping it on the siren's wings produces "I was hit by nothing" complaints that read as lag. (c) W7's 4.5-stud reach from a 1.6-deep body makes rule 2 load-bearing for that slot. (d) W9 at 1.4 tall and W10 dropping from 8 to 5.5 both change how melee connects with a high-health target: QUINN should confirm swings still land and that getting behind W9 still works, since that is the assassin's whole answer to it.

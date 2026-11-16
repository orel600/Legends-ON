# Creature notes v1 — tells, hit boxes and animation per slot

**For BOB and ARI.** One entry per W-slot: what telegraphs the attack, what the hit box should be now that the models are not cubes, whether `BodySize` needs changing, and the minimum animation set.

**What this is written from:** MAX's description of NOVA's concepts and ARI's models (16–17.11), the behaviour in `stage1-waves-v1.md`, and the current values in `WaveConfig.luau`. **I have not seen the images myself** — where a note disagrees with the actual model, the model wins and this page is wrong.

**Slot mapping** is the proposal in `stage1-waves-v1.md` §1.3. If NOVA swapped any pair, the notes swap with them.

---

## Two rules that apply to all ten

1. **The hit box follows the body, not the silhouette.** Wings, quills, horns, tails and reaching arms are visual. If the collision and damage box covers the wingspan or the quills, players get hit by something that looked like a clear miss, and that is the complaint we are most likely to hear first.
2. **`AttackRange` is measured centre-to-centre, which breaks on long creatures.** For the serpent and the root it must be measured **from the attacking part** (head, arm tip), or a long body either reaches absurdly far or cannot reach at all. This matters for W2 and W7 specifically.

**Every current `BodySize` is a near-cube** — they are greybox placeholders. The real models are not cubes, so every slot below needs a pass. The sizes proposed here keep the *hittable* volume roughly as it is, so the balance QUINN already measured does not move.

---

## Per slot

| Slot | What it is | Attack tell | Hit box / `BodySize` | Minimum animation |
|---|---|---|---|---|
| **W1** | small low critter, six spindly legs, spiky back, fangs | Gathers low and the fangs come forward. Its windup is 0.25 s, the shortest in the game, so the tell must be a whole-body dip — nobody reads a detail on something this small with fifteen on screen | Keep `1.6 × 1.6 × 2.4`. **The six legs and the back spikes are visual** (rule 1), and **do not widen it:** at 15 alive, overlapping boxes make an area attack feel like it missed what it visibly hit | idle, run, bite, hit react, death |
| **W2** | **coiled** snake rearing up, head about 1.5 body-heights, knobby tail | **The head rears further back and the mouth opens.** The coil stays put, so the whole tell is in the head | **Change to `2.4 × 4 × 2.4`** from `2 × 2.4 × 2`: a compact footprint with a **tall** box, because it rears. **My v1 said long and low, which was wrong** — it is not a stretched serpent. Per rule 2 the spit comes **from the head**, which is high, so the 40-stud range is measured from there, and the offset is vertical rather than lengthwise | coiled idle (loop), rear-and-spit, hit react, death (the coil collapses) |
| **W3** | bull with two dark horns and stone plates on its back | **The horns lower** and the front feet scrape. This is the 0.8 s telegraph and the most important tell in stage 1 — it must read in a dark, foggy room | Keep `2.4 × 2.4 × 3.2`; a bull fits it. **The charge impact box sits at the horns and must not extend behind it** — being behind a charger has to be safe, or dodging stops working | telegraph (horns lower), charge run (loop), impact, turn-around, hit react, death |
| **W4** | winged woman, large feathered wings, flowing dress, floats **upright** | **The wings fold** before the dive, then spread again to climb | **Change to `1.8 × 5 × 1.8`** from `2.6 × 1 × 2`: an upright figure is tall and narrow, not a flat wide bird. **Wings and dress are visual** (rule 1) — a box covering the wingspan is the worst case for "I was hit by nothing". **And see the `HoverHeight` note below, which is the one thing here that can break wave 4** | hover upright (loop), wings-fold dive, low phase (loop, 1.5 s), climb, hit react, death (falls) |
| **W5** | lean wolf/hound, blue quills along the back, spiky tail | The quills rise along the back, then it lunges | **Change to `1.8 × 2 × 3`** from `2.6³`: a hound is longer than it is wide and lower than a cube. **Quills and tail are visual.** Halves stay `1.6³`, and **spawn them offset about 1.3 studs to each side** or they begin inside one another | run, quill-raise lunge, death-and-split (its own clip), hit react. The halves reuse W1's set |
| **W6** | big grey stone-shelled quadruped, turtle-like, **low and wide** | Plants its feet and the shell plates flare before a slow swing (0.45 s) | **Change to `4 × 2.4 × 4`** from `3.4³`: low and wide, not a cube. Note this widens its melee box, which takes `max(BodySize.X, 3)`, from 3.4 to 4. **It also needs a stagger that keeps it standing:** per `tuning-v1.md` §0 it staggers but never goes down, so that clip is a stumble | idle, slow walk, swing, **stumble (stagger)**, **plate-break react** when a charged hit lands, hit react, death |
| **W7** | tall tree-man with very long clawed arms | **The arms spread and reach.** The reach *is* the tell and the only warning — 0.5 s, longer than a normal melee tell for that reason | **Change to `2.4 × 5 × 2.4`** from `2.4 × 3 × 2.4` (confirmed tall), and **the box starts at ground level** so a low area attack still catches it. Per rule 2 the 4.5-stud reach is **arm length**, so the arms must visibly extend that far or the grab looks like it came from nowhere | sway idle (loop), arms reach and grab, **hold (loop, up to 3 s)**, release, hit react, death |
| **W8** | orange crystal held between two rock shell halves, clawed arms, floats slightly | The crystal brightens before the swipe. More important: **the shield link to every creature it protects must be visible at all times** — without it a player cannot tell why their damage is low | Keep `2.4 × 3.2 × 2.4`. It floats, so give it **2 studs and no more**, measured to its centre. It must never drift out of the 5-stud melee height the way W4 does — a buffer you cannot reach is a wave that cannot be won | float idle (loop), **aura idle (loop)** replacing the normal idle while shielding, swipe, hit react, death (crystal goes dark, shell drops) |
| **W9** | big olive toad, huge toothed mouth, **low and wide** | **The jaw opens** before the heavy swing (0.6 s). It also guards and parries like a player, so it needs a **guard pose that clearly faces one way** — the guard is a 120° frontal arc, and "get behind it" is unlearnable if the pose looks symmetrical | **Change to `3.4 × 1.4 × 3.4`** from `3.6 × 4.6 × 3`, per ARI's model. **My v1 kept it tall, which was wrong.** Two consequences: the 6-stud attack reach now comes from the **mouth**, not from a tall body, so the lunge has to carry it; and a low wide toad reads naturally as un-knockdownable, which matches its `CanBeKnockedDown = false`. **The leap-in landing needs its own wide impact box** | idle, hop/walk, leap-in and land, heavy swing (jaw opens), **guard hold (loop)**, parry, hit react, death |
| **W10** | hulking rock golem, rust-coloured plates, huge fists | Winds up with the **whole body** — at this size a limb tell is invisible from the range you fight it at | Keep `6 × 8 × 5` and `CanBeGrabbed = false`; a golem fits those proportions. **No further tuning until Orel answers whether W10 is a boss at all** (`stage1-waves-v1.md` question 1) | not yet specified — blocked on that answer |

---

## What changes in the config

Six `BodySize` values. Every current value is a near-cube greybox, and none of the real models is a cube.

| Slot | From | To | Why |
|---|---|---|---|
| W2 | `2 × 2.4 × 2` | **`2.4 × 4 × 2.4`** | Compact coil, tall strike reach. It rears; it is not stretched out |
| W4 | `2.6 × 1 × 2` | **`1.8 × 5 × 1.8`** | An upright winged figure is tall and narrow, not a flat wide bird |
| W5 | `2.6³` | **`1.8 × 2 × 3`** | A lean hound is longer than wide and lower than a cube |
| W6 | `3.4³` | **`4 × 2.4 × 4`** | Low and wide, turtle-like. Also widens its melee box from 3.4 to 4 |
| W7 | `2.4 × 3 × 2.4` | **`2.4 × 5 × 2.4`** | A tall tree-man, with the box starting at ground level |
| W9 | `3.6 × 4.6 × 3` | **`3.4 × 1.4 × 3.4`** | A toad is low and wide; ARI's model is about 3.4 wide by 1.4 tall |

W1, W3, W8 and W10 keep their current values. W2's and W7's changes depend on rule 2 landing first (range measured from the attacking part), or both will reach further than the numbers QUINN measured.

### `HoverHeight` needs a definition, and it decides whether wave 4 works

W4 is now **5 studs tall and floats upright**, which makes the existing numbers ambiguous in a way that matters:

- `HoverHeight` is 10 and `MaxHoverHeight` is 12, chosen so the tank's 12-stud hook can always reach her.
- **If `HoverHeight` means the distance to her feet,** a 5-tall body puts her centre at 12.5 — **outside hook range**, and the tank stops being an answer to the flyer exactly as `party-coop-v1.md` §4.2 warned.
- **So define `HoverHeight` as ground to the creature's centre**, and have the hook test against the same point. One line, but without it the number says 10 and the behaviour is 12.5.
- **The low phase follows the same definition:** creature melee uses a 5-stud hit height, so during `PostDiveLowSeconds` her **centre must sit at 4 studs or lower** — feet essentially on the ground. Any higher and melee swings pass under her, and the 1.5 s window that lets a melee-only party clear wave 4 exists in the config without existing in the game.

---

## Self-check (DANA)

1. **Does this answer what was asked?** Yes: a tell, hit-box notes, a `BodySize` verdict and a minimum animation list for each of the ten slots, short, in English.
2. **What is missing?** (a) **I still have not seen the images,** only descriptions of them, so proportions are inferred and correctable — the likeliest to be off are W2's height (how far it rears) and W5's length. (b) No colours, materials or silhouettes: NOVA's and ARI's. (c) W10 is deliberately untouched until the boss question is answered. (d) **Three of my v1 guesses were wrong and are corrected here:** the serpent is a compact coil and not a long body, the siren is a tall upright figure and not a flat wide bird, and the toad is low and wide and not tall. That is the cost of writing hit boxes from a one-word type name, and it is worth saying rather than quietly fixing.
3. **Is this already covered, and what is the risk?** `animation-list-v1.md` has the clip list and timing; this adds *what telegraphs what* and the hit-box consequences of real models, which nothing covered. **Risks:** (a) **The `HoverHeight` definition is the one thing here that silently breaks a feature.** A 5-tall upright siren at "hover 10" is at 12.5 if that means her feet, which is outside the tank's hook — the config would read correct and the behaviour would be wrong. Same for the low phase: above 4 studs to her centre, melee passes under her and wave 4 goes back to being unclearable for two melee players. (b) Rule 1 is easy to skip, and skipping it on the siren's wings or the hound's quills produces "I was hit by nothing" complaints that read as lag rather than as a hit box. (c) Changing W2 and W7 without rule 2 makes them reach further than measured. (d) W9 dropping from 4.6 to 1.4 tall is a big change to a 300-health elite: QUINN should re-check that its swing still connects and that players can still get behind it.

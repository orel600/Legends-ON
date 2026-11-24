# Test request for QUINN: the archer kite, and the three kits with no guard

**Written for QUINN, in English, deliberately.** It is a measurement protocol, not a page for Orel. The Hebrew question it serves is in `solo-kits-options.md`.

**Where:** Studio, **main `feebe34`**, one player. **Needs the Studio lock**, so this queues **after Orel's own boss run** (`boss-run-card.md`).
**Change nothing.** No config edits, no tuning. This run only prices a hole we found ourselves.

**Reaching the boss:** `/dbg stage start`, then `/dbg wave 10` (clears the wave, opens rooms, teleports to room 4, 2 s pause). Solo boss health is 600, its damage 25.

---

## Item 1 (first, and the whole point): can the archer kill the boss by backing away?

**Why it is even a question:** every attack the boss has stops at a certain distance — the swing at 8 studs, the leap only fires between 10 and 24, the charge only between 12 and 24. **Her basic arrow reaches 60 studs and her charged shot 90**, and she walks at 16.8 studs/s against the boss's 11.2. Beyond 24 studs the boss has nothing at all.

**This is not a normal bot run and must not be reported as one.** The bot will not kite on its own; it has no reason to. **Drive it by hand:** stay past 24 studs, shoot (F for the three-shot combo, C for the charged shot), and back off whenever the boss closes. Play it the way a player who had noticed the hole would play it. In the report, say plainly which parts were your hands and which were the bot.

**What to record:**

1. **Did the boss die, and after how long** (seconds from the first shot) — **and how that compares to the 300 s wave timer.** This is the headline number, not her survival: she is in no danger either way, so **the clock is the only thing that can stop her.** Report the seconds and the margin (e.g. "dead at 95 s, 205 s spare" or "alive at 300 s, 40% health left").
2. **The closest the boss ever got**, roughly — and whether **the leap or the charge ever fired at all.** They should not.
3. **Damage she took**, total.
4. **How much of the room she used:** roughly the smallest rectangle she stayed inside, and whether she had to circle the dais or could keep backing away in a straight line.
5. **Anything that broke the pattern:** cornered against a wall, stuck on the dais edge or the stairs, the boss losing interest, a pillar blocking her shot.

**My prediction before the run, so that a different result means something is wrong rather than merely surprising:** the boss dies in **roughly 90 seconds**, never comes within 24 studs, deals **zero** damage, and **the room never runs out** — the floor is **140 × 140 studs** with a 50-stud dais in the middle, while a shoot-then-retreat cycle needs about 15 to 20 studs of ground. If the real run disagrees, the disagreement is the finding.

**Where that 90 seconds comes from, so you can see which assumption breaks if it is wrong:** 600 health at 8 damage an arrow is **75 arrows = 25 three-shot combos**. She stands still for a combo (about 1.2 s, during which the boss closes about 13 studs), then backs away to regain it (16.8 against 11.2 is 5.6 studs/s of net gain, so about 2.3 s). That is **~3.5 s per 24 damage, and 25 of those is ~87 s** — comfortably inside the 300 s timer. **The charged shot (35 damage, range 90) would only make it faster.** The assumption most likely to break is the clean 2.3 s of retreat: pillars, the dais edge and the stairs are all in the way, and every second she cannot back away is a second the boss keeps closing.

**Which answer the run gives — the three outcomes, and all three are useful:**

| Outcome | What it means |
|---|---|
| **The hole is real** — the boss dies and she took **at most one hit (25)** | A character can beat the boss without ever being in danger. We price a fix. |
| **The room limits it** — she gets cornered against a wall, the dais or the stairs and has to take hits | The hole exists but the arena already answers it. **Say exactly where she got cornered.** |
| **Time limits it** — the boss is **still alive at 5 minutes** and the wave times out | The kite loses by itself (a boss wave that times out is a loss on main). **Nothing needs fixing** — but say how much health was left, because a boss at 10% means the clock barely held. |

**The room answer is required either way.** It is the half of the question Orel is waiting on, so even in the first outcome, report the distance she actually used.

**One extra two-minute run, worth it:** stand at about 30 studs and **never move.** Does the boss walk all the way to her and attack? This separates "kiting works" from "the boss does not close distance at all" — we have had slow-walk trouble on this dais before, and those are different problems with different fixes.

---

## Item 2: the archer, the mage and the assassin through waves 1–9, solo

Three kits, **three runs each**, from wave 1 (`/dbg stage start`, no skip), the **normal bot** — no hand-driving here.

**Record per run, and not as a yes/no:**

- **The wave where it first died**, and **what killed it** (creature type).
- **How much health was left on the creatures** in that wave when it died.

**Where each kit stands:**

| Result | Reading |
|---|---|
| Reached wave 10 in **at least 2 of 3** runs | Solo-viable through the early waves |
| Died **before wave 6 in all 3** runs | Not solo-viable at all |
| Anything between | **The wave number is the answer.** Report it, do not round it to a verdict |

**One thing that makes the numbers readable:** solo heals to full after waves 3, 5, 6, 8 and 9. **So dying on wave 6 or 9 means dying from full health** — a much stronger signal than dying on wave 7 with whatever was left.

**No tuning comes out of this run.** Not from me either; numbers wait for Orel's answer on whether all five kits must work solo.

---

## Item 3: what this run cannot tell us, so nobody reads it as more than it is

- **The bot dodges for free.** Your own boss run showed the leap and the charge dealing zero damage to a bot that sidesteps. For a kit with **no guard**, a bot result is therefore an **upper bound on survival**, not a picture of a player's run.
- **Item 1 is not a bot measurement at all.** It is a hand-driven proof that a thing is possible. It proves nothing about how likely a player is to find it — and that does not matter for pricing: if it exists, somebody will find it.
- **Nothing here says whether any of it is fun,** whether the phase glow reads at night, or how any of it feels on a phone. Those need a person.
- **If something cannot be measured the way it is written here, say so in the report instead of substituting something close.** A gap we know about is cheaper than a number we misread.

---

## Self-review (DANA)

1. **Does it answer what was asked?** Yes, in MAX's order: the archer first with the room-size answer required in every outcome, then the three kits with the wave of first death rather than a verdict, then the limits stated instead of guessed. **It is written so QUINN can run it without asking either of us a question** — the commands, the health numbers, the ranges and the three outcomes are all in the page.
2. **What is missing?** (a) **The two items are very different kinds of evidence** — item 1 is a hand-driven existence proof, item 2 is a bot average — and the report must keep them apart, which is why that is said twice. (b) **I did not ask for the other two kits to be kite-tested, and I checked why rather than assuming:** the mage's basic attack as currently configured is the staff cone at **10 studs** and the assassin is melee, so neither can stand outside the boss's 24. The trick is the archer's alone. If a run nevertheless shows one of them holding distance, that is a new finding and worth a line. (c) Nothing here covers two players, deliberately: the kite matters mainly solo, because with a second player the boss has someone else to chase.
3. **Does it already exist, and what is the risk?** No existing test covers either item; `tools/studio-multiplayer-test.md` is the two-player recipe. **Risks:** (a) **My prediction could anchor the run** — if the numbers come out differently, the measurement wins and I will say so in the doc. (b) **Item 1 can only be driven by hand, so it depends on how well QUINN plays the archer** — a failed kite by hand does not prove the kite is impossible, only that it is not trivial, and the report should word it that way. (c) This queues behind Orel's run and the Studio lock, so the price of the hole stays unknown for a while — and that is the right order, because his run is the one that cannot be redone cheaply.

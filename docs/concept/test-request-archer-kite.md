# Test request for QUINN: the archer kite, and the three kits with no guard

**Written for QUINN, in English, deliberately.** It is a measurement protocol, not a page for Orel. The Hebrew question it serves is in `solo-kits-options.md`; the options it prices are in `archer-kite-fix-options.md`.

**STATUS (2.12): RUN AND ANSWERED. Do not spend the Studio lock on this again.**
Results: `tests/studio/archer-kite/results-2026-12-02.md` (item 1 and the control run) and
`tests/studio/doorway-kite/results-2026-12-02.md` (the follow-up on ordinary waves).
**Headline: the boss died at 82.8 s and 59.6 s, zero damage taken, zero boss wind-ups - and the cause
is not what this protocol assumed.** The same trick clears wave 5 in 43.4 s, so it is an arena-wide
problem, not the archer's.
**Item 2 (the three kits through waves 1-9) is still deferred and still unrun.** That is the open half.

**What this protocol got right, and what it got wrong - kept here on purpose, because the gap is the
lesson.** Right: the ~90 s prediction (82.8 s actual), the 40 and 44-stud policy floors, the Net
whiffing as "net skipped:immune", and the demand that the clock be measured from wave start. Wrong:
**the question it was built on.** It assumed the hole was the boss's attack bands and asked how much
room she needed. She needed a 6 x 20-stud strip, and the real mechanism is `ArenaService.isInRoom`
inside `CreatureService.selectTarget` - a player past the room edge is not a valid target at all.
**A protocol can be executed perfectly and still measure the wrong thing; what saved it was recording
the closest approach and the room used, which is where the real cause showed up.**

**Where it ran:** Studio, `integrate/unify-1202` (`c377fd9`), one player, Orel's profile.

**Everything below survived the unify merge, and I checked instead of assuming:** the boss's whole W10
block is byte-for-byte unchanged (1500 health / 600 solo, damage 25, swing range 8, walk scale 0.7,
leap 10-24 with TellSeconds 0.8 and WaitSeconds 0, charge telegraph 0.9 at 2.2x), `WaveTimeoutSeconds`
is still 300, the solo heals still land after waves 3, 5, 6, 8 and 9, and `ArcherKitConfig` did not
change at all. **So every number, every policy threshold and every prediction in this document still
holds.** What changed around it: stage 2 and 3 creatures now live in the same file, and the game opens
in a town inside an open world - so pressing play no longer puts you at the arena. Reach the boss the
same way (`/dbg stage start`, then `/dbg wave 10`), just expect the town first.

**Change nothing.** No config edits, no tuning. This run only prices a hole we found ourselves.

**Reaching the boss:** `/dbg stage start`, then `/dbg wave 10` (clears the wave, opens rooms, teleports to room 4, 2 s pause). Solo boss health is 600, its damage 25.

**Rewritten after QUINN's read.** Three things in the first version were not runnable: it said "drive it by hand", which she cannot do in real time through the MCP; it said "the normal bot", which does not exist for these kits; and it had a factual error about the between-wave heals. All three are corrected below, in her terms. **The anchor to that: what cannot be measured as written gets said, not approximated.**

**Where the work lives:** the controller, the bot and the numbers they produce **go into `tests/` and get committed** (CLAUDE.md rule 13). This request exists partly because the previous scripts were only ever in a temp folder.

---

## Item 1 (first, and the whole point): does the archer beat the boss, and does she beat the clock?

**Why it is a question at all:** every attack the boss has stops at a distance — the swing at 8 studs, the leap only fires between 10 and 24, the charge only between 12 and 24. **Her basic arrow reaches 60 studs and her charged shot 90**, and she walks at 16.8 studs/s against the boss's 11.2. **Past 24 studs the boss has nothing.**

**What this is, named correctly:** not a bot and not hand-played, but a **scripted kite controller following a fixed, stated policy** — an existence proof by deliberate policy. **Keep it separate from the wave bot in `tests/`;** they answer different questions and should never share a results file.

**The policy, and the number in it is deliberate:**

> **The three-shot combo: only while the boss is at 40 studs or more.**
> **The charged shot: only at 44 studs or more.**
> **Below those, retreat until the distance is back.**

**Why 40 for the combo:** three shots take about 1.2 s standing still, and the boss closes about 13 studs in that time. Opening at 40 ends at about 27 — outside the 24-stud band. **A controller that opens fire at 30 drifts into the leap's range mid-combo,** which measures something else (worth its own run later, not first).

**Why the charged shot needs its own, larger number** (QUINN caught this, and without it the policy walks her into the leap and the run measures the wrong thing): the charged shot stands still for about **1.7 s** — 0.1 windup, 1 s of charge, 0.1 active, 0.5 recovery, all at zero move speed — so the boss closes about **19** studs. Fired at 40 it ends at **21, inside the band.** **44 is the floor for that shot.**

**Two runs, and the gap between them is itself the finding:**

| Run | Kit allowed | What it represents |
|---|---|---|
| **1 — the floor** | Basic shots and the charged shot only | What any player stumbles into without trying |
| **2 — the ceiling** | Full kit: the back-jump escape and the Net as well | What a player who had noticed the hole would actually do |

**The Net is expected to do nothing, and it still goes in:** the projectile code skips any model marked `CannotBeStaggered`, and the boss is one, so the net should be logged as "net skipped:immune". **Fire it once anyway and report the whiff** — "we tried the Net and it did nothing to the boss" is a finding, and it belongs in the report rather than in a guess.

**What to record, per run:**

1. **Did the boss die, and when** — **seconds from wave start, not from the first shot**, because the 300 s wave timer runs from wave start. Report **both** numbers and the margin, in your phrasing: "dead at 95 s, 205 s spare", or "alive at 300 s, 40% health left".
2. **The closest the boss ever got**, and **whether the leap or the charge fired at all.** Under this policy they should not fire once.
3. **Damage she took**, total.
4. **How much of the room she used:** roughly the smallest rectangle she stayed inside, and whether she had to circle the dais or could keep retreating in a straight line.
5. **Anything that broke the pattern:** cornered against a wall, caught on the dais edge or the stairs, the boss losing interest, a pillar blocking the shot.

**My prediction before the run, so a different result means something is wrong rather than merely surprising:** the boss dies in **roughly 90 seconds from the first shot**, never comes within 24 studs, deals **zero** damage, and **the room never runs out** — the floor is **140 × 140 studs** with a 50-stud dais, while one cycle needs 15 to 20 studs of ground.

**Where the 90 seconds comes from, so you can see which assumption breaks if it is wrong:** 600 health at 8 damage an arrow is **75 arrows = 25 three-shot combos**. One combo is about 1.2 s standing still (the boss closes ~13 studs), then about 2.3 s of retreat to regain it (16.8 against 11.2 is 5.6 studs/s of net gain). **That is ~3.5 s per 24 damage, and 25 of those is ~87 s** — well inside 300 s.

**And the charged shot does not change that, which I had assumed wrongly before working it out:** 1.7 s still plus about 3.4 s to regain the 19 studs it costs is ~5.1 s for 35 damage. **Both routes land on about 7 damage a second,** so ~90 s is the prediction whichever one the controller favours. **The assumption most likely to break is the clean retreat:** pillars, the dais edge and the stairs are all in the way, and every second she cannot back away is a second the boss keeps closing.

**Which answer the run gives — three outcomes, all three useful:**

| Outcome | What it means |
|---|---|
| **The hole is real** — the boss dies and she took **at most one hit (25)** | A character can beat the boss without ever being in danger. We price a fix (`archer-kite-fix-options.md`). |
| **The room limits it** — she is cornered against a wall, the dais or the stairs and has to take hits | The hole exists but the arena already answers it. **Say exactly where she got cornered.** |
| **The clock limits it** — the boss is **still alive at 300 s from wave start** | The kite loses by itself; a boss wave that times out is a loss. **Nothing needs fixing** — but report the health left, because a boss at 10% means the clock barely held. |

**The room answer is required in every outcome.** It is the half of the question Orel is waiting on.

---

## The control run (in, and it is short)

**Why it exists:** it separates "kiting works" from "the boss does not close distance at all" — different problems with different fixes, and this dais has stalled before.

**Spot 1 (the pass/fail one):** the archer stands **on the floor, 30 studs from the boss, with clear line of sight — not behind a pillar** — and **never moves.**
**Pass:** the boss reaches **swing range, 8 studs, within 30 seconds.** (Your 20.11 dais-reach numbers were a 9.8 s median and 21.6 s worst, so 30 s is a fair bar and a failure means something real.)

**Spot 2 (optional, and the interesting direction):** she stands **on the dais with the boss below it.** That is the direction that stalled before. No pass line — report what happens.

---

## Item 2 (deferred on purpose, not dropped): the three kits through waves 1–9 solo

**Deferred, and here is the honest reason:** it needs **a bot written from scratch** — the wave bot only ever drove the warrior and the tank, and the old scripts are gone (they lived in a temp folder, which is what rule 13 now exists to prevent). That is about **an hour of writing plus two hours of runs**, and **three hours of the Studio lock is only worth spending if answer B is live.** If Orel says "tank and warrior only", we do not need to know where the archer dies on wave 6. **Item 1 and the control run go ahead regardless.**

**And when it does run:** a new bot's numbers are **not comparable 1:1** with the old warrior and tank results. Say so in the report rather than putting them in one table.

**The protocol, so it is ready the day the answer is yes:** three kits — archer, mage, assassin — **three runs each**, from wave 1 (`/dbg stage start`, no skip). Record **the wave where each run first died**, **what killed it**, and **how much health was left on the creatures** in that wave. Not a yes/no.

| Result | Reading |
|---|---|
| Reached wave 10 in **at least 2 of 3** runs | Solo-viable through the early waves |
| Died **before wave 6 in all 3** runs | Not solo-viable at all |
| Anything between | **The wave number is the answer.** Report it, do not round it to a verdict |

**What makes those numbers readable — corrected, my error in the first version:** solo heals to full after waves 3, 5, 6, 8 and 9. **So waves 4, 6, 7, 9 and 10 all start at full health, and a death there is a death from full health. Waves 1–3, 5 and 8 carry damage over.** My first version said a death on wave 7 came "with whatever was left", which is wrong — there is a heal after 6.

---

## Item 3: what this cannot tell us, so nobody reads it as more than it is

- **Item 1 is not a bot measurement and not a player's experience.** It is a scripted policy proving a thing is possible. It says nothing about how likely a player is to find it — and that does not matter for pricing: if it exists, somebody will find it.
- **When the item 2 bot exists, it will dodge better than a person.** Your boss run showed the leap and the charge dealing zero to a bot that sidesteps, so for a kit with **no guard** a bot result is an **upper bound on survival**, not a picture of a real run.
- **I did not ask for the mage or the assassin to be kite-tested, and I checked instead of assuming:** **with the current StaffShock pick** the mage's basic attack is a 10-stud cone, and the assassin is melee, so neither can stand outside 24. **The trick is the archer's alone — for today's picks only.** Orel's open mage question offers **Bolts at 45 studs** instead: if he picks Bolts, the mage inherits the same hole, and this protocol would then need a second kite run for her.
- **Nothing here says whether any of it is fun,** whether the phase glow reads at night, or how it feels on a phone. Those need a person.
- **If something still cannot be measured the way it is written, say so instead of substituting something close.** That is how this version got written.

---

## Self-review (DANA)

1. **Does it answer what was asked?** Yes, and the second time around it is actually runnable: the kite is a scripted policy with the number in it justified, the clock runs from wave start, the control run has a spot and a pass line, and item 2 is deferred **with its reason and its protocol on the page** rather than quietly dropped.
2. **What is missing?** (a) **The two runs in item 1 measure a ceiling and a floor, not a player** — nobody plays a fixed policy, so both numbers bracket reality rather than describe it. (b) **The 40-stud policy is my choice and it is the friendliest possible one to the archer;** a messier policy is more realistic and would come out slower, which is why the floor run exists. (c) I did not ask whether the same retreat works against the ordinary creatures in waves 1–9 — worth one line in the report if anyone notices it happening.
3. **Does it already exist, and what is the risk?** No existing test covers either item, and the scripts that might have helped are gone — which is the reason the output of this one is committed to `tests/`. **Risks:** (a) **My prediction could anchor the run;** if the numbers disagree, the measurement wins and I will say so in the doc. (b) **A scripted policy can fail for reasons that have nothing to do with the design** — a controller that steers badly is not proof that the kite is impossible, and the report should word it that way. (c) The hole is still only arithmetic and code-reading. **If the run shows it is not real, this page and the options page both become waste paper, and that is a good outcome.**

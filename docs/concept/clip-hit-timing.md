# Clip hit vs server hit: don't grow the windups, move the slowness to after the hit

**For:** MAX, ARI and BOB. English, because it is a build and art spec.
**Question (MAX, 4.12):** ARI's "natural" pass (`art/sample-moves` @a0a12d7) made every clip 20% longer, so each clip's Hit marker now lands well after the server's hit (end of `Windup`). Should we grow the server windups to the markers and retune damage and cooldowns (a), start clips early (b), or speed them up (c)?

**My call: none of the three. Option (d): keep every server windup, and re-time the clips so the Hit marker sits at the windup. The extra 20% goes AFTER the hit, into follow-through and settle.** That is where "longer, slower, more natural" reads best, and it costs no input lag and no rebalance.

---

## Why not (a)

1. **It breaks the rule we signed, and the rule is about feel, not looks.** `kit-timings-final.md`: "`Windup` is the promise; `Recovery` is the price. Lengthening a windup to make an animation prettier makes the kit worse." The windup is the time between pressing and something happening. **At 0.75-1.27 s, a stab stops being an answer to a tap.** The assassin has 70-85 HP and no guard; his Smoke is a panic button set at 0.10 on purpose.
2. **No damage or cooldown number can buy back that feel.** We could keep DPS exactly where it is (fewer hits, bigger hits) and the class would still feel like it is under water on a phone. DPS is not what changes. Responsiveness is.
3. **The markers are not authored game timings.** The source line in each json says what they are: the 3D preview's showcase pose x1.20 (e.g. `assassin.js pose(t, "C") @ a110dbe, natural pass x1.20`). Those previews were built to look good in a 3-4 s loop next to a dummy, not to the server. **AS2 Backstab's marker at 1.27 s would put the hit at about twice the 0.6 s charge plus 0.1 windup that the kit actually has.**
4. **It also moves the whole stage 1 balance we measured tonight.** Every honest solo run, the W9 and W10 numbers, and the archer kite were measured with today's windups. (a) restarts all of that one week before the Playable gate.

## Why (d) still gives Orel what he asked for

What reads as "slow and natural" on screen is **anticipation in the pose and a long, heavy follow-through**, not a late hit. (d) keeps both:
- **Anticipation:** compress the first part of the clip into the windup. The pose still winds up; it just commits sooner.
- **Follow-through:** everything ARI added stays, after the hit. Past the server's `Recovery`, the rest of the clip is cosmetic. **It plays out, and a new input blends over it** (the same way a combo already chains).
- **Weight:** the hit frame gets a short hold (2-3 frames) and the FX and sound land on it. Sound and FX already follow the server, so they stay in sync for free.

## One exception, and its cap

**Big skills on a long cooldown may grow their windup a little,** because there the windup is a telegraph you want to see and nobody spams them. **Cap: +0.15 s, and only for skills with a cooldown of 15 s or more.** No damage change is needed: the cooldown is the gate, not the windup.

---

## The table: server windup stays; the clip is re-timed so its first Hit marker = this number

**Hit now** = the first Hit marker in ARI's json. **Gap** = how much of the clip has to move from before the hit to after it.

### Assassin (first, as asked)
| action | clip | server windup (keep) | hit now | gap |
|---|---|---|---|---|
| Stab x4 | AS1 | 0.10 each, hits every 0.25 | 0.37 / 0.67 / 0.97 / 1.27 | 0.27 on the first. **Spacing: 0.30 -> 0.25** |
| Backstab (after a 0.6 charge) | AS2 | 0.10 after release | 1.27 (charge included) | split it into **charge loop + 0.7 release** (as signed), hit at 0.10 into the release |
| Smoke | AS3 | **0.10** (panic button) | 0.38 | 0.28. **VFX carries the read** |
| Latch / Dash | AS4 | 0.20 | 0.75 | 0.55 |
| Shadow Step | AS5 | 0.18 | 0.50 | 0.32 |
| Venom Fan | AS6 | 0.15 | 0.75 | 0.60 |
| Death Mark (L30) | AS7 | 0.30 -> **0.45** (exception, cap) | 0.90 | 0.45 |

### Warrior
| action | clip | server windup (keep) | hit now | gap |
|---|---|---|---|---|
| Combo (Three) | WB | 0.15 / 0.15 / 0.25 | 0.50 / 0.98 / 1.57 | 0.35 on the first. **Keep the combo spacing the server uses** |
| Spin (charged release) | - | 0.10 | no json | author to 0.10 |
| Lunge | - | 0.30 | no json | author to 0.30 |
| Skyfall Blade (L30) | - | 0.60 (already long) | no json | no exception needed |

### Archer
| action | clip | server windup (keep) | hit now | gap |
|---|---|---|---|---|
| Quick Shot x3 | AR1 | 0.15 / 0.15 / 0.10 | 0.38 / 0.82 / 1.65 | 0.23 on the first. **The 3rd shot accelerates (signed)**, while the clip slows it down, which is backwards |
| Piercing release | AR2 | 0.10 after the charge | 1.50 (charge included) | charge loop + release, as signed |
| Net | AR3 | 0.20 | 0.48 | 0.28 |
| Rain | AR4 | 0.25 | 0.38 | 0.13 (closest of all) |
| Roll / Backflip | AR5 | 0.25 (movement in the windup) | 0.58 | 0.33 |
| Fan Volley | AR6 | 0.20 | 0.53 | 0.33 |
| Hunter's Mark | AR7 | 0.25 | 0.83 | 0.58 |
| Arrow Storm (L30) | AR8 | 0.30 -> **0.45** (exception) | 0.48 | 0.03 |

### Mage
| action | clip | server windup (keep) | hit now | gap |
|---|---|---|---|---|
| Staff Shock x2 | MG1 | 0.20 / 0.20 | 0.90 / 1.57 | 0.70. **The clip has 3 hit markers; the kit has 2 steps** |
| Staff Wall release | MG2 | 0.20 after the charge | 1.32 (charge included) | charge loop + release |
| Cold Burst | MG3 | 0.25 | 0.83 | 0.58 |
| Collapse release | MG4 | **0** after the 2 s charge (the charge is the tell) | 1.68 | charge loop + release |
| Blink | MG5 | 0.15 | 0.75 | 0.60. **Must stay the fastest escape (Blink < Dash < Roll)** |
| Arcane Missiles | MG6 | 0.25 | 1.13 | 0.88 |
| Gravity Well | MG7 | 0.30 | 0.90 | 0.60 |
| Meteor (L30) | MG8 | 0.35 -> **0.50** (exception) | 2.03 | 1.53. The meteor still lands about 1 s later, as designed |

### Tank
| action | clip | server windup (keep) | hit now | gap |
|---|---|---|---|---|
| Combo (ThreeAlternating) | TN1 | 0.20 / 0.20 / 0.35 | 0.32 / 0.77 / 1.52 | 0.12 on the first |
| Guard | TN2 | raise 0.15 | 0.83 | the guard is a hold: the block must be up at 0.15 |
| Parry | TN3 | (window) | 0.63 | the flash plays on the parry, so no windup applies |
| Earth Breaker | TN4 | 0.15 after the release | 1.70 (charge included) | charge loop + release |
| Hook / Throw | TN5 | 0.30 / 0.10 | 0.67 / 3.32 | 0.37 |
| Quake Stomp | TN6 | 0.35 | 0.50 | 0.15 |
| Iron Bulwark | TN7 | 0.15 | 0.32 | 0.17 |
| Titan Slam (L30) | TN8 | 0.55 (already long) | 1.65 | 1.10 |

**Server changes in total: 3 numbers**, all L30 skills on long cooldowns: `Death Mark.Windup` 0.30 -> 0.45, `Arrow Storm.Windup` 0.30 -> 0.45, `Meteor.Windup` 0.35 -> 0.50 (`ClassSkillConfig.luau`). **Checked in code: their cooldowns are 18, 20 and 16 s, so all three qualify.** **No damage or cooldown changes.**

**Everything else is ARI's re-time:** move each first hit to the windup and keep the rest after it. **The longest gaps first:** MG6 0.88, MG1 0.70, AS6 / MG5 0.60.

---

## Self-check (DANA)

1. **Does it answer the ask?** It answers with a different option than the one recommended, and says why with the signed rule and the source of the markers. It gives the per-class table in the order asked, plus the three server numbers that do change.
2. **What's missing?** (a) I have no json for Warrior Spin, Lunge or the three Warrior skills. (b) **I can't judge from here whether a re-timed clip still looks "natural".** That is Orel's eye. The test is one clip, AS6 (gap 0.60), re-timed and shown next to today's. (c) TN2 and TN3 are reactions, not attacks, so a hit marker means something else there.
3. **Already exists / risk?** The rule exists (`kit-timings-final`, signed 2.12). **Risk:** if Orel watches the re-timed clips and says "too fast again", the honest next step is to lengthen the follow-through, not the windup. If he still wants a later hit after that, it becomes a kit question for Orel himself, because it changes how every class feels on a phone.

# QA round: unify-1202

QUINN, 2.12.2026. Orel's dev place "Legends ON" (placeId 108001518232213), synced with one `rojo serve` from `test/unify-1202`.

**Branches tested**
- First pass: `integrate/unify-1202` @7d8a91e.
- Then BOB's `fix/unify-1202` up to @be41bd6.

**Gate on be41bd6:** `rojo build` OK, `stylua --check src` clean, `selene src` 0/0/0.

**Data mode:** "data loaded (DataStore)", so these are real DataStore saves of the dev place:
- Orel's key player_11982446898;
- Studio test keys player_-1 to player_-4.

**Marking**
- "WA" = the check needed the play-session-only Atmosphere workaround (integrate branch only; the fix branch needs none).
- "HOOK" = driven by `StudioTestHooks` or `/dbg`, not by a finger on a prompt.

## Results

| # | Check | Result | Evidence |
|---|---|---|---|
| a1 | Join, title screen, PLAY | PASS | TitleScreen → HUD, tutorial 1/3 |
| a2 | Pick a class | PASS | Class → Sword Fighter → Done: Class / LastClass = Warrior, kept after rejoin |
| a3 | Go out to the world | **FAIL on 7d8a91e → PASS on 017d6d7** | BLOCKER: the clock froze at 3.77 (expected 11.5) and the gate stayed shut, because the place's template Atmosphere counted as a "sky owner". Fixed: the clock advances, the lever lowers the bridge, the gate re-raises after 30 s, the player walks out (z -244) with no workaround |
| a4 | Gather | PASS (WA) | Auto-chop at the Lumber Grove: Wood 0 → 12 → 15 |
| a5 | Fight a monster | PASS (WA) | Wolf Den, 3 kills, +25 "first beast" coins, tutorial 2 → 3 |
| a6 | Finish an errand | PASS (HOOK + WA) | Hilda "15 wood": Wood 25 → 10, Coins +20, Honey Bread +1. A second talk only started the next errand (no second reward) |
| a7 | Get a reward / gear | PASS | Coins and items as above. Gear: shield `L_Spiked_Uncommon` dropped, equipped and kept across sessions. Armory crafting (25 wood) **NOT TESTED**: trees did not regrow inside 54 s |
| a8 | Leave and rejoin, progress kept | PASS | Stop → Play (new server, DataStore): Coins 77, Wood 10, Level 3, Xp 55, Warrior, TutorialStep 4, bread 1, errand all equal. WildKills resets (session-only by design) |
| a9 | Stage 1 arena + boss inside the new world | PASS (HOOK) | `/dbg stage start 1` → arena at x=1000, ArenaMist on. `/dbg wave 10` → W10 (600 HP) with boss bar, killed by real clicks: Stage1Clears 0 → 1, Coins +320. The run then continues into Stage 2 by itself |
| a10 | Sky hand-over (stage takes the sky and gives it back) | PASS | During the run: ArenaMist on, TownHaze off, clock held. After `/dbg stage stop`: TownHaze back, clock runs (3.89 → 4.12) |
| b1 | 2 clients join, data per player | PASS | ExecuteMultiplayerTestAsync(2): Player1 / Player2 each "data loaded (DataStore)" |
| b2 | Both see the same events | PASS | HeavyDummy HP 388 on server, Player1's client and Player2's client after Player2's hit |
| b3 | Damage computed on the server | PASS | Forged AttackRequest ids and junk types: "rejected … invalid arguments". A valid TankCombo1 at a dummy 60 studs away: 0 damage (400 → 400); at 4 studs: 12 damage |
| b4 | Reward given once / no duplicates | PASS | 6 DailyClaims in one frame: +25 once ("rate limit" on the extras). Errand turn-in rewarded once |
| b5 | One player can't affect the other | PASS | Player2's real Tank combos on Player1: "friendly fire off", 0 damage. Party Accept / Kick, StatRequest with Player1's id, unowned GearEquip, Revive / Waystone / Settings junk: Player1's HP, coins, XP, party and stats unchanged; junk "rejected" |
| c1 | Normal leave saves and releases the lock | PASS | EndTest (BindToClose): player_-1, -2, -3 all saved, lock = none |
| c2 | Abrupt disconnect (server Kick) saves | PASS | Player2 claimed +25, kicked at once: record 0 → 25, lock released |
| c3 | Rejoin keeps data | PASS (solo) / **NOT TESTED** (same server) | Solo stop/start rejoin passed (a8). A same-UserId rejoin into one Studio session is impossible (AddPlayers makes Player3, a new id) |
| c4 | Two players, different data, no overwrite | PASS | player_-1 and player_-2 records stay separate (25 / 0, then 25 / 25) |
| c5 | Lock refresh at 60 s (6f82100) | PASS | Player1 lock.time 1796175946 → 1796176006 (+60 s). Expiry stays 300 |
| c6 | Parallel saves / second server | **NOT TESTED** | Every Studio server has `game.JobId == ""`, so two servers would share a lock identity. The code (UpdateAsync, lock + expiry, lostLock → kick) was reviewed and is sound |
| c7 | be41bd6 schema: existing save reads the same | PASS | Orel's save after the switch: Errands {Active HildaDen, Done HildaWood}, WildBounty {Id Den, Index 1, Accepted}, Story, Discovery, Book, Gear, trophies, coins and level all identical; version 3 |
| c8 | be41bd6 schema: brand-new player | PASS (partial) | Fresh Player4: story, errand offers, discovery initialised, errand take OK, no warnings. A fresh player's bounty pick-up is **NOT TESTED** |
| c9 | Newcomer bridge call-down | **NOT TESTED** | Needs a newcomer (tutorial < 4, level ≤ 3) at the gate at night; Orel is past the tutorial and the test players arrived at daytime |
| d | Perf baseline | DONE | `tests/perf-baseline.md` (iPhone 17 Pro emulation, Studio-capped 60 fps) |
| e | iPhone checklist | DONE | `tests/manual/iphone-checklist.md` (Hebrew), for Orel and Nir to fill in |
| — | Lune unit specs (`lune run tests/run`) | **NOT TESTED** | lune 0.11.1 is pinned in rokit.toml but not installed on this PC |
| — | Pacing (camp clear, level 1→5, full Stage-1 run time) | **NOT TESTED** | No clean timings: tool-driven play plus `/dbg wave` skips distort them |

## Model inventory ([Models] line at server start)

| Build | Result |
|---|---|
| Dev place, 7d8a91e | MISSING 19 of 67: W11-W28 (false alarms) + W5Half |
| Dev place, a490e7d+ | MISSING 1 of 49: `Creatures.W5Half` |
| Plain `rojo build` | Not run. `default.project.json` maps no ServerStorage at all, and `models/*.rbxm` are not in the tree. So a plain build has no ServerStorage.Models, and by the code every expected model would be missing (inferred, not executed) |

## Bugs and findings, by severity

1. **BLOCKER (fixed 017d6d7, retest PASS):** the town clock and gate froze in any place whose Lighting holds a template Atmosphere.
2. **Major:** 31 audio asset ids (sounds and music) say "The experience doesn't have access permission". This is Nir's audio, not shared with Orel's universe, so those sounds are silent in our place. Fix: grant access to universe 10776313596 (Creator Hub) or re-upload; this needs Orel.
3. **Minor:** in the dev place, Lighting keeps the template "Atmosphere" (Density 0.3) next to TownHaze and later ArenaMist. Roblox uses one Atmosphere, so the town and arena look is undefined. Fix: remove it from the place, or have TownService park it.
4. **Minor (existing on main too):** every creature's health bar shows raw ActionState text ("Windup / Active / Recovery"). In a busy wave this is a wall of debug text on a phone (capture 2.12).
5. **Minor:** orphan remotes in the place file, `ReplicatedStorage.Remotes` (BuyItem RemoteFunction, OpenShop, CastSkill, SkillFx, ChopFx). No server script handles them, so they're harmless but dead.
6. **Minor:** `Creatures.W5Half` model is missing in the dev place (placeholder box).
7. **Minor:** the training dummies at (-2..14, -20) block the straight walk from spawn to the market street; the player must walk around them.
8. **Note:** a newcomer at the Wolf Den dropped from 120 to 1 HP within seconds while 5 W1s attacked. HP then stayed at 1, which looks like the newcomer floor. Worth a look by DANA for the first fight.
9. **Note:** asset 203785492 "Asset type does not match requested type" at every start.

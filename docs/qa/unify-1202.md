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

## Retest: BOB's batch on fix/unify-1202 @19552db

Commits covered:
- 895958d: guarded starts
- 28e4f0e: PromptGuard
- 4e5c342: revive holds the bleedout
- 55de31a: party wait reset
- a875061: leak and refund fixes
- 19552db: follow-ups

The gate is clean: build OK, StyLua clean, Selene 0/0/0. Scripts used:
- `tests/studio/unify-1202/prompt-pass.client.luau`
- `tests/studio/unify-1202/far-prompt.client.luau`

### Prompt pass

Each prompt was held from 70 studs with the client copy's range hacked, and then honestly up close.

| Prompt | Far (hacked, 70 studs) | Honest, standing there | Result |
|---|---|---|---|
| Buy: Honey Bread | nothing | −15 coins, +1 bread (at 4.0 and at the 7.7-stud edge) | PASS |
| Sell: Timber Trader | nothing (also tried from 40 studs) | wood 10 → 2, coins +2; on the retest a notice | PASS |
| Tool upgrade: Timber Trader | nothing | notice | PASS |
| Craft: Armory, Oak Buckler | nothing | notice (not enough wood) | PASS |
| Forge: weapon anvil | nothing | "Need 3 wood, 10 stone more" | PASS |
| Perk: Trainer slot 1 | nothing | bought, −120 coins, notice | PASS |
| Pet hatch: egg | nothing | notice | PASS |
| Pet swap | nothing | notice | PASS |
| Bounty: Hunter Rowan | nothing | notice | PASS |
| Story NPC: Elder Maren | nothing | StoryEvent "Say" | PASS |
| Errand hand-in: Hilda | nothing | +35 coins, errand cleared | PASS |
| Errand take: Tamsin | nothing | errand "Find the apple basket" started | PASS |
| Errand find: Basket | nothing | **nothing**: the client never shows the prompt (see finding A) | **NOT TESTED** (client issue, not the guard) |
| Story object: Warden's Anvil | — | prompt disabled at this story step | NOT TESTED |
| Gate bell and lever | — | prompts disabled in daytime | NOT TESTED (the honest lever passed on 017d6d7, before the guard) |

**PromptGuard, direct call on the server (shop: range 8, slack 8):**
- true at 2, 8, 15.5 flat, and at 9 up;
- false at 16.5, 40 and 200 flat, and at 12 up.

**Far exploit probe (`far-prompt.client.luau`):**
- Before the fix (be41bd6): hacked holds at 18 / 40 / 73 studs changed nothing.
- After the fix: also nothing; the honest buys at 4.0 and 7.7 studs work.

Studio can't run an executor's `fireproximityprompt`. So the "before" side never showed the exploit working, and the guard is proven by the direct call plus the code review: every server `Triggered` handler is guarded, and WorldDiscovery uses its own `canReach`.

### Other checks

| # | Check | Result | Evidence |
|---|---|---|---|
| 3 | Solo downed with an ally at 81 studs; the revive completes | PASS | 0.0 s: downed, "bleedout 3s". 1.4 s: Player2 starts the revive. 3.0 s: "bleedout held: a revive is in progress". 4.5 s: "revived", HP 36. (First try: the revive was rejected as out of range because the client-side teleport hadn't replicated; that was a test artifact, so the server moved Player2 on the retry.) |
| 4 | Ready-up on two runs in a row | PASS | Party Player1 + Player2, Player1 on the pad. Run A: "Waiting for Player2 (your party) - 20s" counts down, the run starts at 25.4 s. Run B: the same, again from 20 s, start at 25.4 s |
| 5 | Server boot log | PASS | `[Models] MISSING 1 of 49` (W5Half only). No "[Server] … FAILED", no "[Client] … FAILED". The only other warning is the old asset 203785492 |
| — | Leak fix (dodge table) and refund without pet bonus (a875061) | Code review only | Small and correct; not measured |

### Findings

- **A (Major, probably existing before this batch): the errand Find prompt never shows on the client.**
  - In the dev place (StreamingEnabled), with the Tamsin "basket" errand active, `ErrandFind` = "Basket" and the prompt Enabled on both server and client.
  - Standing 3.7 studs from `Find_Basket.Basket` there is no PromptShown, and InputHoldBegin does nothing.
  - A new local prompt parented to the same Basket part doesn't show either. A local test part 6 studs away shows its prompt normally.
  - So the problem is that part or its model (worth checking streaming / LevelOfDetail), not PromptGuard: the server never gets a trigger.
  - Players can't finish Find errands, so this needs BOB.
- **B (Minor):** the "Fan Volley" skill card shows a missing-glyph box before the name.
- **Note:** a modal card (Daily Reward) hides every prompt while it is open; that is by design.

## Errand Find diagnosis (fix/errand-find, 2-3.12)

| Build | Result |
|---|---|
| 19552db, first session (old Studio version) | Basket find prompt never shown. A fresh local prompt on the Basket part (RequiresLineOfSight = false) didn't show either; a local part 6 studs away showed its prompt |
| 97d9527 (after the Studio auto-update) | Checks 1 and 3: Enabled, 4.15 studs, parent Find_Basket.Basket, exists on the client, shown. Picked up and handed in (+20). Fan Volley shows 🏹 |
| 19552db again, new Studio version, Nell net errand | Checks 1 and 3: Enabled, 5.21 studs, parent Find_Net.Net, present, **PromptShown fired**, picked up (1/1). The beacon sat INSIDE the model (Find_Net.ErrandBeam) and still didn't block the prompt. **The first failure does not reproduce:** neither the beacon nor the view bookkeeping is proven as the cause; the most likely cause is environmental (old Studio build or session state) |
| 4d5d82f | Beacon in workspace.ErrandBeams at the spindle, the same tall glow. Shown, picked up (beacon gone), Ida hand-in +25, no beam left anywhere. Stray beam after a stream-out: **NOT TESTED**. StreamOutBehavior = Opportunistic, radius 1024; the find model was still the same instance after 30 s at about 1,600 studs |

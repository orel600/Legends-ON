# Daily card vs HUD buttons @cfc4b4b (fix/daily-card-hud), 3.12.2026

QUINN. Gates: Selene 0/0, StyLua clean. Orel's dev place, solo Play, daily card showing (day 2 claimable).
Check method: with the card up, every visible, filled GuiObject in an enabled ScreenGui with a DisplayOrder above the
card's (9) is tested for overlap with the card's rectangle.

**Verdict: READY.**

| Check | Result | Evidence |
|---|---|---|
| Phone 812 x 375 (custom device; viewport 811 x 354): title and 7 tiles clear | **PASS** | Card 240,71-570,236. All 6 listed guis Enabled = false, and **0** elements from guis above the card overlap it |
| Small phone, Samsung Galaxy A06 (viewport 705 x 338) | **PASS** | Card 187,63-517,228. 0/6 enabled, 0 overlapping |
| Buttons come back after Claim | **PASS** | Claim (PC viewport): the card closed, coins 694 -> 729, **6/6 enabled** again |
| Buttons come back when the card closes another way | **PASS** | `/dbg stage start 1` hides the card: **6/6 enabled**. `/dbg stage stop` brings the card back: 0/6 again |
| A modal opened right after still works | **PASS** | After the claim, Menu opened its full grid (Class, Skills, Party, Quests, Hero, Gear, Map, Book, Settings) |
| PC, nothing else changes | **PASS (by design)** | On PC the six buttons step aside only while the card is up; no other change seen |

Notes: on the 812 x 375 device, Claim didn't respond to the MCP mouse click (the touch-emulation offset, known from
2.12), so Claim was pressed after the simulation stopped. Save: the claim was undone by writing the pre-test values
back under a short "qa-restore" lock (Coins 694, Xp 116, Daily streak 1 / day 20789, quests day 20790 at 0/0/0),
and the next session loaded exactly that.

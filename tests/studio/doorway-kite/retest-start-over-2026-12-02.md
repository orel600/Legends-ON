# Test: fix/start-over @3814a57 (2.12.2026)

QUINN. Orel's dev place, Studio multiplayer sessions on **test keys player_-1 / player_-2 only**, snapshotted
first and restored at the end (Coins 25, LastClass Warrior / Tank, TutorialStep 1, lock nil). Gate: rojo build
OK, StyLua OK, Selene 0/0. Diff read: server-side token, one use, 20 s, re-checks everything on confirm. Only
the PlayerData store exists (no other DataStore to reset).

| # | Item | Result | Evidence |
|---|---|---|---|
| a | Row in Settings after load | **PASS (desktop) / NOT TESTED (phone layout)** | `StartOverAllowed` true for both players; Settings shows "Fresh save · Start over" (capture). Phone layout not run: no Device Simulator in a multiplayer session; it is the iPhone checklist's job |
| a2 | **Bug: from the TITLE SCREEN's Settings the card never shows** | **FAIL (minor)** | Title screen → SETTINGS → Start over: the server issues a token, but the `StartOverCard` ScreenGui is `Enabled = false` while the title screen is up (the title screen hides the HUD guis). The Settings panel closes and nothing appears. After PLAY the same click opens the card. Fix: either keep StartOverCard out of the title-screen hide list, or hide the row on the title screen |
| b | "Keep my save" does nothing | **PASS** | Card closed; both players still in; record unchanged (Coins 25, Warrior) |
| c | Confirm, then rejoin = fresh | **PASS** | Real clicks: Start over → "Yes, erase my save" → `[StartOver] Player1 (-1) reset their save to the template`, kicked. Record: Coins 0, Level 1, Xp 0, LastClass "", Gear/Perks/Pets empty, TutorialStep 0, Collection (Legends Book) empty, Story/Errands/Quests/Daily blank, lock nil. Rejoin (new session): Level 1, Coins 0, Xp 0, LastClass '', TutorialStep 0 |
| d | Confirm after 20 s | **PASS** | Hand-fired: Ask → Token (20 s); Confirm with it 21 s later → "That expired. Open it again." (`token expired`); nothing erased |
| e | During a run | **PASS** | Stage running (Pause): Ask → "Not while a run is going…" (`a run is in progress`) |
| f | Enabled = false | **NOT TESTED (code read only)** | Needs a code change to flip; I don't change src. Code: `permitted()` returns false first when `Enabled` is false, the row's visibility comes from the attribute set by `permitted()`, and Ask/Confirm both re-run it |
| g | Two clients, reset one | **PASS** | Player2 stayed in the session with Coins 25 / Level 1 / Tank and its own lock while Player1 was reset |
| h | Another account must NOT see the row | **NOT TESTABLE in Studio** | `permitted()` returns true for everyone when `RunService:IsStudio()`, so every Studio client sees it by design. Needs a live check (a non-owner, non-Nir account on the published place). Also worth checking: whether Team Test servers count as Studio |
| — | Forged confirm | **PASS** | Player2 fired Confirm("00000000-forged-token") → refused; a 200-char token → dropped by the validator (no reply); nothing erased |

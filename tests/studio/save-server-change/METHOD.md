# Method: "the save survives a server change" (Playable gate)

QUINN, 2.12.2026, for the memo `docs/memos/first-outside-players.md` (Playable milestone).
Code under test: `src/server/Services/PlayerData.luau` (session lock) on `integrate/unify-1202`.

## What the gate means

A player plays on server A and then lands on server B. Their progress must be there, and the two
servers must never both write it. The cases:

- they leave A and join B later;
- they hop quickly, while A is still saving;
- A crashed without saving;
- B takes them over while A still thinks it owns them.

## Why Studio can't test it head-on, and the workaround

- Every Studio test server has `game.JobId == ""`. So two Studio servers look like the **same** server to the
  lock (`heldByOtherServer` compares jobIds), and a real clash can't happen.
- Publishing or Team Create (real servers, real JobIds) is not allowed without Orel.
- **Workaround:** the lock is plain data in the record:
  `{ version, data, lock = { jobId, time } }` in DataStore `PlayerData_v1`, key `player_<UserId>`.
  Writing a lock with a jobId that is not `""` (`"QA-OTHER-SERVER"`) makes the game see a real
  second server. Every server-to-server case below then becomes a script.

## Rules

- Only the Studio multiplayer test keys `player_-1` and `player_-2` (Player1 and Player2 in
  `ExecuteMultiplayerTestAsync`, recipe `tools/studio-multiplayer-test.md`).
- **Never solo Play** in this test: solo Play loads Orel's own key.
- Step 0 snapshots both records. The last step writes them back exactly. Nothing else is touched.
- No place save, no publish. DataStore writes go only to those two test keys.

## Cases (expected result from reading the code)

| # | Case | Setup | Expected |
|---|---|---|---|
| C1 | Normal server change: leave A, join B | Seed `player_-1` with `Coins = 4321`, no lock. **Server A:** Player1 joins, picks Archer (`CoreRemotes.KitSelect`), then the test ends (BindToClose saves). **Server B:** a new session; Player1 joins | Record after A has `Coins 4321`, `LastClass "Archer"`, `lock nil`. On B Player1 loads with `Coins 4321` and `LastClass Archer`, no kick |
| C2 | Fast hop: A still holds the lock and releases it a few seconds later | Seed a fresh foreign lock (`time = now`). The server DM releases it 6 s after Player1 appears | The load waits (`LockWaitAttempts 5 × LockWaitSeconds 3`), then succeeds with the data intact, no kick |
| C3 | A crashed a moment ago (fresh foreign lock, never released) | Seed a fresh foreign lock and leave it | Kick after about 12 s with "Your data is still open on another server…". The record is unchanged and the foreign lock is still there |
| C4 | A crashed about 5 min ago (lock nearly expired) | Seed a foreign lock with `time = now - 295` | Locked at first, taken over once it is 300 s old, within the wait window. No kick |
| C5 | B took the player over while A still runs (stolen lock) | Player2 is on A. The server DM writes a foreign fresh lock plus marker `Coins = 999` into `player_-2`, then waits up to 65 s for an autosave | A warns `lost session lock`, kicks Player2, and does **not** overwrite: the record keeps `Coins 999` and the foreign lock |

Out of reach in Studio, marked NOT TESTED: real JobIds on real Roblox servers, and teleports. The
phone checklist (`tests/manual/iphone-checklist.md`) covers a real leave-and-rejoin once issue #83 gives
access.

## Scripts

Note (measured 2.12): the Edit DataModel is refused DataStore access ("Access forbidden"). So run every helper
in the test **server** window. Snapshot before any player loads the key, and restore after the players leave.
`save-lock.edit.luau` (written for Edit; paste its functions into the server window): `_G.qaSnap()`, `_G.qaSeed(userId, patch)`, `_G.qaRead(userId)`,
`_G.qaRestore()`. `seed-release.server.luau` (test server DataModel): helpers for C2 and C5.
Results: `results-<date>.md` in this folder.

# Studio multiplayer test (no clicks)

How the Studio lock holder runs a 1 server + N client playtest from Studio MCP alone,
without anyone opening the Test tab. Verified 14.11.2026 by QUINN on the dev place
(placeId 108001518232213) with feat/player-data @b49c226.

Source: `StudioTestService` engine docs
(https://create.roblox.com/docs/reference/engine/classes/StudioTestService.md).
`start_stop_play` only starts a single Play Client session; it has no multi-client option.

## Rules

- Hold the Studio lock. Rojo must already be synced; never sync while someone else is in Team Create.
- Test code only. Never save the place, never edit instances in the Edit DataModel.
- Max 8 clients per session, one session at a time per Studio.

## Steps

1. **Find the edit window:** `list_roblox_studios`. The edit window has a name with the placeId.
   Test windows appear later with `name: null`.

2. **Start the session** (`execute_luau`, `datamodel_type: "Edit"`, edit window id).
   `ExecuteMultiplayerTestAsync` needs plugin security (execute_luau has it) and yields until
   the test ends, so spawn it:

   ```lua
   local STS = game:GetService("StudioTestService")
   task.spawn(function()
       local ok, res = pcall(function() return STS:ExecuteMultiplayerTestAsync(2, "qa") end)
       print("multiplayer test returned ok=" .. tostring(ok) .. " res=" .. tostring(res))
   end)
   return "spawned"
   ```

3. **Find the server window:** call `list_roblox_studios` again after ~10 s. The new `null`-name id whose
   `get_studio_state` shows `Play` with a `Server` DataModel is the server.

4. **Add the players (quirk):** in our tests the clients created at launch never joined
   (`Players:GetPlayers()` stayed 0, the same in a session started by hand from the Test tab).
   Add them from the server instead, one at a time; each joins in ~12 s:

   ```lua
   -- datamodel_type "Server", server window id
   game:GetService("StudioTestService"):AddPlayers(1)
   local t = 0
   while #game:GetService("Players"):GetPlayers() < 1 and t < 40 do task.wait(1); t += 1 end
   return #game:GetService("Players"):GetPlayers() .. " players after " .. t .. "s"
   ```

   `AddPlayers` only works in a session started by `ExecuteMultiplayerTestAsync`. In a session started
   from the Test tab it errors with "can only be called from the server DataModel of a running Studio test session".

5. **Read every window:** each client gets its own id in `list_roblox_studios`. Use
   `get_console_output` and `execute_luau` (`datamodel_type: "Client"`) per id. Players are named Player1, Player2...

6. **Same-instant actions on two clients:** tool calls run one after another. To act at the same
   moment, schedule the first client with `task.spawn` and an absolute `workspace:GetServerTimeNow()`
   target, store its result in a runtime attribute on `LocalPlayer`, then run the second client
   blocking on the same target and read the first one's attribute afterwards.

7. **Make one player leave** (client window):

   ```lua
   local STS = game:GetService("StudioTestService")
   if STS:CanLeaveTest() then task.delay(0.5, function() STS:LeaveTest() end) end
   ```

8. **End the session** (server window): `game:GetService("StudioTestService"):EndTest("done")`.
   This also ends a stuck session started from the Test tab. Check `list_roblox_studios` shows only the edit window again.

## Known gaps

- The server log closes with the session, so leave lines printed during shutdown are not readable afterwards.
  To see them, read `get_console_output` on the server right before `EndTest`, or make the players leave first.
- DataStores are not reachable in Studio until API access is enabled for the place (PlayerData runs in memory mode).

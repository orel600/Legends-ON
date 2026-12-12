# Engineering and project operations — retained owner rules

TOOLS ON OREL'S PC
- Always use the agent-desktop skill (vercel-labs, at ~\.claude\skills\agent-desktop, CLI agent-desktop) for desktop/UI work on Orel's PC. Target Studio with --window-id from list-windows. Headless by default; --headed only when needed. Never close-app --force or launch --cdp. Studio Play/Stop stays with Studio MCP. Don't read or report unrelated window titles.
- Check agent-desktop for updates during each evening update (npm view agent-desktop version vs installed). If newer, tell the coordinator; Orel runs the update command.
- Rojo auto-reconnects (autoReconnect on). After a Studio crash, the PC operator relaunches Studio by command line.

GIT FLOW
- One shared branch: main (PR #131). Pull before every push.
- Work on branches; QUINN tests; only READY branches merge (--no-ff); run rojo build, stylua --check src, selene src before pushing.
- Every push to main saves Nir's group test place. NEVER put "[publish]" in the head commit message of a push.
- Rollback is git revert, never reset.

ROBLOX
- Shared Roblox community/group: LegendsOn (1009357979). New assets upload to the group (Creator = LegendsOn) so they work in the group's test place. Orel's place 108001518232213 (universe 10776313596) is now owned by the group.
- ModelSwapConfig.HeroVisuals is all false: classes stay plain R15 until their clips are uploaded to the group and pass a phone check.
- Asset permissions: assets owned by one account do not load in another account's place. Check before assuming a model is broken.

PLAN (docs/memos/first-outside-players.md)
- Milestones, in order: Playable, Progression, Retention, then 5 outside players. Orel and Nir set the dates; there is no team deadline (owner decision 2026-12-05: quality over dates, nothing ships below the bar). The earlier dated targets are history: see ../HISTORY.md.
- No outside players before Retention; Orel + Nir play 15 min weekly "as new players" and send 3 lines.
- Evening update every day ~20:00: merge Nir's progress, merge READY branches, push, publish to the test place, check agent-desktop updates, Hebrew summary to Orel.

WHERE THINGS ARE
- docs/GAME_RELEASE_CHECKLIST.md, docs/project-state.md, docs/repo-map.md
- Design: docs/concept/ (archer-kite-fix-options, kit-timings-final, quest-pool-v2-brief, stage23-balance-notes, armour tiers)
- Art: docs/art/ (import-manifest.md, art/import/sort_and_verify.luau)
- Tests: tests/studio/ (QUINN's results per day)


Nir animation requests follow the authorized ARI/operator workflow; reply with group asset IDs. Free concepts use existing Gemini Nano Banana references first. Keep generated outputs outside repo until branch integration. Do not interrupt Warrior Basic Combo or modify W10 without approval. Preserve all existing nonconflicting engineering rules.

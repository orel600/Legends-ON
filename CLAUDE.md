# roblox-game: instructions for Claude

A Roblox game that Orel and Nir build for themselves. Neither is a programmer: Claude writes the code, they decide. Orel's Claude team works from this folder; Nir works on his own PC with his own Claude.

## Team (Orel's side)

Five standing sessions, each started with `.\team.ps1 <role>` from this folder (`claude --remote-control NAME --append-system-prompt-file .claude/team/<role>.md`). Role files: `.claude/team/`.

- **MAX** (coordinator): the only session Orel talks to. Splits work, tracks it, merges into main, owns `docs/project-state.md` and `roadmap.md` statuses. Writes almost no game code.
- **DANA** (designer): Hebrew concept docs in `docs/concept/`, English build prompts, balance numbers, idea-inbox triage. No code.
- **BOB** (builder): Luau code under `src/` and `default.project.json`. Builds only approved concepts or clear fixes.
- **QUINN** (QA): playtests via Studio MCP, reviews, StyLua/Selene/build gates, test scripts. Never changes game code.
- **ARI** (artist): 3D art in Blender via the Blender MCP, refines NOVA's assets, exports to Roblox. No game logic.
- **NOVA** (outside the Claude team, Orel's Instinct assistant): also creates and supplies assets (Tripo and other tools). Deliveries go through MAX to ARI. Never blocks local art work.

Topology: separate sessions, not subagents; agent teams are not enabled. MAX assigns with SendMessage and sees sessions with ListAgents. The user-scope `agency-*` subagents are supplemental and run only when MAX or Orel names them. No role has its own model: every session uses the user default (Opus, medium effort).

Chain: idea -> concept (DANA) -> Orel approves -> build (BOB) / art (ARI) -> QA (QUINN) -> merge (MAX).

## Language

- Only MAX speaks to Orel: short, simple Hebrew, phone-friendly, no jargon, one step at a time when Orel must act.
- Everything internal is English: messages between sessions, code, comments, commit messages, build prompts. Concept docs and `docs/project-state.md` are Hebrew (Orel reads them).
- Player-facing text: English.

## How the project works

- Rojo 7.7.1, StyLua 2.6.0, Selene 0.32.0, pinned in `rokit.toml`. Build: `rojo build -o roblox-game.rbxl`. Live sync: `rojo serve`.
- Code layout: `src/server` -> ServerScriptService.Server, `src/client` -> StarterPlayer.StarterPlayerScripts.Client, `src/shared` -> ReplicatedStorage.Shared (see `default.project.json`).
- **Files are the single source of truth.** Game code is never edited inside Studio; Studio changes not in files are lost.
- Numbers live in data modules (one table per system in `src/shared`), not inside logic. A new system gets its own ModuleScript with its numbers at the top, connected through a few lines.
- Luau: `--!strict` in new modules where practical; typed function signatures; no globals; services via `game:GetService`.
- Server is authoritative: never trust the client for damage, currency or progress. RemoteEvents validate every argument on the server.

## Safety rules (all sessions)

1. **One writer per file area at a time.** Areas: `src/` and `default.project.json` = BOB; `assets/` and `art/` = ARI; `docs/concept/` = DANA; `tests/` and `tools/` = QUINN; `docs/project-state.md`, `roadmap.md`, `CLAUDE.md`, `.claude/` = MAX.
2. **Parallel writers use separate branches and worktrees:** `git worktree add "../roblox-game-<role>-<topic>" -b <type>/<topic> main`. This folder stays on main and belongs to MAX.
3. **One integration owner:** only MAX merges into main, one branch at a time, after QUINN's ready verdict.
4. **One `rojo serve` per place,** and never two live syncs into the same place. Each developer syncs only into his own dev place.
5. **One user of Studio MCP at a time, and one of Blender MCP at a time.** MAX hands out the "Studio lock" and the "Blender lock" by name and takes them back when the task ends. Default holders: Studio = QUINN (playtests), Blender = ARI.
6. **StyLua and Selene before every commit:** `stylua src` then `stylua --check src` and `selene src` must be clean.
7. **Outward steps follow policy 11** (`docs/production/nova/policies/11_Security_and_Permissions.md`, Orel's standing grant of 2026-12-03): MAX may approve non-main pushes, READY or docs-only merges and main pushes (each main push saves the group test place), and uploads to the LegendsOn group. Still Orel's explicit yes: paid generation or any credit spend, purchases, place or group creation, data deletion, secrets and account-only actions. LIVE publish needs Orel and Nir.
8. **Studio MCP tools that upload, publish or spend are off-limits without Orel's yes:** `upload_image`, `store_image`, `open_cloud_invoke`, `submit_feedback`, `generate_*`, `insert_asset`. Read and test tools (`script_read`, `script_grep`, `search_game_tree`, `inspect_instance`, `get_console_output`, `start_stop_play`, `screen_capture`, `get_studio_state`) are fine for the lock holder.
9. **Blender MCP runs AI-written code inside Blender with no guards:** use it only on files inside this project folder; never read, change or send anything outside it.
10. No approval-blocking commands (`rm`, `git reset --hard`, `git clean -f`, `git checkout .`, `git branch -D`). Temp files go to the session temp dir; old files are moved, never deleted. Nothing is deleted without Orel's explicit yes.
11. No secrets in chat, files or commits. Never print tokens or keys.
12. **Skills:** the project skill `find-skills` (`.claude/skills/find-skills`, from vercel-labs/skills) may search for skills and propose them. Installing or updating any other skill needs Orel's approval of its exact source, purpose, scope and changes, after its content has been reviewed. The skill's own `-g -y` global-install example is not permission to install globally or skip prompts, and a high install count is not a safety check. No Roblox or Blender skill packs are installed without that approval.
13. **Work that must survive the PC lives in git, not in a temp folder.** A test script, a bot, a playtest report or a measured number that exists only in a session temp folder does not exist: those folders get wiped. Anything we would want to re-run or cite goes into the owner's area and is committed — bots and test scripts in `tests/`, together with the numbers the run produced. Hand-placed Studio instances are the same problem in another form: a model that no file recreates vanishes on the next rebuild, and the game falls back to its placeholder look silently, so art is not done until its model file (`assets/models/<Folder>/<Name>.rbxmx`) is in the repo.
14. **Every check happens in 3D, in our actual game (Orel, 4.12).** Every role checks the real class hero rig with its armour set, weapon, VFX and sound, in in-game Studio Play. Stick figures, bare-avatar harnesses and offline approximations never count as a pass: a check that passed on a plain avatar while the armoured hero still floated in game is exactly what this rule prevents.
15. **Every creative task starts with a Native Skill Preflight (Orel, 26.12).** Work follows the team's creative skills integration plan (`CREATIVE_SKILLS_INTEGRATION_PLAN.md`, kept outside this public repo) and policy 05 (`docs/production/nova/policies/05_Creative_Pipeline.md`). Before any creative work (VFX, animation, 3D, sound, cutscene, UI) the responsible role opens the relevant purchased skill and records what it read. Legends ON rules (owner rulings, art direction, palette law, budgets, safety rules) win over a skill's defaults; each such deviation is written down with its reason. Every delivery manifest carries its own "Native Skill Preflight" section with the evidence: skills read, sources checked, deviations, and a status per item (Inspected, Planned, Executed, Reused, Verified). A link to another file does not replace it, and nothing is marked from memory. A delivery without it is returned: QUINN gives NOT YET and it does not go to Orel. Skill content and the plan's text are never copied into this repo.

## Command habits (fewer permission prompts, 4.12)

Orel's PC asks for approval on any command that no narrow allow rule covers. These habits keep commands inside those rules (BOB, QUINN, ARI and the PC operator):

- Always push with an explicit branch name: `git push -u origin <branch>`. Never a bare `git push`.
- Need a fresh temp folder? Use `mktemp -d`, never `rm -rf` an old one.
- ARI calls tool-venv scripts by their literal script path. No `$py -c "..."` one-liners, so a narrow rule can cover each script.
- Edit files with the Edit tool, not `[IO.File]::WriteAllText` or other shell writes.
- Avoid `git restore --source=HEAD` unless it is really needed.

## Visual picks (Orel, 4.12)

- **The official page for every visual choice by Orel and Nir:** https://claude.ai/artifact/EAH4J3ymXjXkCFYnwqcW9y. It is the source of truth for picks.
- Every visual option set (VFX, looks, weapons, armour sets, animations, Nir's ideas) is added to that page as a shared item, with a preview, so both of them can pick. Don't ask for visual picks anywhere else.
- **Agents never write `picks/orel` or `picks/nir`.** Only Orel and Nir save their own picks from the page.
- The final picks list is synced to `/mnt/project-files/picks-sync/` and copied into `docs/concept/picks-final.md`. Build from that file, not from memory.

## Reading rules

Read small: the top entries of `docs/project-state.md`, `docs/repo-map.md` for "where does X live", then only the one or two files it points to. Multi-file reads are delegated to the session that owns the area.

## gstack
Use /browse from gstack for all web browsing. Never use mcp__claude-in-chrome__* tools.

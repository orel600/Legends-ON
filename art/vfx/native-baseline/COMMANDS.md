# Commands run: vfx-designer native baseline (2026-12-13)

Machine: Orel's PC. Skill source: `%USERPROFILE%\.claude\skills\vfx-designer` (user-scope install).
The filming tools write their calibration file inside the skill folder (`scripts/tools/viewport_<place>.json`, from rec.py), so I ran everything from a **copy**:
`C:\Orel claude\scratch\vfx-baseline-2026-12-13\vfx-designer` (cwd for every command below).
Original package: SHA-256 of all 332 files taken before and after; identical (`logs/original_skill_sha256_before.txt` / `_after.txt`).

Two Studios were open (the existing MeteorV4Game.rbxl, untouched, and the scratch place), so every command ran with `STUDIO_NAME` set, as the skill's docs require.
Full stdout/stderr of each command: `logs/`.

## Run 2: the real Studio "Baseplate" template (template id 95206881, opened via Studio MCP open_place; place name "Place2", unsaved). THE BASELINE.

| # | command | exit |
|---|---|---|
| 1 | `STUDIO_NAME=Place2 python scripts/build.py --kit eclipse --film` | 0 |
| 2 | `python scripts/tools/window.py show` | 0 |
| 3 | `node scripts/studio.mjs play` (then waited 14 s) | 0 |
| 4 | `node scripts/studio.mjs state` (Play, Client+Server) | 0 |
| 5 | `python scripts/tools/window.py size 2200 1340` (capped by the screen to 1940x1100) | 0 |
| 6 | `python scripts/tools/film.py marker` | 0 |
| 7 | `python scripts/tools/rec.py calibrate` (viewport 1593x832) | 0 |
| 8 | `python scripts/tools/film.py camera eclipse` | 0 |
| 9 | `python scripts/tools/shoot.py V 6.5 ../takes/run2/eclipse --times 0.2,0.4,0.8,1.2,1.6,1.9,2.2,2.4,2.6,3.0,4.0,5.5` | 0 |
| 10 | `python scripts/tools/qa.py motion ../takes/run2/eclipse/V.mp4 --until 6.5` | 0 (WARN) |
| 11 | `python scripts/tools/qa.py picture ../takes/run2/eclipse/V.mp4` | 1 (FAIL) |
| 12 | `python scripts/tools/qa.py picture ../takes/run2/eclipse/V.mp4 --at 2.66` | 1 (FAIL) |
| 13 | `python scripts/tools/qa.py picture ../takes/run2/eclipse/V.mp4 --at 2.75` | 1 (FAIL) |
| 14 | `node scripts/studio.mjs stop` | 0 |
| 15 | `python scripts/tools/window.py max` | 0 |
| 16 | `STUDIO_NAME=Place2 python scripts/build.py --kit blaze --film` (same place, after Eclipse) | 0 |
| 17 | Lighting/Workspace check via `node scripts/studio.mjs luau ../chk4.luau Edit` (no Eclipse leftovers) | 0 |
| 18-23 | `window.py show`, `studio.mjs play`, `studio.mjs state`, `window.py size 2200 1340`, `film.py marker`, `rec.py calibrate` | 0 each |
| 24 | `python scripts/tools/film.py camera ultshots` (the Blaze move sheet's camera) | 0 |
| 25 | `python scripts/tools/shoot.py V 16 ../takes/run2/blaze --times 0.5,1.3,1.85,2.1,2.6,3.1,3.98,4.3,4.78,5.1,7.0,12.0` | 0 |
| 26 | `python scripts/tools/qa.py motion ../takes/run2/blaze/V.mp4 --until 16` | 0 (WARN) |
| 27 | `python scripts/tools/qa.py picture ../takes/run2/blaze/V.mp4 --w 320` | 0 (PASS) |
| 28 | `python scripts/tools/qa.py picture ../takes/run2/blaze/V.mp4 --w 320 --hue 0,75` | 0 (PASS) |
| 29 | `node scripts/studio.mjs stop`, `window.py max` | 0 |

## Run 1: a hand-written Baseplate .rbxlx (INVALID as a baseline, kept as history)

Place: `scratch\vfx-baseline-2026-12-13\place\VfxNativeBaseline.rbxlx`, written by me (Baseplate part + grid Texture + SpawnLocation), opened with
`RobloxStudioBeta.exe -task EditFile -localPlaceFile <file>`. It lacked the template's Lighting children (Sky, DepthOfField), so the stage rendered with a bright blue sky. I then switched to the real template (run 2).

| # | command | exit |
|---|---|---|
| 1 | `STUDIO_NAME=VfxNativeBaseline python scripts/build.py --kit eclipse --film` | 0 |
| 2 | window.py show / studio.mjs play / state / window.py size / film.py marker / rec.py calibrate / film.py camera eclipse | 0 each |
| 3 | `python scripts/tools/shoot.py V 6.5 ../takes/eclipse --times 0.2,...,5.5` | 0 |
| 4 | `qa.py motion ... --until 6.5` WARN (0); `qa.py picture` FAIL (1); `--hue 0,75` FAIL (1); `--at 2.33` FAIL (1); `--at 2.40` FAIL (1) | |
| 5 | `studio.mjs stop`; save_place (local file); close_place | 0 |

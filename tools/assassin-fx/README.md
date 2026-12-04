# assassin-fx: the picked Assassin attacks, recorded from the sample

Orel (4.12): every picked attack goes into the game 1:1 like the samples, with no differences ("why not just
record it?"). This folder records the sample's own drawing code, effect-only, into Roblox flipbook sheets,
played by `src/client/VFX/AssassinFX.luau` (tunables in `AssassinFXConfig`, generated data in
`AssassinFXSheets`).

The sample: Assassin AS1-AS7, style C ("shining blade"), set crimson, dagger C, look 2 "Neon Toon" (picks page
section 13), the code in `art/vfx/class-preview-3d` on branch `claude/project-thread-ot3xmq` at `a110dbe`
(`assassin.js`, `engine.js`, `toon.js`). Its final clips with sound: `/mnt/project-files/sfx-picked/final/AS<n>.mp4`.

## Steps

1. Check out the sample code (e.g. `git worktree add ../preview a110dbe`), and in its
   `art/vfx/class-preview-3d` add `a/` (copies of `assets/char/*/*.fbx`) and the link `ac -> ../../../assets/char`.
   `npm i three@0.170.0` somewhere and point `THREE_NM` at its `node_modules`.
2. `node render_fx.cjs <preview dir> <render dir>`: per move and per view, 30 fps, a black-backdrop and a
   grey-backdrop pass of every frame, plus `meta.json` (anchor pixel, pixels per unit, and the sample's own
   per-frame grading and camera numbers). `fxpatch.js` is appended to the served `engine.js` (the sample file
   is not changed): `renderFx()` = `renderCard()` with the hero, enemies, floor and wall hidden, the camera held
   still, the full-screen grading neutral (recorded instead). The blade trails are left out
   (`assassin.js` `bladeTrails` is a no-op while recording): they are live Trails on the in-game daggers.
   Views: `side` = the sample's own camera, `back` = behind the hero (fov 70, like the game's camera).
3. `python3 pack.py <render dir> <sheets dir>`: alpha from the two passes (so the Neon Toon black cores stay
   black over any backdrop), the phone lift (Nir: "too dark on a phone"; `LIFT` 1.15 on glowing colour,
   `ALPHA_GAMMA` 0.9, black cores untouched), crop, 1024 sheets, even frames first (the phone tier plays
   15 fps from the first half of the sheets). Output kept in `assets/fx/assassin/` (+ `layout.json`).
4. Sound: the sample's chosen cues (AUDIO_SOURCES.md "Chosen versions") as separate files,
   `art/audio/assassin-fx/AS<n>_windup.mp3` / `AS<n>_hit.mp3`, so they follow the game's clip timing (Orel 4.12:
   slower, longer motions). Their offsets against the move's hit (AssassinFXConfig.Cues) were measured from the
   final mixes by cross-correlation.
5. Upload the sheets (as images: use the IMAGE id) and the 14 sound cues to the LegendsOn group, write
   `ids.json` = `{"<file name>": id}`, then
   `python3 gen_luau.py assets/fx/assassin ids.json src/shared/Config/AssassinFXSheets.luau`, then `stylua src`.
   A move with a missing sheet id is not owned by AssassinFX (the old look plays) until it is uploaded.

## In game

Each action's clip is synced so the sample's hit lands on the action's Active state (AssassinFXConfig.Sync): the
build-up plays whole, stretched or squeezed to the windup (at most MaxCatchUp x), and after the hit the clip plays
at Pace (1/1.2, ARI's natural pass), snapped to the hit again when the state goes Active:
the four stabs walk one clip (stab N = the sample's stab N; a broken chain fades out), Backstab starts with the
charge, Shadow Step holds its afterimage until the ambush hit (the next direct hit within 3 s), the rest start
at windup. The billboard is pinned on the target (or the hero's start for Smoke and Latch), sized by
`UnitStuds`, and uses the recording closer to the player's camera, mirrored to the hero's facing.

Venom's poison status on monsters and its spread on a kill are rebuilt in the set's colours (AssassinFXConfig.Poison;
ClassSkillFX's old green bubbles and darts are skipped once AS6 is owned).

# mage-render: the picked Mage moves, frame by frame from the sample's own code

Orel 4.12: the game shows exactly the samples (MG1-MG8 A, MG9 A, set frost, anime = neon toon look,
the Mage's hover motion), with the picked sounds. Nothing is redrawn: the sample's code
(`art/vfx/class-preview-3d` on the class previews branch: engine.js, mage.js, motion.js) renders every
layer, and the game plays the frames (`src/client/VFX/MageFX.luau`, data in `MageFXData`, numbers in
`MageFXConfig`).

1. Check out the previews branch (claude/project-thread-ot3xmq or later) and link the rigs into its
   `art/vfx/class-preview-3d/a/` (assets/char/*/char_*.fbx) and `ac` -> `assets/char` (armour).
   `npm i three@0.170.0` somewhere for the `/three/` import map.
2. `node render.cjs <preview dir> <node_modules> <frames dir> all` -> per move: caster / target layer
   frames over black and over white (+ empty reference pair) and meta.json. The page is instrumented,
   not edited: the hero, weapon, armour, enemies, ghosts, floor and wall go to a hidden camera layer;
   the orbit camera becomes a fixed, level chase camera behind the caster (jobs.json), framed per layer
   with a lens shift; the camera punch / kick / shake and invert frames are recorded, not drawn.
   A target move is split by distance ahead (the camera's near/far planes) into a caster layer and a
   target layer, so the game can put the target layer where the server puts the hit.
3. `node motion.cjs <preview dir> <node_modules> motion.json` -> the body motion per frame (levitation,
   glides, spins, lean, hide during the blink) and the afterimage alpha, from the sample's pose code.
4. `python3 pack.py <frames dir> <sheets dir> all` -> alpha from the black/white pair, cropped, packed
   into 1024x1024 sheets (>= 16 cells each) + layout.json. Sheets are kept in `assets/fx/MG/`.
5. Upload the sheets as LegendsOn group Images, fill `art/import/mage-fx-ids.json`, then
   `python3 gen_luau.py <sheets dir> motion.json <repo root> [<clip root dir>]` ->
   `src/shared/Config/MageFXData.luau`. A move plays in game only when all its sheets have ids; until
   then the old look stays. `<clip root dir>` defaults to `art/char/sample_moves/root` (ARI's natural-pass
   clips, art/sample-moves): each `Mage_MGn.json` adds the clip's root path + hide frames (Root) and Hit
   markers (ClipHits). When that clip plays the move (MageFXConfig.Clip.Ids), it carries the body and
   MageFX only moves the root along the path and hides her on the hide frames.

Known limits: the sheets are a picture of the 3D effect from behind the caster (the usual game view);
from far off-axis cameras they read as that same picture. Other set colours tint the frost sheets.

MG10 funny runes (a rare look of MG6): one recording per phrase,
`MG10_PHRASE="<text>" MG_STYLE=C node render.cjs <preview dir> <node_modules> <renders>/<Pnn> MG10`
(views side + top), then `python3 gen_mg10.py <renders> <repo root>` packs `assets/fx/MG10/<Pnn>/` and writes
`src/shared/Config/MageRunesData.luau` (ids from `art/import/mage-runes-ids.json`). MageRunesFX hands a
phrase to MageFX as a look (MageFX.addLook), drawn on the same world panels; its smash lands on MG6's big hit.
Studio QA: workspace attribute `MageRunesForce` = true (every MG6 cast) or 1-14 (that phrase).

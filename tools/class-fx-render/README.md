# class-fx-render: the picked 3D samples, frame by frame

Orel (12-04): the picked attacks go into the game 1:1 like the samples ("why not just record it?").
This folder renders the sample's own code (art/vfx/class-preview-3d, branch claude/project-thread-ot3xmq:
engine.js + <class>.js, look 2 = Neon Toon) into transparent sprite sheets for WarriorFlipbook.

1. Check out the looks branch somewhere, link the rig and armour files next to its dev.html:
   `a/` = every `assets/char/<class>/*.fbx`, `ac` -> `assets/char`. Install three into a folder and point
   `THREE_NM` at its node_modules (serve.cjs reads it).
2. `node bake.cjs <class-preview-3d dir> jobs_wb.json <bake dir>`: each job renders [t0, t1) of a move at
   30 fps with only the effect layers (hero, enemies, floor, wall, fog, grading, camera shake/zoom off;
   bloom on), once on black and once on white. Anchor (a 3D point, e.g. the target's chest) and the
   knight's height are projected to pixels.
3. `python3 matte.py <bake dir> <sheets dir>`: alpha = 1 - (white - black) / white bg, colour = black /
   alpha (so the look's black cores stay opaque and its glows stay soft), crop, pack <=1024 px sheets,
   mirrored copies, and layout.json with the WarriorFlipbookConfig numbers.

Jobs: `name, cls, move, style, look, t0, t1, anchor[xyz], feet[xyz], mirror, maxSheets`. For a combo cut,
t0 = the sample's hit time minus the game action's Windup, so frame 0 is the game's AttackStarted.

Screen post (the look's inverted frames, flashes, desaturation) is not in the frames: it is the
effect's Events (Invert, Pulse), played on the attacker's screen.
Sheets: assets/fx/WB/. Reference clip with the picked sound: /mnt/project-files/bob/WB-B-neon-reference.mp4.

Floor layers (Orel 12-04: ground effects lie ON the floor): a job with `"pass": "ground"` renders only the
floor layers (level decals/rings below 1.5 studs, beams and particles below 0.45) from a straight-down
`cam`; `"pass": "air"` renders the rest. The game plays the ground sheet flat on the floor (a spec's
`Ground`, WarriorFlipbook) with the air sheet's clock. Example: jobs_wb_ground.json.

Tank floor halves (12-04): `jobs_tank_ground.json` bakes TN1_Big, TN4_Slam, TN5_Throw, TN6_Quake,
TN7_Bulwark, TN7_Counter and TN8_Titan as `<Name>Air` (pass air, mirrored) + `<Name>Ground` (pass
ground, straight down from 34 studs, 46 for the wide TN4/TN6/TN8). Sheets: assets/fx/TN_floor.
TankFlipbookConfig.Split picks the halves once both are uploaded.

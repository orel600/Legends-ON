# Tank: every layer and beat -> its sound (2026-12-09)

Verified in the group test place: every row below was logged playing in Play (sound log per take) and is in the
film `tank_sfx_full.mp4`. sfx-designer steps for every new sound: brief/concept -> library search + probe sources ->
recipe.json -> render (3 variations) -> analyze (cheapness + mix checks) -> probe seams/gaps -> deliver roblox
(48 kHz mono OGG, -17 LUFS) -> group upload. Existing = the picked TN clip (Sounds) or an overhaul layer (Layers).

## Shared impact (every slam: finisher, Earth Breaker, throw, Quake, Bulwark cast, Titan landing)
| Layer (TankRune.impact) | Sound |
|---|---|
| flash, light, rune circle decals stamped | Stamp (+ the move's TN clip) |
| black cores (darkCore x2) | Core |
| dome (shell) | Dome |
| shock rings (2) | Ring (pass 2) |
| cross beams + X beams | Beam (pass 2) |
| spark burst | Sparks (pass 2) |
| rocks | Rocks (pass 2) |
| toon crown / spikes | Crown (pass 2) |
| light pillars + streak pillars | Pillar |
| glyph burst + orbit glyphs | Glyphs |
| late glyphs (+0.3) | Glyphs, quieter (pass 2) |
| drifting smoke (+0.35) | Smoke (pass 2) |
| inverted frames + post (own screen) | Invert |

## Small hit (combo 1-2 hits, block, counter, hook, every enemy struck)
flash/glyphs -> Glyphs; 2 rings -> Ring; beam -> Beam; sparks -> Sparks; core -> Core (all pass 2 except Glyphs).
Same key within 0.06 s plays once (several targets).

## Per move
| Move | Beat | Sound |
|---|---|---|
| Combo 1-2 | rod swing + trails + chains | Swing (pass 2, pitch per step) |
| | strike (hit or whiff) | TN1 clip + Combo layer (existing) |
| | landed hit | small hit set |
| Combo 3 finisher (TN1) | rod-head charge glow | Charge (pass 2) |
| | swing | Swing |
| | slam | TN1 clip led + TN1 layer + shared impact |
| Earth Breaker (TN4) | charge start | charge_rumble + Windup_TN4 layer (existing) |
| | rune circle glyphs appearing (8) | GlyphTick each (pass 2) |
| | pre-hit | PreHit TN4 (existing) |
| | charge glow, swing | Charge, Swing |
| | slam + pillar ring | TN4 clip + TN4 layer + shared impact + Pillar |
| Hook (TN5) | throw | TN5 clip (small) + TN5_Small layer (existing) |
| | chain beam / glyphs along it / lock circle | Beam / Glyphs / Stamp high (pass 2) |
| | latch | HookConnect heavy + layer (existing) |
| | pull | ChainPull (pass 2) |
| | arrive | HookArrive heavy (existing) |
| Throw (TN5) | charge glow, swing | Charge, Swing |
| | slam | TN5 clip + shared impact |
| Quake (TN6) | charge glow, swing | Charge, Swing |
| | slam | TN6 clip led + TN6 layer + shared impact |
| | square bars + corner pillars | Beam + Pillar |
| | enemies marked | GlyphTick (pass 2) |
| Bulwark (TN7) | cast | TN7 clip + TN7 layer + shared impact |
| | circle + 8 pillars held | ShieldHum loop |
| | counter blade | Beam (pass 2) + small hit + TN7 small |
| | shield down | GuardDrop, lower (pass 2) |
| Titan (TN8) | take-off | TitanJump (pass 2) + titan_spin + Windup_TN8 (existing) |
| | landing mark drawn | Charge, lower (pass 2) |
| | glyph swirl | Glyphs |
| | 4 lashes R/L | Lash x4 |
| | landing | TN8 clip + TitanLand + TN4/TN6 heavy + shared impact + marks |
| Guard (TN2) | raise | GuardRaise layer (existing) + GuardHum loop |
| | block | TN2 clip small + TN2_Small layer + small hit set |
| | release | GuardDrop (pass 2) |
| Parry (TN3) | parry | TN3 clip + TN3 layer + Stamp high + Invert + small hit set |
| | stun mark over attacker | GlyphTick + Glyphs |
| Locomotion | steps | surface step + tank_footstep + armour shift (Footsteps, existing) |
| | landing after a fall | louder lower step (Footsteps, existing) |
| | jump take-off | JumpOff (pass 2). Note: the game has JumpPower 0, so it never fires today |

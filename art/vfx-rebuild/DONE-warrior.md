# Warrior VFX rebuild: DONE checklist (2026-12-09)

Moves: WN3-WN6, Whirlwind, Battle Cry, Skyfall (WB basic combo excluded). Branch films: hero in Studio on the left (real hero, armour, weapon, sound; music muted), the
vfx-designer layer grid on the right (each of the five systems filmed alone).

## DONE checklist (Warrior)
- [x] VFX rebuilt on the five systems (particles, sprites/flipbooks, trails+beams, meshes+tween, post+light)
- [x] Studio-only solo switch: `ReplicatedStorage:SetAttribute("WarriorFXSolo", "particles"|"sprites"|"beams"|"meshes"|"post")`
- [x] Test bench (Studio only): `/dbg wfx special|charge|whirl|cry|skyfall|blocked|parry`
- [x] Sound: sfx-designer, real recordings only: art/audio/warrior-rune/realistic (real-recordings v3, audio_ids.json, LAYERS.md)
- [x] Animation: approved clips, rig-animator review; no hit-frame timing change
- [x] Meshes: blender-3d-modeler, uploaded to the LegendsOn group only
- [x] Filmed in game + 5 solo layer passes per take, composed grid films, every poster checked
- [x] Layer passes scanned: no speech bubbles, one dummy, no stray health bars
- [x] No damage / hitbox / range / cooldown change
- [x] Fix: Re-filmed from the side: armoured hero and one dummy both clear
- [x] Fix: WN5 guard: blocked hit framed on the guard

## Which skill built each layer
| Layer (Studio solo value) | Built with | Skill step |
|---|---|---|
| 1 Particles (`particles`) | vfx-designer | sprites from the bundled painted library, recoloured through the hero ramp (`sprites.py --library`), emitters driven from the move clock |
| 2 Sprites / decals / flipbooks (`sprites`) | vfx-designer | painted + code-drawn sprite families (rings, sigils, crescents, cracks), flipbook frames, decals |
| 3 Trails + beams (`beams`) | vfx-designer | tapered beam strips and blade trails (`Fire.ribbon` style curves) |
| 4 Meshes + tween (`meshes`) | blender-3d-modeler + vfx-designer | meshes modelled in Blender (toon crowns, rings, crescents, rocks, spikes), uploaded to the LegendsOn group; vfx-designer TweenService timing |
| 5 Post + light (`post`) | vfx-designer | ColorCorrection / Bloom / invert frames and small light pools |
| Sound (left take) | sfx-designer | real recordings only: recipe -> render x3 -> analyze (no cheapness WARN) -> deliver roblox (48 kHz OGG) -> group upload |
| Animation (left take) | rig-animator + Moon Animator 2 | the hero's approved clips, reviewed; no hit-frame timing change |
| Layer film (right panel) | vfx-designer | each system filmed alone in a black room with the Studio solo switch, autocropped per layer (frame grid) |

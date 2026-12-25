# Warrior V6: gates 6 and 7 evidence

Date: 2026-12-10. Branch `art/warrior-aaa` (not pushed). Warrior only. No gameplay number changed.

## Gate 6: sound (sfx-designer, ElevenLabs via Creative Claw)

- 19 ice / crystal / steel layers, 3 takes each, from ElevenLabs SFX v2 (57 credits, approved by Orel).
- sfx-designer mixed 9 sounds (8 moves plus block): 0 cheapness warnings, clean seams, phone loudness.
  Parry delivered at -16 LUFS.
- 27 OGG files uploaded to the LegendsOn group. Ids: `art/vfx/warrior-aaa/upload/sounds_v6.json`.
  Sources: `docs/art/warrior-v6/AUDIO_SOURCES.md`.
- Two in-game fixes, measured in Studio Play:
  - **The load wait.** A new Sound needed ~0.25 s to load even when cached, so every move sounded late and the early
    hits of the Parry, Charge Spin and Whirlwind wave 1 were cut.
  - **The fix.** One silent, never-played copy of every take now stays loaded in SoundService. After it, a sound is
    loaded on creation and playing within one frame (`WarriorStorm.luau`).
- Live recording with the game's own audio (music and ambience muted): 7 of 7 moves.
  - Every hit peaks within about 0.05-0.1 s of its clip marker.
  - Film: `creative-work/warrior-v6/vfx/V6_live_reel.mp4`.
  - The orange floor seen in some takes is the W10 creature's ground attack warning, not Warrior VFX.

## Gate 7: UI (ui-designer)

The hit text was re-cut for the V6 hero. It keeps the same sizes, timings and colour meanings.

**What changed:**
- Blackened steel tag.
- A silver trim line inside the cyan edge.
- On a finisher or ability hit, the cyan rune diamond from the V6 greatsword, which flashes ice white on the slam.
- Theme card: `WarriorHitTextConfig.luau`.

**How it was checked:**
- A/B in Studio Play against the Phase 5 version: `creative-work/warrior-v6/gate7/hit_text_AB.png`. V6 wins, because of
  the rune diamond (the blade's own motif) and the darker tag that sets off the cyan.
- Phone check on the Device Simulator Galaxy A06 (800x360, the tightest phone) during real play:
  `gate7/phone_800x360.jpg`.
  - The numbers read, and the Skyfall tag stays inside the safe area, clear of the buttons and the joystick.
- `sweep.py` was not run. It needs the `UIDesignerOpen` screen hook, and the hit text is a world BillboardGui, not a
  screen. Its device list was used by hand instead.

## Gate 7: cinematics (cutscene-designer)

The Skyfall look-up beat was checked frame by frame against the V6 falling sword: `gate7/skyfall_beat_sheet.jpg`.
- The view tips up 8 degrees while the sword of light falls (0.2-0.58 s).
- It is driven down on the Hit marker (0.6 s).

**Bug found and fixed.** The camera scripts build each frame from `camera.CFrame`, so the kicks and the beat piled up:
- One Skyfall left the view tipped up 43 degrees.
- Heavy kicks drifted the view a little each time.

Both now go through `CameraNudge`, which undoes the offset before the camera scripts run. Measured after: the view
returns to the exact starting pitch.

## Final QA

- **Regression.** `git diff e8efa901..HEAD -- src/server src/shared` shows changes only to:
  - armour mounts and model swap (visual);
  - animation ids, plus the Warrior's walk/run playback 0.84 (foot sync);
  - Storm assets;
  - FX and hit-text config.

  No damage, range, hitbox, cooldown, movement or other-class file changed. W10 is untouched.
- **Gates.** `stylua --check src`, `selene src` and `rojo build` are clean before every commit.
- **Studio state.** The class was set back to Tank after the phone check, and the device simulator was reset.

## Skill per layer

| Layer | Skill step |
|---|---|
| 19 sound layers | sfx-designer full mode, with ElevenLabs generation |
| Mix and seams | `sfx.render`, `sfx.analyze`, `sfx.probe seams` |
| Roblox files | `sfx.deliver roblox` |
| Hit text | ui-designer theme card, then a build, then an A/B capture and a device check |
| Skyfall beat and kicks | cutscene-designer kick spring and move beat, with frames photographed and measured |
| Films | vfx-designer `rec.py` / `shoot` / `assemble`, plus the Studio capture audio |

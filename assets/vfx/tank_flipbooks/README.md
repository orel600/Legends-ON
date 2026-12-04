# Tank flipbooks from Blender Mantaflow (ARI, 5.12.2026)

These are free: Orel declined the paid EmberGen. Each sheet is baked and rendered by `art/vfx/tank_flipbooks/mantaflow_flipbook.py`:

```
blender -b --factory-startup -P mantaflow_flipbook.py -- <slam|hook> <out>
```

That gives one transparent PNG per frame, which are then tiled with ffmpeg.

| Sheet | Grid | Frames | Size | Content |
|---|---|---|---|---|
| `TN8_SlamBurst_8x8_1024.png` (`TN8_SlamBurst_8x8.png` = 2048 master) | 8 x 8 | 64 @ 30 fps (2.1 s) | 1024 (128 px tiles) | TN8 Titan Slam landing: a hot flash and fire on frames 1-3, a void-purple shock ring (frames 1-8), rock chunks flung out, then a dust plume that rolls out and up and fades by frame 64 |
| `TN5_HookImpact_6x6.png` | 6 x 6 | 36 @ 30 fps (1.2 s) | 1024 (170 px tiles, padded) | TN5 hook impact: a short flash (frames 1-3), chain-snap sparks, a small dust puff that bursts out and fades |

**Frame order:** left to right, top to bottom.

**Alpha:** straight alpha, from Cycles with a transparent film.

**The ground:**
- The slam's ground line sits about 30 % up from the bottom of each tile, so a billboard should be anchored low.
- The hook puff is centred.

**Image size:** Roblox stores Images at 1024 px max, so use the 1024 versions. The 2048 is the master.

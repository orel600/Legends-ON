# Eclipse Descent layer: performance log (PC only)

Measured by the layer driver (`EclipseDescentDriver.client.luau`) on every take: RenderStepped frame time over the whole
6.5 s take, the layer's own instance counts, and the peak number of children under the kit's Fx folder.
Raw per-take lines: `perf_bench_raw.txt`, `../logs/bench.txt`, `../logs/daylight.txt` (search `Perf=`).

Machine: Orel's PC, Roblox Studio Play (Client), window 2200x1340 recorded with gdigrab at 60 fps.
**No mobile measurement was made. Nothing here says anything about phones.**

| | takes | avg frame ms | max frame ms | Fx children peak |
|---|---|---|---|---|
| A (kit only), benchmark | 10 | 16.66–16.67 | 18.40–19.10 | 23 |
| B (kit + layer), benchmark | 6 | 16.66–16.67 | 18.38–19.05 (one 28.93) | 40–46 |
| A, template daylight | 6 | 16.66–16.67 | 18.54–18.96 | 23 |
| B, template daylight | 6 | 16.66–16.67 | 18.26–18.96 (one 28.97) | 39–45 |

The 28.9 ms spike shows once per place, on the first B take after the layer is switched on (first use of the
SpriteDataLibDescent images and textures). Later B takes don't show it. It's a one-time load hitch; preloading the
descent textures would remove it (not done: no change outside the layer was in scope).

What the layer adds per cast (the same on every B take):
- ParticleEmitters: 18 (sky smoke, tendrils, pillar span bolts/bolt_forks, crackle marks)
- Beams: 10 (4 crimson seams + 4 black twins + 2 beam_lightning strands)
- PointLights: 5 (short crimson blinks)
- Fx.crackle calls: 46–52 (each a short-lived solid beam set; life 0.05–0.12 s)
- Bursts: 13; Parts: 15 (anchors, all CanCollide/CanQuery/CastShadow off, destroyed at collapse)
- Live particle estimate peak: ~23 (at 1.93–2.08 s, just before contact)

Caveat: Studio runs vsync-capped at 60 fps here, so an average of 16.67 ms only shows the frame budget wasn't
exceeded. It does not measure how much headroom the layer uses. A MicroProfiler capture or a mobile device run is
needed for a real cost figure.

# Perf, Eclipse Descent v3 (PC only; no mobile claim)

Source: the driver's RenderStepped sampler over each 6.5 s take (`perf_bench_raw.txt`, `perf_daylight_raw.txt`).
Studio window in front, 60 fps cap.

| Set | A (layer off), n | B (layer on), n | mean frame A / B | worst frame A / B (range) |
|---|---|---|---|---|
| bench (Place2) | 6 | 6 | 16.67 / 16.67 ms | 18.32-18.94 / 18.43-18.93 ms |
| daylight (Place1) | 6 | 6 | 16.67 / 16.67 ms | 18.05-19.10 / 18.41-19.15 ms |

The worst frames of B fall inside A's range. v2 had a single 32-33 ms hitch on the first B take. v3 has none: the layer
bakes its pillar mesh and preloads its 8 sprites at load (`Layer.prepare`), not at the first cast.

Per cast (B): 8 emitters, 6 beams (3 inner pillar beams + 3 lightning ribbons), 2 PointLights, 2 mesh-flip copies
(6 stages each = 12 MeshParts, 2 shown at a time per copy), 3 one-shot bursts, 9 anchors; about 36 peak live layer
particles (v2: 26-30 emitters, 86-105 crackles, about 45 particles). CrimsonFx children peak at 42 (A: 23). Nothing of the
layer is alive at contact + 0.35 s (`AliveAtHit035=0` on all 12 B takes).

Not measured: mobile (the editable-mesh bake needs Experience Settings > Allow Mesh / Image APIs in a published game;
`Mesh.ok()` false = no tubes, the inner beams and lightning still run).

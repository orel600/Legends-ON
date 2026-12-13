# Eclipse Descent layer v2 - perf overhead (PC only, Studio Play, 60 fps cap)

Source: the Perf attribute line logged after each filmed take (logs/bench.txt, logs/daylight.txt). A = layer disabled (unmodified kit), B = layer enabled. avgMs/maxMs = client frame time over the whole ~6.5 s take.

| set | variant | takes | avgMs (mean) | maxMs median | maxMs worst | layer beams created (crackle segment core+twin) | crackles | emitters | lights | peak live particles (est) | fx children peak |
|---|---|---|---|---|---|---|---|---|---|---|---|
| bench | A (kit only) | 7 | 16.67 | 18.59 | 19.15 | 0-0 | 0-0 | 0-0 | 0-0 | 0 | 23-23 |
| bench | B (+ Descent v2) | 7 | 16.67 | 19.04 | 32.16 | 1222-1334 | 92-105 | 26-30 | 5-5 | 45 | 48-52 |
| daylight | A (kit only) | 6 | 16.67 | 18.59 | 18.88 | 0-0 | 0-0 | 0-0 | 0-0 | 0 | 23-23 |
| daylight | B (+ Descent v2) | 6 | 16.67 | 19.24 | 33.16 | 1144-1322 | 86-103 | 26-30 | 5-5 | 45 | 48-55 |

Reading:
- Mean frame time is unchanged at the 60 fps cap (16.66-16.67 ms) with and without the layer.
- Median worst frame rises by well under 1 ms. One B take per set had a single ~32-33 ms hitch (the first enabled take of the set: likely first-use texture load, not steady state); no A take shows it. Not proven - recorded as a limitation.
- layerBeams counts every crackle segment beam (core + twin) created over the take (bolts are re-jittered and short-lived); the live count at any moment is far lower. Peak live layer particles about 45.
- PC only (this desktop, Studio). No mobile measurement in this revision: mobile qualification is still open.

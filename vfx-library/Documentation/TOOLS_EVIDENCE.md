# Free tools vs EmberGen / IlluGen: evidence from EnergyImpact (12-05)

MAX asked for the concrete limits hit while making Benchmark B with free tools only, and whether EmberGen or IlluGen would remove each one. These are the only limits that came up. No purchase, subscription or trial was made.

| # | What I tried | Result | Cost | Would EmberGen remove it? | Would IlluGen remove it? |
|---|---|---|---|---|---|
| 1 | Made the 4 new sheets (EnergyBurst, ToonSmoke, ImpactLines, ToonRing) procedurally in Python + PIL (`tools/vfx-library/make_energy_textures.py`). | They work and are licence-clean, but the shapes are simple: polar noise spikes and circle unions with 2-3 flat tones. They read as clean cel shapes, not hand-drawn anime frames with brush energy and smear. | About 20 minutes. The quality gap is visible only up close; in motion under the 3D volumes it is small. | **No.** EmberGen makes realistic fluid sims (smoke, fire). It does not make hand-drawn toon frames, and the picked look is Neon Toon. | **Maybe, partly.** Its node shapes and masks could give richer burst and ring textures. I have not tried it, so this is not shown. A hand-drawn pack (Cartoon Coffee) addresses the same gap more directly. |
| 2 | One seam: 1 of 16 EnergyBurst cells had alpha touching the cell edge (found in the PC operator's texcheck after upload). | Fixed in the generator (spikes clamped to 0.9 of the cell), re-rendered, re-uploaded. | About 5 minutes and one extra upload. | No (it was a generator bug). | No. |
| 3 | No offline preview: this cloud session has no Roblox renderer, and Orel's rule is that every check happens in game. So the look is judged only from QUINN's Studio video. | Normal for the team; not a tool limit. | Waiting time for QA. | No. | No. |

Every other part of the effect (3D volumes, bolts, rings, debris, trails, light, post, shake) is built from Roblox instances and the existing Blender meshes, and needed no texture tool.

**Conclusion:** I hit no limit that EmberGen would remove. IlluGen might improve texture richness (limit 1), but that is unproven. If the in-game video shows the textures are the weak part, the cheaper, more direct fix is the hand-drawn pack (about 220 ILS, Orel's call). Both tools stay off.

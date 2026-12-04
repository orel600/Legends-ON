# fix/warrior-flash-markers @ eecb1d1: READY

QUINN, 2026-12-04. Studio Play, `player_-1` no-save, rigged Warrior. Gates clean on `git archive eecb1d1`;
0 client/server errors. A client watcher logged every Highlight added to / removed from the NPCs, with
`HitMarkers.covered(model)`, the other Highlights present, and the `*Until` / ActionState attributes.

| # | Check | Result |
|---|---|---|
| a | No WarriorHitFlash on a marked (staggered) dummy; marker intact; flash returns after | **PASS**: combo hit 3 sets StaggeredUntil + StaggerConvertUntil; the next combo's 5 hits (server `hit`) during that window made **0** WarriorHitFlash, the StaggerConvert marker stayed (nothing removed from the dummy), and the first hit after it ran out flashed again (WarriorHitFlash at 7.9 s, covered=false) |
| b | A creature's windup tell colour is not covered when hit | **PASS**: TrainingDummies have no "Creature" attribute so they make no tell; for the test I set `Creature` on HeavyDummy (Play session only) and looped W2_Attack. Over 3 windups the CreatureRim tell (FFE678 / 0.35) showed for the whole windup with no WarriorHitFlash added during it, while my hits kept landing. Note: most hits in that window were also inside a stagger cover, so tell-only suppression was not isolated; a flash that started just before a windup (Idle, 0.1 s earlier) faded to 1.0 within 0.1 s and only its empty Highlight object lingered under the tell |
| c | A stunned Warrior hit: no flash Highlight, the other Taken pieces still play | **PASS**: `/dbg stun 3`, then a W2 hit (`hit`, 3.6): WarriorTakenPulse, WarriorImpact_Taken (Flash / Shards / Sparks), WarriorRing x2, PointLight, 1 WarriorSound, **0 Highlights** |
| d | Tank and Archer generic flash unchanged | **PASS**: Tank combo = HitFlash per target per hit (0.1 s each); Archer shots = HitFlash on the dummy |

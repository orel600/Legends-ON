# Warrior pro bar: design review (plan-design-review, 12-05)

**For:** MAX, ARI, BOB, QUINN, the VFX thread. English (internal).
**Reviewed:** `docs/art/benchmark-a-warrior.md` (main), `docs/concept/benchmark-a-b-review.md` (rounds 1-6), StormguardV2 as approved.
**Orel (12-05):** the Warrior is the pro bar for all heroes. It gets a normal-map retrofit and a VFX rebuild. Every other class is gated against it (G0b).

## Ratings (adapted 7 passes, 0-10 -> after fixes)
| Pass | Before | Gap | After |
|---|---|---|---|
| 1 Read order | 7 | anchor named, but no explicit 1/2/3 read order | 9 (below) |
| 2 States | 5 | no low-graphics, other-player or hit-state spec | 8 (below) |
| 3 Journey | 4 | the benchmark is Legendary only; no grade cuts | 8 (grades ladder applies; cuts listed below) |
| 4 Sameness risk | 6 | every class is now "dark shell + seams"; the Warrior must stay the square/triangle one | 8 (line-up test G0c) |
| 5 Design system | 6 | no NormalMap in the set spec; Orel's bar now needs it | 9 (below) |
| 6 Phone / a11y | 7 | readability in greyscale and on another client not checked | 8 |
| 7 Open decisions | 3 open | see the end | - |

## Fixes
1. **Read order at 150 px:** 1) the right pauldron + cape + blade; 2) the cyan #4DE8FF seams; 3) the solid red #B0122A accents. Anything out-reading #1 is a FAIL.
2. **Normal-map retrofit (StormguardV2 + body):** one 1024 tangent-space NormalMap for the set (plate bevels, rivets, edge wear, cape cloth weave) and one for the body (cloth folds, leather), baked from a high-poly or painted height. It must read in the front close-up and never shimmer at gameplay distance. It is added to the existing SurfaceAppearance (ColorMap, Roughness, Metalness, EmissiveMask). No geometry change, so no re-fit or re-check of the poke and feet.
3. **Grade cuts for the Warrior** (ladder B 1:1): Uncommon = Bracers + Boots; Rare = Chest + Greaves (knee/shin); Epic = Pauldrons + Belt/Tassets (the anchor arrives here); Legendary = a NEW Helmet (open face, crest ridge, square jaw guard) + the Cape + the bronze shell swap and thin gold. **The Warrior has no helmet today:** ARI builds one to the same standard.
4. **States to film:** town, arena, low graphics (no rim, no sparkles), seen from a 2nd client (no rim), hit flash at most 0.15 s over the outline, Common to Legendary.
5. **VFX rebuild bar** (WN1-WN6, WB B, Skyfall/EnergyImpact): every effect passes the benchmark review lines 3.1-3.5 and 4.1-4.6 (anticipation, one impact frame, true radius, dissipation by about 1 s, the hero hidden at most 0.15 s, one flash at most 0.1 s, tiers scale down). It also needs one effect per hit (no kit plus library stacking, E1), the Storm palette only (no red glow), and wedge/spike shapes (squares-on-triangle). The rebuilt effects are re-judged with the same 0.25x frame-step and tier videos as rounds 3-6.

## Open decisions (for MAX)
1. Normal-map strength for the phone tier: same map everywhere (my rec, the engine drops it at low quality anyway) or a softer phone variant?
2. The Warrior helmet at Legendary hides part of the hair silhouette: OK (my rec, the pauldron is the anchor) or a crest-only headpiece?
3. VFX rebuild scope: all WN1-WN6 + WB B + Skyfall now, or Skyfall + WB B first as the bar, then the rest?

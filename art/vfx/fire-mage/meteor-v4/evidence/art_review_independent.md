# Meteor V4 – independent art review

Times are seconds after the cast (file time minus 1.4 s). Cameras: G = t9 gameplay, S = t8 side, R/F/E/T = t7 rear/front/elevated/trajectory, D = daylight.

## 1. Per beat

- **Anticipation (+0.0–0.2): BREAKS (weak).** G/R: the mage barely moves before the glow starts. There's no wind-up read. None of the refs covers this, but 067's caster pose is far more committed.
- **Staff gather (+0.2–0.5): READS.** G/R/D: a warm bloom at the hands plus a yellow ground pool. It's soft and generic: a yellow light, not fire gathering. The ground pool is too big and too flat-yellow (R +0.5).
- **Launch skyward (+0.5–1.0): BREAKS.** G/R +0.6–1.0: the projectile is a small cream-white pill drifting up. It has no hot core and no fire tongues, so it falls short of 067's core-plus-trail. Then +1.0–1.3 is dead air (G/R/F show an empty sky), so the cast and the meteor feel unrelated.
- **Descent (+1.4–1.8): rock READS, heat/turbulence BREAKS.** The rock (G +1.6, S +1.6) is the best asset: dark crust with orange cracks, close to 060. It still lacks 060's glowing inner cracks of varying width and its ember/ash shed, and the crack pattern is uniform enough to look like a soccer ball. The fire behind it is one smooth, evenly lit ellipse. 067 has a white-hot core wrapping the rock, flame tongues breaking up toward the tail, and dark volcanic smoke trailing after. The smoke here is white cloud puffs (S +1.6–1.9, R +1.8), not 067's grey-black basalt smoke.
- **Impact:**
  - Flash: READS, but cheap. A smooth white hemisphere at G +1.8–1.95, worst in D-gameplay +1.95 where it's a clean glowing dome.
  - Column: READS for scale and timing, BREAKS on colour. A cream/white pillar at G/R/S +1.95–2.1 has no dark smoke inside and no rock silhouettes. 068's burst gets its punch from orange against near-black contrast, and that's missing.
  - Debris: READS (S +2.1–2.4, rocks flung).
  - Sparks: barely visible in any camera.
  - Shockwave: thin and faint (E/T +2.1). Only a fragment of an arc shows in G.
  - Dust: lost under the cap.
- **Smoke cap (+2.4–4.0): BREAKS.** A peach/beige haze slab (G +2.8, R +2.6–3.4, S +2.6). Its bottom is a hard, flat, rectangular edge sitting on the grass. The colour is washed-out tan, not 068's grey-brown rising column.
- **Dissipation/crater (+2.6–5.5): half READS.** The ground crack decal glows nicely in G. From above (T +2.6–5.0) it's a flat orange asterisk/starburst decal, closer to a logo than a crater. The two small flame "candles" look static and identical. 068 dissipation has a thin rising smoke plume with embers, and here it's a fading haze.
- **Recovery (+5.5–6.5): READS.** The scene clears. The lava-rock debris lingers longest, which is fine.

## 2. Trail depth

- **G +1.4–1.8 / R +1.4–1.8:** reads as a stretched sprite, mostly OK because the view is roughly perpendicular to the flight. In G +1.6 the flame sits up-left of the rock and doesn't wrap it.
- **S +1.4–1.8:** the most card-like view. A flat-ended pill/lozenge with an odd separate glow blob under the rock (S +1.6).
- **T (looking along the flight), +1.3–1.8:** the trail collapses completely. It becomes a round orange starburst disc around the rock, then a cream sun disc (D-trajectory +1.3–1.8). There is no sense of a trail going away from the camera.

## 3. Cheap reads

- Smoke-cap rectangle with a hard bottom edge: G +2.6–4.0, R +2.6–3.6, S +2.6–3.4. This is the worst offender.
- Pill-shaped flame trail: S +1.6, and the launch pill at G/R +0.6–1.0.
- White hemisphere flash: D-gameplay +1.95, G +1.8.
- Washed-out cream column: all cameras +1.95–2.1.
- Asterisk crater decal: T/E +2.6–5.0.
- White trail puffs (wrong colour for volcanic smoke): S/R +1.6–2.1.
- No black smoke anywhere. That isn't a problem in itself, but it's why nothing has contrast.

## 4. Most damaging problem and smallest fix

The smoke cap. It's on screen the longest (about 2 s), dead centre in the gameplay camera, and it reads as a beige box with a straight bottom edge on the grass. This is what makes the whole effect look cheap after a decent impact.

**Fix (one component, the cap emitter):** use a soft-edged, radially masked smoke texture in dark grey-brown instead of tan. Spawn it from a sphere/disc raised about 1–2 studs off the ground instead of a box at ground level, so no particle edge meets the floor. That also gives the column the dark contrast 068 has.

## 5. Verdict

**PASS WITH NOTES** as a representative prototype. Every beat is present in the right order with readable timing, and the rock is genuinely good. It's not shippable as is: fix the cap rectangle and the pill trail (side and trajectory cameras), and add dark smoke contrast to the column before calling this art-complete.

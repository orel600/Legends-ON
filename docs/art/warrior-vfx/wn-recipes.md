# Warrior VFX recipes: the WN1–WN6 look in numbers (ARI, 3.12.2026)

For BOB's `WarriorFXConfig`. These replace the "BOB PLACEHOLDER" sizes after Orel rejected demo e013be0 as "a small purple glow and a white streak".

**Palette (Orel's latest):**
- black #05050A
- red #FF1A2E, deep red #B0001A
- white #FFFFFF
- **cyan #4DE8FF for edge glints only**

**Budgets (brief):** ≤ 40 particles per effect at quality 8–10, ≤ 120 for the kit, and 1 short light per effect (none on quality ≤ 3). Every count below is at scale 1.

**Rule of thumb for "bold on a phone":**
- impact flashes at least **6–8 studs** across;
- rings growing to **10–16 studs**;
- everything visible for **0.15–0.35 s**, not 0.1.

A phone at 0.64 UI scale shrinks a 4-stud flash to a dot.

## Textures and meshes

All are uploaded to LegendsOn; the ids are in `art/import/warrior-fx-ids.json`.
- **Textures:** Slash, Smear, Flash, StarburstRing, Spark, Shard, Smoke, CrackDecal, Ring, Glow, ParryX, GuardRipple, LightningFork, HexShell.
- **Meshes:** SlashCrescent, ShockRing, GroundCrack, ImpactCrescent, ParryStarRing.

## WN1: combo cut (hits 1–2), at the strike, in front of the Warrior

| Layer | Asset | Colour | Size (studs) | Life (s) | Count |
|---|---|---|---|---|---|
| Crescent | SlashCrescent mesh + Slash texture | red → deep red at the tail, white core | radius **5** (tween 4 → 6) | 0.20 | 1 |
| Shadow crescent | SlashCrescent, 10 % bigger, behind | black, transparency 0.4 | radius 5.5 | 0.22 | 1 |
| Smear | Smear 4x4 on a camera-facing Beam along the arc | white → red | width **2.5** | 0.18 | 1 |
| Blade trail | Trail | tip cyan → red → black tail | width 1.2 | 0.15 | 1 |
| Shards | Shard | black | 0.4–0.7 | 0.4 | 5 |

## WN2: impact (every landed hit), at `hitPos`

| Layer | Asset | Colour | Size | Life | Count |
|---|---|---|---|---|---|
| Flash | Flash 4x4 | white | **7** | 0.16 | 1 |
| Black star | StarburstRing, normal blend, behind (ZOffset −1) | black | **9** | 0.20 | 1 |
| Lightning | LightningFork 4x4 | white core, cyan glint | 6 | 0.20 | 2 |
| Sparks | Spark (squash −0.5) | red → white | 0.6 → 0.05, speed 18–30 | 0.35 | 14 |
| Shards | Shard | black | 0.5 | 0.4 | 4 |
| Ring | ShockRing mesh, flat | red, edge cyan | 1 → **10** | 0.25 | 1 |
| Enemy flash | Highlight | fill white 0.6 → 0 | — | 0.08 | — |
| Light | PointLight | dark red, brightness 6, range 14 | — | 0.15 | 1 |

That is about 22 particles.

## WN2 heavy (finisher, Whirlwind release, Lunge hit, Skyfall landing): WN2 plus

| Layer | Asset | Colour | Size | Life | Count |
|---|---|---|---|---|---|
| Ground cracks | GroundCrack mesh + CrackDecal | black, red glow in the cracks | **12** | 1.2 (fade the last 0.4) | 1 |
| Second ring | ShockRing | black outline | 1 → **16** | 0.35 | 1 |
| Smoke | Smoke | black | 2 → 5 | 0.8 | 6 |
| Embers | Glow | red → orange | 0.3 | 0.9 | 6 |
| Screen | ColorCorrection (client, own hits) | TintColor (255, 200, 200), Contrast +0.2, Saturation −0.2 | — | 0.12 | — |
| Shake | the existing CameraShaker "Hit" | — | — | — | — |

That is about 34 particles.

## WN3: Whirlwind (charge release / skill)

- **Ring of cuts:** 3 SlashCrescents around the Warrior at 120° steps, radius **6**, spinning with the body.
  - Colours: red, white core, black shadow.
  - Re-spawn on each pulse.
- **LightningFork on the ring rim:** 3 per pulse, white and cyan.
- **Ground:** ShockRing to **14 studs** plus GroundCrack at the release.
- **Debris:** 8 Shards, black.

## WN4: Piercing Lunge

- **Streak:** a Beam from the start to the end point, width **2.5**, red core, deep red to black at the tail, 0.3 s.
- **Afterimages:** 3 clones of the rig (transparency 0.5 → 1, colour deep red, Neon off) at 0.05 s steps.
- **Thrust flash:** Flash 4x4 at the tip, **5**.
- **Cut line across the target:** SlashCrescent at radius 2, white → red, 0.15 s.
- **Speed shards:** 6 black Shards along the path.

## WN5: guard bubble and block

- **Bubble:** ForceField ball, colour deep red, plus an inner sphere with HexShell (transparency 0.85).
  - The hex cells light up **only** around the hit: a decal patch or particle at `hitPos` with HexShell, colour white → red, 0.4 s.
- **Block ripple:** GuardRipple 4x4 at `hitPos`, **4**, white → red.
- **Bounce sparks:** 10 Sparks, cyan → white, back toward the attacker.
- **Shards and smoke:** 3 black Shards and 2 black Smoke.
- **Sound:** BlockRing (metal ring).

## WN6: parry (the most distinct)

- **X-flash:** ParryX 4x4, **9 studs**, white → red.
- **Starburst ring:** ParryStarRing mesh 1 → **12**, red, 0.3 s.
- **Black star:** StarburstRing behind, **11**.
- **Screen, parrier only:** ColorCorrection 0.1 s, Brightness −0.15 (darken), TintColor (255, 120, 120).
- **Sparks:** 16 white and cyan.
- **Stun stars:** 3 purple Glow orbiting the attacker's head for 1 s.
- **Light:** PointLight red, brightness 8, range 16, 0.12 s.

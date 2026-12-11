# Fire Mage kit (2026-12-11, Orel's full combat rebuild)

Replaces mage-kit-v1 and mage-signature-v1 (staff shock, wall, cold, Collapse, blink, Arcane Missiles, Gravity
Well, Rune Prison, Meteor). Orel authorised a full redesign of the Mage's roster, timing, damage, hitboxes and
cooldowns (Mage only). The body, armour and Crystal Staff stay as they are. Look and layers:
`creative-work/fire-mage/vfx/kit/work/inferno/move_sheets.md`; references: Orel's Flow collection "Mage"
(`creative-work/fire-mage/REFERENCE_MAP.md`).

One idea: **the Mage does not throw fire; he opens the ground and the volcano answers.**

## Role

Ranged area damage. Light ranged pokes, one line burst that breaks armour, one big signature with a long
cooldown, and three class skills that group, protect and finish. No guard (as before): the escape is the defence.
HP 80, walk x1 (unchanged; Archer 90, Warrior 120, Tank 200, Assassin 70-85).

## Kit (keys as before: F basic, C hold charge, G tap special, G hold signature, Space escape)

| Key | Id | Name | Windup | Active | Recovery | Cooldown | Damage | Hit |
|---|---|---|---|---|---|---|---|---|
| F | MageFireBolt1 | Firebolt | 0.16 | 0.10 | 0.16 | 0 | 9 | projectile 110 st/s, range 45, combo window 0.6 |
| F | MageFireBolt2 | Firebolt | 0.16 | 0.10 | 0.16 | 0 | 9 | same |
| F | MageFireBolt3 | Heavy Firebolt | 0.30 | 0.10 | 0.36 | 0 | 16 | projectile 95 st/s; on hit: splash 8 in r4 + Burn 3 x 2 |
| C hold | MageEruption | Volcanic Eruption | 0.15 | 0.10 | 0.45 | 6 | 24 -> 40 | charge 0.4-1.2 s (x1 -> x1.67); box 6 wide, 6 high, 20 long; Launch 0.6 s (first target); charged: breaks W6 armour |
| G tap | MageTsunami | Inferno Tsunami | 0.30 | 0.10 | 0.45 | 9 | 22 | box 10 wide, 7 high, 18 long; Staggered 0.8 s; Burn 3 x 2 |
| G hold | MageSolar | Solar Cataclysm | 0.15 after a 1.6 s hold | 0.10 | 0.60 | 25 | 75 | area r12 landing 0.55 s after release at the aim (<= 22 st, nearest enemy); +40 % within 4 of the centre; Knockdown 1 s; walk x0.3 while holding; a short release = Tsunami |
| Space | MageStep | Flame Step | 0.15 | 0 | 0.15 | 6 | 0 | dash 14 st along aim; the path burns 2 s: enemies on it take 3 per 0.5 s and are Slowed 0.6 s |

Class skills (open world only, as all class skills; same slots and levels):

| Lv | Id | Name | Windup | Active | Recovery | Cooldown | Damage | Hit |
|---|---|---|---|---|---|---|---|---|
| 5 | ClassMageVortex | Fire Vortex | 0.30 | 0.05 | 0.30 | 12 | 5 x 5 | AreaPulses at <= 16 (nearest), r8, 5 pulses / 0.35 s; Pull 2.5 per pulse (not Active); Slowed 0.6 |
| 15 | ClassMageBarrier | Inferno Barrier | 0.30 | 0.05 | 0.30 | 16 | 8 + 3 x 6 | burst AreaBox 18 x 8 x 18 on her; Shield 15 + 5 per enemy (max 4) for 4 s; Pulses 3 x 6 r9 every 1.0 s |
| 30 | ClassMageMeteors | Meteor Barrage | 0.50 | 0.05 | 0.35 | 22 | 5 x 12 | AreaPulses at <= 22 (nearest), r8, delay 0.9, 5 pulses / 0.35 s; CoreBonus r3.5 x1.4; Burn 4 x 3; Staggered 0.5 |

Old class skill ids move to the new ones in saved loadouts (ClassSkillConfig SaveVersion 2):
ClassMageMissiles -> ClassMageVortex, ClassMageWell -> ClassMageVortex, ClassMagePrison -> ClassMageBarrier,
ClassMageMeteor -> ClassMageMeteors.

## Balance check (against the old kit and the other classes)

- Basic: 34 over one 3-hit chain of 1.60 s = 21/s single target at range 45, plus 8 splash. The old staff shock
  did 24/s in a 10-stud cone; the Archer's 3 x 8 at range. Ranged, so a little under melee.
- Eruption: 24-40 every 6 s, the only armour breaker (charged direct hit), the old wall's job. 25 entry + 8/s was
  the old wall.
- Tsunami: 22 + 6 burn in a line every 9 s; the old cold did no damage but slowed (10 s).
- Solar: 75 (105 in the core) every 25 s; old Collapse 70 every 25 s. Knockdown 1 s; bosses ignore it as before.
- Class skills mirror the old ones' budgets: Vortex 25 over 1.75 s (Gravity Well 20), Barrier mirrors the Tank
  and Archer shields, Barrage 60 + burn over 1.4 s every 22 s (Meteor 40 + burn every 20 s, a single hit).
- What goes: the Frozen state and the co-op shatter bonus (cold is gone). The Coop window from Launch and
  Knockdown stays.

All numbers are proposals for a playtest; the code keeps every number in MageKitConfig / ClassSkillConfig.

## As built (2026-12-11)

Ids above are the game's ids (MageKitConfig Kit "Fire", ClassSkillConfig). The Mage keeps the "Mage" kit name; the
character attribute Kit stays "Mage" and MageKitConfig.Kit picks Fire or Classic. Solar has a 0.15 s windup after the
hold so the release reads on the clip. Clips: art/char/mage/anims/kfs/FM_*.rbxmx (AnimationConfig Kits.Mage);
Studio results: tests/studio/2026-12-11-fire-mage.md.

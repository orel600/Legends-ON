# Armour sets for Warrior, Archer, Mage and Assassin: style proposal (ARI, 2.12.2026)

Only the Tank has an armour set today ("Claude"). This is a proposal for the other four heroes. The page shows the direction only, before anything is built for real.

**Nothing is built for real and nothing is uploaded.** The pictures show only simple shapes put on the characters, to show how much armour each tier adds.

**Decisions (MAX for Orel, 2.12.2026):**
- The style, colours and triangle budget below are approved.
- The Warrior set is built first.
- A rebake of the Tank's Claude set to about 4k triangles is approved, after the Warrior.
- DANA proposes how T1-T3 map to the game.

## The pictures

Each row: bare, T1, T2, T3, then T3 from behind.
- Warrior: `art/char/armor_style/renders/sheet_warrior.jpg`
- Archer: `sheet_archer.jpg`
- Mage: `sheet_mage.jpg`
- Assassin: `sheet_assassin.jpg`
- The Tank in the Claude set, for comparison: `tank_claude_D5.jpg`

## The style: one family with the Tank's set

- **Simple and clean:** smooth armour plates, no small details. They read well on a phone screen too.
- **Three colours per set:**
  - A dark grey shell, as on the Tank.
  - One accent colour that identifies the hero: blue for the Warrior, green for the Archer, gold for the Mage, deep red for the Assassin. (The Tank is purple.)
  - A thin cyan glow strip, at T3 only.
- **One small shared colour palette for all the sets,** like the Tank's. It adds almost no memory.
- **Each piece rides one body part,** exactly as on the Tank. The existing code (ArmorSetConfig / ArmorMount) wears them, with no new code.

## The three tiers (T1 → T3)

| Tier | What it adds | Warrior | Archer | Mage | Assassin |
|---|---|---|---|---|---|
| **T1** | light base | bracers, boots, belt | bracers, boots, belt | gold cuffs, sash | bracers, waist wrap, boots |
| **T2** | real armour | pauldrons, chest plate, greaves | one pauldron (on the bow shoulder), vest, thigh guards | shoulder mantle, chest plate | one pauldron, chest harness, thigh straps |
| **T3** | the full set, with glow | tassets, sleeves, cape, glow strips | greaves, short cloak, glow strips | tall collar, long cape, glow strips | mask, second pauldron, greaves, glow strips |

Each tier makes the hero look stronger while keeping their silhouette: the Warrior broad and heavy, the Archer light and open, the Mage in cloaks, the Assassin narrow and sharp.

## Phone budget

Each hero today is about 8,000 triangles. The Tank is 11,400, plus 13,900 for its armour: about 25,000 in total, the heaviest in the game.

| | Proposed cap per set (including every tier before it) | Per piece |
|---|---|---|
| T1 | 1,000 triangles | up to 300 |
| T2 | 2,000 | up to 500 |
| T3 | 3,000 | up to 700 |

- A hero in a T3 set comes to about 11,000 triangles, the same as the Tank's body without armour.
- 4 players at T3 add at most 12,000 triangles on screen.
- Leave the pieces on Roblox's automatic detail setting (RenderFidelity Automatic), so distant players cost the device less.
- **Tank:** rebake the Claude set to about 4,000 triangles without changing the look (approved, after the Warrior).

## One thing to know

All four heroes already wear clothes and armour baked into the body itself (shoulders, belts, boots), exactly as the Tank does. The sets are a layer on top. So:
- The pieces stay thin.
- T1 puts pieces only where the body is "bare": forearms, shins, waist.
- The big pauldrons come only at T2.

## Open

- How T1-T3 tie to the game (level, forge, rewards): DANA proposes, MAX/Orel decide. This note covers the look only.

---
*Technical:*
- Script: `art/char/armor_style/armor_blockout.py`, run headless through tools-lab, about 3 s per hero.
- The blockout itself is 336-476 triangles per set. That is not a final number.
- The bodies measured 7,985-7,988 triangles each.

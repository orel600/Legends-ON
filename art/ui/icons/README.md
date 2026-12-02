# Daily-system icons (ARI, 2.12.2026, MAX: Retention milestone; local only, not uploaded)

There are 21 icons: one per Short quest, one per Long quest (DANA's `docs/concept/quest-pool-v2-brief.md`) and one per login-streak day (`DailyConfig.Rewards`, day 7 the big one).

They are drawn procedurally by `make_icons.py` (numpy + cv2, tools-lab venv):
- no credits, nothing generated, nothing uploaded;
- flat low-poly faceted shapes in the **UiConfig palette** (dark oak, gold trim, ruby / emerald / sapphire / amethyst, parchment white);
- a thick Ink outline, so they read at **48 px** (see `preview_48px_x3.png`: each icon at 48 px, enlarged 3× with no smoothing);
- drawn at 1024 and exported at **256²** as RGBA PNG.

**Two variants per icon:**
- `assets/ui/icons/<name>.png`: the symbol on a transparent background, for a frame that's already styled.
- `<name>_medal.png`: on a round leather medallion with a gold rim, for places with no frame.

BOB picks one variant per slot, and only those get uploaded.

| Group | Icon | Motif |
|---|---|---|
| Short | `quest_kill10`, `quest_kill15` | broadsword + ruby count badge |
| Short | `quest_waves3`, `quest_waves4` | three rising sapphire chevrons + count |
| Short | `quest_upgrade1` | anvil + green up arrow (forge / trainer) |
| Short | `quest_coins100` | coin stack + emerald 100 |
| Long | `quest_kill40`, `quest_kill100` | broadsword + count |
| Long | `quest_waves10` | chevrons + 10 |
| Long | `quest_boss1` | horned skull |
| Long | `quest_win1`, `quest_stage2` | red flag 1 / blue flag 2 (stage clear) |
| Long | `quest_coins300` | taller coin stack + 300 |
| Long | `quest_nightmare1` | amethyst crescent moon + gem, badge 1 |
| Streak | `streak_day1` … `streak_day6` | a coin stack that grows every two days + the day number |
| Streak | `streak_day7` | a treasure chest with a sapphire gem and gold rays + ruby 7 (the big one) |

**Key:** the quest icons use DANA's v2 ids (`quest_<Id>`). The `kill10` … `coins100` and `waves10` ids exist only after BOB applies the v2 pool. `earn300` / `waves8` on today's main map to `quest_coins300` / `quest_waves10`, if wanted.

**Not checked in a real UI:** BOB's sizes and slots are pending. The 48 px check is offline (`preview_48px_x3.png`).

Re-run `python art/ui/icons/make_icons.py` after any change; it rewrites `assets/ui/icons/` and both previews.

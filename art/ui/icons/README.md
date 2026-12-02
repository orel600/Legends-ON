# Daily-system icons v2 (ARI, 2.12.2026; slots measured by BOB; local only, not uploaded)

There are **13 icons**: 6 quest **kinds** and 7 streak **days**. They're drawn procedurally by `make_icons.py` (numpy + cv2, no credits), as flat low-poly facets in the UiConfig palette. Each is a 256² RGBA PNG with a transparent background, **no text**, and one silhouette plus one accent colour, bright on the dark-oak panel (44, 32, 24).

## Where they go (BOB, measured in QuestTracker / DailyCard)

| UI | Slot | Key | Files |
|---|---|---|---|
| Quest rows (QuestTracker): the icon at the row's left | **24 × 24 px**, ScaleType Fit | quest **Kind** (`QuestConfig.Icons`, kind → id) | `assets/ui/icons/quest_Kill.png`, `quest_WaveCleared.png`, `quest_BossKill.png`, `quest_StageWon.png`, `quest_Upgrade.png`, `quest_CoinsEarned.png` |
| Streak tiles (DailyCard, 7 tiles of 54 × 66) | **32 × 32 px**, ScaleType Fit | day 1..7 (`DailyConfig.Icons`) | `assets/ui/icons/streak_day1.png` … `streak_day7.png` |

**Keyed by kind, not by quest id.** Ids carry goal numbers that get re-tuned (kill40 → kill10), so an id-keyed icon would orphan itself. "Kill 10" and "kill 15" share the Kill icon. A per-id override can come later, if ever (BOB).

| Icon | Motif |
|---|---|
| Kill | a broadsword, point up-right |
| WaveCleared | two bold rising sapphire chevrons |
| BossKill | a horned bone skull |
| StageWon | a ruby flag on a pole |
| Upgrade | a forge hammer (steel head) |
| CoinsEarned | a gold coin stack |
| Day 1 → 6 | a gold coin stack that grows every two days (1, 1, 2, 2, 3, 3 coins); even days carry an emerald on the top coin |
| Day 7 | a treasure chest with a sapphire and gold rays. The tile is the same 54 px as the others, so day 7 stands out by design, not size. Widening that tile is DANA's call |

## Day 7 wide (MAX 2.12: the day-7 tile is about 1.5× wide)

`assets/ui/icons/streak_day7_wide.png` is 384 × 256 (3:2): the same chest, centred, with a coin stack on each side. With ScaleType Fit it fills a slot of about 48 × 32 px instead of leaving the sides empty. `streak_day7.png` (square) stays as the fallback, if the wide tile is ever dropped.

## Checks

`preview_phone_sizes_x5.png` shows each icon at its real slot size on the panel colour, enlarged 5× with no smoothing: the kinds at 24 px, the days at 32 px, and the wide day 7 at 48 × 32. All read.

**Worst case (BOB 2.12):** the UI scale floors at 0.75, and the "Small" setting multiplies by another 0.85, giving 0.64. At that scale quest icons are **15 px** and streak icons 20 px.

The sword, the chevrons and the skull got a thick pass for this:
- a wide blade and a broad guard;
- fatter chevron bars with a clear gap;
- bigger eye sockets.

`preview_worstcase_15px.png` shows the six kinds at 15 px (top) and 24 px (bottom). All read.

## History

v1 (21 icons keyed by quest id, with number badges, at 48 px, plus medallion variants) is **no longer in the repo**: it was untracked so that nobody imports it by mistake (the streak file names are the same). It is kept outside git in ARI's scratch. BOB's measurement replaced it:
- the real slots are 24 and 32 px;
- the UI supplies the text, so the images carry none;
- kind keys survive balance passes.

Re-run `python art/ui/icons/make_icons.py` after any change.

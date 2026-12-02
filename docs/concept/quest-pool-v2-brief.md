# בריכת משימות יומיות, גרסה 2 — בריף ל-BOB

**בעברית, בשורה אחת (לאורל):** מצאתי שב-57% מהמקרים שחקן חדש מקבל שלוש משימות יומיות שאף אחת מהן לא ניתנת לסיום ביום הראשון. **הכיוון שנבחר: לקצר את המשימות, לא להוסיף ממשק.** הדף הזה קובע את המספרים. **התיקון האמיתי הוא כלל אחד: שתיים מתוך השלוש תמיד נבחרות מרשימת "קצרות".**

---

# Build brief for BOB — daily quest pool v2

**Files:** `src/shared/Config/QuestConfig.luau` (the pool and one new rule) and `src/server/Services/QuestService.luau` (the pick). **No new Kind, no new UI, no save change.** Direction set by MAX: shorten the quests, interface later.

**The problem, measured:** a new player is eligible for 7 of the 9 quests and gets 3 at uniform random, and **exactly one of those 7 can be finished in a first 15-minute session.** So **57%** of new players get three quests, none of which they can complete (`C(6,3)/C(7,3) = 20/35`). Measured inputs: a clean solo stage-1 run is **23 kills** and on the order of 15 minutes, so "kill 40" is **~1.7 runs** and "kill 100" is **~4.3**.

## 1. The fix is the pick, not the pool

Right now `QuestService.current()` draws 3 from one eligible list. Change it to draw from two lists:

> **Draw 2 from `Short`, then 1 from `Long`.** Same RNG seed (`day * 7919 + player.UserId`), same no-repeat behaviour, same saved shape.

**This guarantees 2 of 3 finishable for every player, new or not** — and it keeps one stretch goal visible, which is what the third slot is for. If `Short` ever runs dry for a player, fill the remaining slots from `Long` (it cannot happen with the table below, but the loop should not get stuck).

## 2. `Short` — every one of these is finishable by a brand-new player in one 15-minute session

| Id | Kind | Goal | Coins | why it fits a first session |
|---|---|---|---|---|
| `kill10` | Kill | 10 | 25 | the tutorial gives 1, one wild camp gives 4, waves 1-2 give ~7 |
| `kill15` | Kill | 15 | 35 | one camp plus waves 1-3, or waves 1-4 alone (13) plus the tutorial |
| `waves3` | WaveCleared | 3 | 25 | waves 1-3 are the shortest three in the game |
| `waves4` | WaveCleared | 4 | 30 | the longest of the shorts; still inside the window |
| `upgrade1` | Upgrade | 1 | 30 | **already proven:** the tutorial pays 50 coins, armour L1 costs 40 + 10 wood + 5 stone, and the forge is 187 studs from the gate (11 s of walking) |
| `coins100` | CoinsEarned | 100 | 30 | the tutorial's 50 plus the daily 25 plus one camp (25-50) |

⚠ **One check before you ship `coins100`:** its text says "in runs". **If `CoinsEarned` only counts arena coins, a new player who spends the session in the open world cannot finish it** — in that case either make it count open-world coins too, or drop the goal to 60. It is the only short on this page whose reachability I could not settle from the config alone.

## 3. `Long` — the third slot, unchanged except where noted

| Id | Kind | Goal | Coins | note |
|---|---|---|---|---|
| `kill40` | Kill | 40 | 70 | ~1.7 runs (was 40 coins; raised, it is now a stretch goal) |
| `waves10` | WaveCleared | 10 | 70 | replaces `waves8`: 10 is a whole stage, 8 was an odd stopping point |
| `boss1` | BossKill | 1 | 60 | unchanged |
| `win1` | StageWon | 1 | 80 | unchanged — **and it is the right "big goal" for a first session:** about 15 minutes, visible from wave 1 |
| `coins300` | CoinsEarned | 300 | 60 | unchanged (`earn300`) |
| `kill100` | Kill | 100 | 120 | ~4.3 runs (was 90; raised to match) |
| `nightmare1` | NightmareWon | 1 | 150 | unchanged, `NeedsNightmare` |
| `stage2` | Stage2Won | 1 | 150 | unchanged, `NeedsStage2` |

## 4. Eligibility — keep what exists, add nothing

The two existing gates stay exactly as they are: skip `NeedsNightmare` while `Stage1Clears + NightmareClears == 0`, and skip `NeedsStage2` while `Stage2Clears == 0`. **No new-player gate is needed** — the 2-from-`Short` rule does that job, and it does it for everyone instead of only for new accounts. **A rule that only helps new players stops helping on day two; this one does not.**

## 5. The economy barely moves, on purpose

Each finished quest also pays a flat **80 XP** (`LevelService.reward(player, "Quest")` → `LevelConfig.Xp.Quest`). That is unchanged and **it is now the most valuable part of a quest for a new player** — level 2 is 40 XP and level 3 is 153 cumulative, so three quests (240 XP) carry a new hero past level 3 on their own.

| | today | v2 |
|---|---|---|
| coins for a full day | ~180 | ~110-230 |
| XP for a full day | 240 | 240 |
| quests a new player can finish | **0, in 57% of cases** | **2, always** |

**Leave the flat 80 XP alone for now.** A short quest paying the same XP as a long one is slightly odd, and it happens to push exactly the right way — toward the new player. If it ever needs splitting, add an optional `Xp` per quest and let the service fall back to the flat value; **do not** do it in this change.

## 6. What not to change

- **No new `Kind`.** Every quest above uses one that already counts.
- **No UI.** The chip and the Menu entry stay as they are — that is the next decision, not this one.
- **No save change.** `Quests = { Day, Ids, Progress, Claimed }` keeps its shape, so `PlayerDataSchema.VERSION` stays at 3.
- The seed and the per-day stability: the same player must get the same three quests all day.

---

## בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: בריכה חדשה, מספרים מדויקים לכל משימה, כלל הזכאות, **ומובטח שתיים מתוך שלוש** — לא "סביר", מובטח. **ולא עשיתי את הגרסה הקלה:** הגרסה הקלה הייתה לקצר את המספרים בבריכה הקיימת, וזה היה משפר את ההסתברות בלי להבטיח כלום. **הכלל של "שתיים מרשימה קצרה" הוא התיקון; הטבלאות הן רק המילוי שלו.**
2. **מה חסר?** (א) **`coins100` היא המשימה היחידה שלא הצלחתי להכריע מהקוד** — אם "מטבעות שהורווחו" נספרים רק בזירה, היא לא ניתנת לסיום למי שנשאר בעולם הפתוח; סימנתי את זה כבדיקה אחת ל-BOB במקום לנחש. (ב) **לא מדדתי "10 הריגות ב-15 דקות" בשעון** — הסתמכתי על 23 הריגות בריצה, על ארבע ההריגות במחנה ועל חלוקת הגלים; זה חשבון, לא ריצה. (ג) **לא נגעתי בממשק,** וזה אומר שהמשימות עוד עלולות להיות בלתי נראות בטלפון — **משימה שאפשר לסיים ולא רואים אותה עדיין לא נספרת**, ולכן שאלה 6 ב"עיניים טריות" עוד חייבת להישאל.
3. **האם זה כבר קיים, ומה הסיכון?** הבריכה קיימת; מה שלא קיים הוא כלל ההרכבה. **הסיכונים:** (א) **הרווחתי משימות קצרות על חשבון המתח** — שחקן ותיק יקבל עכשיו שתי משימות שהוא מסיים בדקות; זה המחיר, והוא נבחר במפורש כדי שהיום הראשון יעבוד. אם זה יציק לוותיקים, התיקון הוא להעלות את הסף של "קצרה" לפי `Stage1Clears`, וזו תוספת של שורה. (ב) **העליתי שני שכרים** (`kill40` ל-70, `kill100` ל-120) כדי שהשליש הארוך לא ישלם כמו קצרה — זה שינוי כלכלי קטן שלא נמדד. (ג) **ותיקון של עצמי:** בדף הביקורת כתבתי שאף משימה לא משלמת XP. **זה לא נכון** — ההגדרה בקובץ אמנם מכילה רק מטבעות, אבל השירות מוסיף 80 XP קבועים. **תיקנתי את הדף באותה הגשה.** זה בדיוק סוג הטעות שנוצרת מקריאת קונפיג בלי לקרוא את השירות שמשתמש בו.

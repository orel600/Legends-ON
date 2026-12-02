# חדר 11: גשרים צרים במקום קפיצות — בריף ל-BOB

**בעברית, בשורה אחת (לאורל):** חדר 11 נקרא "גשרים שבורים", אבל במשחק אין קפיצה — אז שלוש הבמות היו שלוש במות נפרדות. **אישרת (2.12) לחבר אותן בגשרים צרים ולא לגעת במדרגות.** מה שלמטה הוא ההוראה ל-BOB באנגלית, מוכנה להעתקה. **אין כאן שום מספר איזון** — שני בלוקים ושתי הערות.

---

## Build brief for BOB — room 11 narrow bridges

**Branch:** your own, off the current integration head. **Files:** `src/shared/Config/ArenaConfig.luau` only. **Approved by Orel, 2026-12-02.**

**Why:** room 11 (waves 27-29) is called "broken bridges" and was laid out with three platforms 6 studs up and **4-stud jumps between them** — but the game has no jump at all (`default.project.json`: `CharacterUseJumpPower = true`, `CharacterJumpPower = 0`, Nir 2026-11-30). Every platform already has its own stairs, so nothing is unreachable; the room simply is not the room that was designed. Orel chose the cheap fix: **connect the three platforms with narrow bridges, leave the stairs exactly as they are.**

### 1. Add two blocks to room 11's `Blocks` list

Room 11 is the fifth room entry in `ArenaConfig.Rooms` (the comment above it reads "Room 11 (waves 27-29)"). Add these two after the three platform blocks and before the two ledges:

```lua
-- the two bridges across the 4-stud gaps, flush with the platform tops (y 6): narrow on purpose,
-- 6 of the platforms' 20 studs of depth, so the crossing still reads as a bridge
{ Offset = Vector3.new(-15, 5.5, -40), Size = Vector3.new(4, 1, 6) }, -- x -17..-13, z -43..-37
{ Offset = Vector3.new(15, 5.5, -40), Size = Vector3.new(4, 1, 6) }, -- x 13..17, z -43..-37
```

**Why these numbers exactly:**
- The platforms span `y 0..6`, so a 1-stud slab at `Offset.Y = 5.5` has its **top surface flush at y = 6**. No step up, no lip to catch a phone player's walk.
- `Size.X = 4` fills each gap exactly (`x -17..-13` and `x 13..17`).
- `Size.Z = 6`, centred on the platforms' own centre (`z = -40`), leaves 7 studs of open gap either side of the bridge. The stairs are 8 wide, so the bridge is deliberately **narrower than the way up**.

### 2. Rewrite room 11's comment (it currently documents jumps that cannot happen)

Replace:

```lua
-- Room 11 (waves 27-29), "broken bridges": three platforms (6 up) in a row in the north with 4-stud
-- jumps between them, and two high ledges (8 up) for the "High" spawns.
```

with:

```lua
-- Room 11 (waves 27-29), "broken bridges": three platforms (6 up) in a row in the north, joined by
-- two narrow bridges (the game has no jump: CharacterJumpPower 0), and two high ledges (8 up) for
-- the "High" spawns. Each platform also has its own stairs from the south, so the bridges are a
-- shortcut, never the only way up.
```

Also drop the words `(gaps 4 = safe jumps)` from the middle platform's trailing comment — the gaps are bridged now.

### 3. Correct the stale JUMP CALIBRATION note at the top of the file

Lines 8-10 still read as if players can jump, which is how this went unnoticed. Players cannot; **creatures still can** (`WaveConfig.Ai.JumpHeight = 7.2`, `AgentCanJump = true`). Suggested replacement for that block:

```lua
-- REACHABILITY (players cannot jump at all: CharacterJumpPower 0, Nir 30.11; creatures still can,
-- WaveConfig.Ai.JumpHeight):
--   every raised spot a PLAYER needs must be reachable by STAIRS (1-stud steps, walkable by players
--   and by pathfinding), or by a bridge flush with the surface. SafeJumpRise / SafeJumpGap below now
--   describe creature hops only - never a route a player is expected to take.
```

Keep `SafeJumpRise` and `SafeJumpGap` as they are; other room comments refer to the rule, and creatures still obey it.

### What NOT to change

- **The stairs.** All five flights in room 11 stay exactly as written (`stairs(..., N, 8, 6)` ×3, plus the two ledge flights). They are the reason nothing is unreachable today.
- The ledges, pillars, trees and `PlayerStart`.
- Any wave, creature or balance number. **This brief contains none.**
- The greybox look. Plain blocks are fine; ARI/NOVA can make them plank bridges in the art pass.

### What QUINN should be able to confirm afterwards

1. **On foot, a player crosses from the west platform to the east platform without using the stairs** — that is the whole point of the change.
2. **Walking off the side of a bridge costs nothing but the climb back:** the drop is 6 studs onto the room floor, and the fall rule only fires 12 studs **below** the floor (`WaveConfig.Limits.FallDepth = 12`) or outside the arena. No damage, no reset. If a fall ever does damage, something else is wrong.
3. **Creatures still path across.** `AgentRadius` is capped at 2 (`WaveConfig.Ai.PathAgentRadiusMax`), so a 6-wide bridge is passable for every creature in the game; the stairs remain available either way.
4. **No gap at the seams** — no visible slit and nothing a character catches on where a bridge meets a platform.
5. Waves 27-29 still start and finish as before. This is a geometry change, so **a short run of room 11 is enough**; it is not a stage-3 balance pass.

---

## בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: גשרים צרים, מדרגות ללא שינוי, מוכן להעתקה, קובץ אחד, בלי שום מספר איזון. **ובדקתי את המספרים מול הקוד ולא מהזיכרון** — גובה הבמות, רוחב המדרגות (8), והפער (4 בדיוק) כולם נקראו מהשורות עצמן.
2. **מה חסר?** (א) **לא בחרתי רוחב גשר מתוך מדידה** — 6 הוא שיקול עיצובי (צר מהמדרגות, רחב מהדמות), ואם בטלפון זה יתגלה כצר מדי, **זה מספר אחד להגדיל** ולא תכנון מחדש. (ב) **לא בדקתי איך זה נראה**, רק איך זה עובד; הגשרים כרגע הם בלוקים אפורים. (ג) לא חשבתי על מה קורה אם יצור גדול נעמד **על** גשר וחוסם אותו — זה תסריט שאפשר לראות רק בריצה, והוספתי אותו בעקיפין לסעיף 3 של QUINN.
3. **האם זה כבר קיים, ומה הסיכון?** לא קיים — זה תיקון של חור שמצאתי ב-`progression-scope-options.md`. **הסיכונים:** (א) **שינוי גיאומטריה בחדר שאף אחד לא שיחק**, כלומר מתקנים דבר אחד בחדר שכולו לא נבדק; זה בסדר כל עוד הוא נשאר תיקון ולא הופך לעיצוב מחדש של החדר. (ב) **הסיכון האמיתי הוא ההערות, לא הבלוקים:** ההערה בראש הקובץ היא הסיבה שהסתירה הזאת שרדה שבוע — ולכן סעיף 3 הוא לא ניקיון, אלא החלק שמונע את התקלה הבאה מאותו סוג. (ג) חדרים 9, 10 ו-12 עדיין נשענים על מכשולים חיים (`HazardConfig`), **ואף אחד מהם לא נבדק** — אם שם מסתתרת הנחה דומה על קפיצה, היא תתגלה רק בריצה של QUINN על שלב 3.

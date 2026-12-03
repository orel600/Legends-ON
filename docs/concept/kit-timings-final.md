# תזמוני שלוש הערכות — סופי, לחתימה (ARI חסום על זה)

**בעברית, בשורה אחת (לאורל):** לכל פעולה במשחק יש שלושה חלקים — **הכנה, רגע הפגיעה, והתאוששות.** ARI לא יכול לחתוך אנימציות לפני שהמספרים האלה סופיים, כי שינוי ב**יחס** ביניהם אחרי שהקליפ יוצא = לחתוך אותו מחדש. **הדף הזה חותם אותם.** כמעט כולם נשארים כמו שהם — **מספר אחד זז.**

---

# Final action timings — archer, mage, assassin

**Status: SIGNED OFF by DANA, 2026-12-02. ARI may cut all clips, not only the basic attacks.**
**For BOB:** every number below is final for `ArcherKitConfig`, `MageKitConfig`, `AssassinKitConfig`. Replace the `BOB PLACEHOLDER` comments with `doc`. **Exactly one value changes** — Arrow Rain's windup. Everything else is a confirmation, which is the point: ARI needs *final*, not *different*.

## The one rule that matters for authoring

> **`Active` is always `0.1` and it is the hit frame. `Windup` is the promise; `Recovery` is the price.**
> Across all three kits the hit lands **about a third of the way into the clip**, and the remaining two thirds is the settle. One third promise, a blink of contact, two thirds recovery.

**Why windup is short and recovery is long, everywhere:** a player can still cancel during `Windup` (the archer's own comment: a shot cancelled in windup is not fired), so windup length is what makes a tap feel *answered*. `Recovery` is where the player is committed and can be punished — **recovery is the balance lever, not windup.** Lengthening a windup to make an animation prettier makes the kit feel laggy; lengthening recovery makes it feel weighty. Spend it there.

**The phone floor: 0.12 s.** At 30 fps that is 3–4 frames. **Anything at or below 0.10 cannot read as a pose on a phone** — author it as a snap, with the VFX carrying the read, not a tiny in-between. Three actions below are deliberately under the floor, and each is marked.

## Archer

| action | total | windup | active | recovery | hit at | note |
|---|---|---|---|---|---|---|
| Quick Shot 1 | 0.45 | 0.15 | 0.10 | 0.20 | 33% | from an already-drawn aim pose: a snap pull, not a full draw |
| Quick Shot 2 | 0.45 | 0.15 | 0.10 | 0.20 | 33% | same clip as shot 1 is fine |
| Quick Shot 3 | **0.30** | 0.10 | 0.10 | 0.10 | 33% | **the burst accelerates** — snap, no draw pose. Not a bigger finisher: a faster one |
| Two-shot (moving) | 0.50 | 0.15 | 0.10 | 0.25 | 30% | same draw, longer settle — the settle is the price of shooting while moving |
| Piercing Arrow | 1.0 charge + 0.70 | 0.10 | 0.10 | 0.50 | — | **two clips:** a held charge loop, then a 0.60 release+settle |
| Net Shot | 0.60 | 0.20 | 0.10 | 0.30 | 33% | a thrown net on a 10 s cooldown: the wind-up should read as a commitment |
| Arrow Rain | **0.65** | **0.25** ⬆ | 0.10 | 0.30 | 38% | **the one change (was 0.20).** It is aimed upward at the ground: the aim-up pose needs frames, and 0.25 matches Cold Burst so the two share a rhythm. Arrows land **0.6 s** after the hit frame |
| Roll / Backflip | 0.40 | 0.25 | 0 | 0.15 | — | `Active` is 0 — no hit. The movement runs **during** the windup |

## Mage

| action | total | windup | active | recovery | hit at | note |
|---|---|---|---|---|---|---|
| Staff Shock / Arcane Bolt **×2** | 0.50 | 0.20 | 0.10 | 0.20 | 40% | equal push and settle: a two-beat rhythm, the slowest basic of the three kits. **Corrected 2.12: this page first said ×3. It is `Steps = 2` and always was — a slip of mine, not a gameplay change. ARI's two clips are right.** |
| Staff Wall | 1.0 charge + 0.70 | 0.20 | 0.10 | 0.40 | — | her strongest tool, so the longest recovery of her kit. **Two clips**, like Piercing |
| Cold Burst | 0.65 | 0.25 | 0.10 | 0.30 | 38% | aimed at a spot 20 studs out; same rhythm as Arrow Rain |
| Collapse | 2.0 charge + 0.60 | **0** | 0.10 | 0.50 | — | **windup 0 is correct and deliberate: the 2 s charge IS the tell.** Author as a 2 s loop plus a 0.6 s release. Push lasts 0.15 |
| Blink | 0.30 | 0.15 | 0 | 0.15 | — | fastest escape in the game, and it should be: a blink has no travel to animate |

## Assassin

| action | total | windup | active | recovery | hit at | note |
|---|---|---|---|---|---|---|
| Stab ×4 | 0.25 each, **1.00 for the four** | 0.10 | 0.10 | **0.05** ⚠ | 40% | **0.05 is 1.5 frames — far under the floor. Author the four stabs as ONE continuous 1.0 s clip with four hit frames, not four clips.** Four separate clips will read as stutter and will need re-exporting |
| Latch 4th stab | 0.45 | 0.10 | 0.10 | 0.05 + 0.20 reposition | 22% | only the 4th stab of the latch version: the move-behind happens inside this clip |
| Backstab | 0.6 charge + 0.70 | 0.10 | 0.10 | 0.50 | — | 60 damage from behind, 15 from the front: the 0.5 recovery is what makes a missed backstab cost something |
| Smoke | 0.40 | **0.10** ⚠ | 0.10 | 0.20 | 25% | **under the floor on purpose.** It is a panic button; an escape that takes a quarter-second to start gets the player killed. **VFX carries the read, not the pose** |
| Dash / Latch Dash | 0.30 | 0.20 | 0 | 0.10 | — | climb variant adds 0.25. Shortest recovery of any escape: he has **no guard** and 70–85 health, so the dash is his only defence |

## The feel story across the three escapes, in case a clip has to be re-cut later

**Blink 0.15 → Dash 0.20 → Roll 0.25.** The more *physical* the escape, the longer its windup, because the body has to do the work. The mage disappears, the assassin pushes off, the archer throws herself. **If one of these needs to change, keep that order** — it is the only thing that makes three different escape buttons feel like three different characters rather than three numbers.

## What I did NOT set, and what it means for ARI

These are still `BOB PLACEHOLDER` and they are **geometry or damage, not timing** — they do not block a single clip: `Net.Range`, `Rain.Radius`, `Wall.Thickness`/`Height`, `Cold.Range`, `Blink.TrailRadius`, `Backstab.Width`, `Combo.BehindDistance`, `Ammo.MaxArrows`, the mage's burn/chill numbers.
## Signed off for the wall VFX (2026-12-02): `Thickness = 2`, `Height = 6`

ARI is building the wall effect, so these two stop being placeholders. **Both confirmed as they stand**, against `Length = 12` (which was already final):

- **Height 6** against a character's ~5 studs: just over head height, so it reads as something you can neither see over nor step over. 5 would be ambiguous and 8 would hide the fight behind it on a phone.
- **Thickness 2** against length 12 is a **1:6 ratio — a pane of force, not a block of masonry.** That is what a magic wall should look like, it is the cheapest of the options in VFX, and it does not eat the floor of the room.

⚠ **And the consequence, so that nobody "fixes" it later:** at thickness 2, a creature walking through at ~12.8 studs/s is inside for about **0.16 s**, and `TickSeconds = 0.5` — **so a creature crossing the wall will usually not take a single damage tick.** `DamagePerSecond = 8` therefore only lands on something that *stops* inside: a target slowed by her own Cold Burst, or rooted by the archer's Net. **That is a designed synergy, not a bug.** If someone later decides the wall's damage-over-time feels weak, **the answer is not to thicken the wall** — that changes its footprint and its zoning, which is the actual point of the ability. The answer is `TickSeconds`, or nothing at all.

---

## בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: טבלה אחת לכל שלוש הערכות, כל פעולה, עם נימוק בשפה של תחושה, מהמספרים האמיתיים ב-`src/shared/Kits/`. **ומה שלא עשיתי זה לשנות דברים כדי להיראות מועילה:** בדקתי את התזמונים של BOB מול הסכומים שבדוק שלי, **והם נכונים — הסכומים התאימו בדיוק** (0.45 / 0.45 / 0.30 אצל הקשתית, 0.5 אצל הקוסמת). **מה שחסר היה לא מספר אחר אלא חתימה, והיחסים והוראות החיתוך.** מספר אחד זז, וכתוב למה.
2. **מה חסר?** (א) **אף אחד מהתזמונים האלה לא נוסה על ידי אדם בטלפון** — זו הסכנה האמיתית, כי 0.05 ו-0.10 הם מתחת לרזולוציה של העין ולא של הקוד. (ב) **לא תמחרתי את ההשלכה על ה-DPS:** אישרתי סכומים שהיו שם, אז שום קצב נזק לא משתנה — אבל גם לא אימתתי אותו מול המדידות של QUINN. (ג) **הקשתית תוקנה הרגע באיזון של הבוס** (`archer-kite-fix-options.md`); אם בסוף ישתנה לה הטווח או הקצב, **התזמונים האלה לא נוגעים בזה** — טווח ונזק הם לא תזמון. זה אומר שחתימה כאן לא חוסמת שם, וזה היה שיקול.
3. **האם זה כבר קיים, ומה הסיכון?** המספרים קיימים בקוד כ"זמניים"; **מה שלא קיים זה ההחלטה שהם סופיים.** זה כל הדף. **הסיכונים:** (א) **הסיכון הגדול הוא ארבע הדקירות** — אם ARI יחתוך אותן כארבעה קליפים, הוא יגלה את זה רק אחרי הייצוא, וזה בדיוק התרחיש שהדף הזה נכתב כדי למנוע; לכן זה כתוב בהדגשה ולא בהערה. (ב) **חתימה מקדימה בדיקה:** אני חותמת כדי לשחרר את ARI, לא כי מישהו שיחק את זה. **אם משחק אמיתי יגיד שההתאוששות של הקוסמת כבדה מדי — זה שינוי של התאוששות בלבד, והוא לא מחייב ייצוא מחדש כל עוד ההכנה לא זזה.** זה בדיוק למה ההכנה היא הדבר שנעלתי בביטחון הגבוה ביותר.

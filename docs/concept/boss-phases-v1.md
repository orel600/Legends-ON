# הבוס בשלושה שלבים (גל 10), גרסה 1

**מה זה:** הבוס של שלב 1 משתנה פעמיים במהלך הקרב, במקום לעשות את אותו דבר מההתחלה עד הסוף.
**למי:** אורל וניר לאישור, ואחר כך BOB.
**הגודל:** **שני שינויים, לא בוס חדש.** אין יצור חדש ואין דמות חדשה. **שתי המכות שמתווספות כבר קיימות במשחק** (גל 9 וגל 3) — אבל **קראתי את הקוד, וזה לא רק מספרים:** מה שצריך להיבנות באמת כתוב בסעיף 7.
**קשור:** `stage1-solo-balance.md` (סיבוב 3 מוקפא, והמספרים שם הם החלופה), `creature-notes-v1.md`.

---

## 1. למה בכלל

לבוס יש היום מכה אחת, כל 2.5 שניות, עם הנפה של 0.8 שניות. **זה אומר שאחרי עשרים שניות השחקן יודע עליו כל מה שיש לדעת,** ומה שנשאר הוא מי מוריד חיים מהר יותר. קרב של ארבעים שניות כזה הוא שק חבטות ארוך, גם כשמנצחים בו.

**והנה דבר שגילינו עכשיו מהקוד (BOB, 20.11), והוא משנה את התכנון:** **חסימה מדויקת עובדת על הבוס במלואה** — אפס נזק, הבוס קפוא לשנייה שלמה (חלון מכות חינם), ונדחף 4 עד 6 צעדים אחורה.

זה אומר שני דברים:
1. **לשחקן אנושי טוב יש כבר עכשיו תשובה חזקה מאוד לבוס** — הרבה יותר חזקה ממה שהבוט מראה. הבוט תפס שתי חסימות בלבד והאיחור שלו היה שבע פעמים מתוך שמונה.
2. **ודווקא בגלל זה המכה האחת היא בעיה:** מי שלמד לחסום פעם אחת, חוסם לנצח. **בדיקה בינארית, ולא קרב.**

**ולכן הכיוון של השלבים הוא לא "בוס חזק יותר", אלא: שתי מכות חדשות שהחסימה לא עונה עליהן, והשחקן צריך להבדיל ביניהן.** זה מה שהופך את החסימה מכפתור לבחירה.

---

## 2. הכלל שמעל כל השלבים

> **השלבים משנים מה הבוס עושה. הם לא משנים כמה הוא קריא.**
>
> **ההנפה של 0.8 שניות לא מתקצרת אף פעם, באף שלב.** ברגע שמקצרים אותה, החסימה הופכת לניחוש — וזה בדיוק מה שהורס קרב בוס.

---

## 3. שלושת השלבים

| | מתי | מה הבוס עושה | מה השחקן צריך ללמוד |
|---|---|---|---|
| **שלב א'** | 100% עד 66% | **כמו היום:** מכה אחת, כל 2.5 שניות, הנפה 0.8 | **לחסום.** זה החדר שבו לומדים את התזמון |
| **שלב ב'** | 66% עד 33% | **נוספת זינוק** (כמו של הענק בגל 9): נדלק סימן, הבוס קופץ, ומכה **באזור** שבו נחת | **שזינוק לא נחסם.** צריך לזוז, ולא לעמוד ולחסום |
| **שלב ג'** | מתחת ל-33% | **נוספת הסתערות** (כמו של גל 3), **והמכה הרגילה יורדת ל-2 שניות** | **להבדיל בין שלוש הנפות** בקצב מהיר יותר |

**למה דווקא אלה:** שתי התוספות **כבר קיימות במשחק** — הזינוק הוא בדיוק המכניקה של גל 9, וההסתערות של גל 3, **והשחקן כבר ראה את שתיהן בחדר 1 ובחדר 3** — זה היתרון הגדול של שימוש במה שיש: בגל האחרון הוא לא לומד שפה חדשה. **ושתיהן לא נחסמות:** זינוק הוא פגיעת אזור, והסתערות היא תנועה. התשובה לשתיהן היא לזוז — ולכן השחקן חייב להסתכל על ההנפה ולהחליט: לחסום, או לפנות.

---

## 4. הרגע של המעבר: שנייה אחת חינם

בכל אחד משני המעברים (66% ו-33%), הבוס **עוצר לשנייה אחת ולא עושה כלום**, עם הסימן הזוהר דולק.

**למה זה שם, ולמה זו לא מחמאה לשחקן:** זה **הפרס היחיד** על הורדת שליש מהחיים, וזו גם **ההודעה** שמשהו השתנה — שנייה שבה השחקן מרים את העיניים ורואה בוס אחר. בלי הרגע הזה, המעבר יקרה באמצע קומבו ואף אחד לא ישים לב.

**שלושה כללים קטנים שצריכים להיות שם מהיום הראשון:**
1. **המעבר מחכה שהמכה הנוכחית תיגמר.** לעצור זינוק באוויר ייראה כמו באג.
2. **אם מכה אחת חוצה את שני הגבולות** (למשל 70% ישר ל-30%), **קורה רק המעבר התחתון, ושנייה אחת חינם ולא שתיים.** שתי עצירות ברצף נראות כמו תקיעה.
3. **הגבולות נמדדים מהחיים האמיתיים של אותו קרב** — לשחקן יחיד עם 600 חיים זה 396 ו-198.

---

## 5. קריאות בלילה

הארנה חשוכה, ולכן כל שינוי חייב להיות **ברור בלי להסביר אותו**:

- **שתי המכות החדשות נדלקות בסימן המאיר את עצמו**, בצבע הסימן המשותף שכבר קיים — אותו דבר שגל 9 וגל 3 משתמשים בו. **השחקן כבר מכיר את הצבע הזה מחדר 2 ומחדר 3**, וזה היתרון הגדול של שימוש במכות קיימות: הוא לא לומד שפה חדשה בגל האחרון.
- **הסימן חייב להאיר את עצמו, ולא להסתמך על הלפידים.** זה כבר כלל קיים אצלנו (`tuning-v1-3`).
- **שנייה המעבר:** הסימן דולק קבוע לאורך השנייה. אם יהיה סאונד עד אז — מכה אחת שם. **אבל הקריאות חייבת לעבוד גם בהשתקה מלאה.**

---

## 6. המספרים לבדיקה מחדש

**ההמלצה שלי: לבנות את השלבים ולא לשנות שום מספר בפעם הראשונה.** לא 400, ולא 600 → 500. הסיבה פשוטה: **אנחנו לא יודעים מה הבוס הזה באמת, כי הבוט לא חוסם.** כל מספר שנקבע לפני שאדם חוסם את הבוס עם שלבים הוא ניחוש על ניחוש.

| | היום | בבדיקה הראשונה עם שלבים | החלופה, אם אורל מפסיד פעמיים |
|---|---|---|---|
| **חיים, שחקן יחיד** | 600 | **600 (ללא שינוי)** | 500, ואז 400 |
| **נזק למכה, שחקן יחיד** | 25 | **25 (ללא שינוי)** | **לא נוגעים.** השלבים כבר הופכים את הנזק לנזק שאפשר להתחמק ממנו |
| **חיים, שני שחקנים** | 2400 | **2400 (ללא שינוי)** | אם הקרב עובר 100 שניות: להוריד את התוספת לשחקן מ-0.6 ל-0.4 (2100), ולא את חיי הבסיס |

**ולמה זה שונה מסיבוב 3:** בסיבוב 3 הצעתי להוריד את הנזק ל-16, כדי לקנות לשחקן זמן. **השלבים קונים את אותו הזמן בלי לגעת בנזק:** זינוק והסתערות הן מכות שאפשר לא לקבל בכלל, וחסימה מדויקת מאפסת מכה ומקפיאה את הבוס לשנייה. **מי שמשחק טוב סופג פחות, בלי שהמכה נחלשה.** וזה גם אומר שהשדה החדש שהצעתי שם (`DamageByPlayers`) **כבר לא נחוץ.**

**ומה סימן ההצלחה בבדיקה:**
> **הבוט יסתדר עכשיו פחות טוב, לא יותר** — הוא לא יזוז מזינוק. **אין להתייחס להפסד שלו ככישלון של השלבים.** מה שצריך למדוד: **כמה אחוז נשאר לבוס**, ו**כמה זמן בכל שלב** בנפרד. **ההכרעה היא ריצה אחת של אורל** — והקרב הזה הוא בדיוק הקרב שאי אפשר לשפוט בבוט.

---

## 7. מה זה דורש באמת (קראתי את הקוד)

זה לא הכול באותה עלות, וכדאי שזה יהיה ברור לפני האישור:

| החלק | מה המצב |
|---|---|
| **הזינוק (שלב ב')** | **כמעט חינם.** הזינוק בקוד מופעל לפי **נתונים ולא לפי תפקיד**: לכל יצור שיש לו טבלת `Leap` יש זינוק |
| **ההסתערות (שלב ג')** | **דורשת קוד.** בקוד ההסתערות קשורה לתפקיד "מסתער" בלבד, ולבוס יש תפקיד אחר |
| **השלבים עצמם** | **דורשים קוד.** היום אין במשחק שום דבר שמשתנה לפי כמה חיים נשארו ליצור |

**ולכן הבנייה האמיתית כאן היא שלושה דברים, ולא "רק מספרים":** משהו שעוקב אחרי אחוז החיים ומחליף שלב, שניית העצירה, וההסתערות לבוס. **זה עדיין קטן בהרבה מיצור חדש, אבל זה לא שינוי של שלוש שורות.**

- **ARI: כלום.** הבוס הוא עדיין קובייה אפורה, והשלבים לא מבקשים ממנו צורה חדשה. **הערה אחת להמשך:** כשיגיע המודל האמיתי, שלב ג' הוא המקום הטבעי לנזק גלוי על הגוף — וזה שייך למודל, לא לקוד.
- **VFX: אופציונלי, ולא חוסם.** הקוד **לא יכול** לצבוע פולט חלקיקים — כל ששת הפולטים לבנים, וצבע חדש נכתב ב-VFX Studio בלבד (`aura-prep.md`). אם נרצה שהבוס ייראה אחרת בשלב ג', זו **עבודת VFX Studio** (פולט חדש, למשל גחלים על הגוף), ולא משהו שהקוד יכול לעשות. **השלבים קריאים גם בלי זה**, כי הסימן הזוהר עושה את העבודה.

**ואם ההסתערות יקרה מדי לעכשיו** — יש גרסה קטנה יותר של שלב ג': **הזינוק חוזר כל 4 שניות במקום כל 8, והמכה הרגילה יורדת ל-2 שניות.** זה חינם לגמרי (רק מספרים), אבל **זה אותו שיעור מהר יותר ולא שיעור שלישי** — פחות טוב, ואני ממליצה עליו רק אם צריך לחתוך.

## 8. מה לא הצעתי, ולמה

- **מגן קדמי לבוס** (כמו של גל 9). שקלתי, ופסלתי: מגן קדמי דוחף את השחקן **מאחורי** הבוס, ומאחור אין חסימה מדויקת — כלומר זה מעניש בדיוק את המהלך שאנחנו רוצים ללמד. **זה היה הולך נגד הקרב.**
- **יצורים נוספים באמצע הקרב.** זה בדיוק מה שהפיל את השחקן היחיד בגל 9 ובגל 6, ולשחקן אחד זה לא "שלב" אלא קיר. אפשר לשקול בעתיד כתוספת **רק לשני שחקנים ומעלה.**
- **מכשולים או סכנות בזירה.** ערוץ קריאות חדש בחדר חשוך, בגל האחרון. לא כאן.
- **שיקוי באמצע הקרב.** אותה עלות בנייה כמו שלב, בלי להוסיף שום דבר לאופי הקרב.

---

## 9. שתי שאלות פתוחות שהשלבים חושפים (ולא יוצרים)

1. **לשלוש מהדמויות אין חסימה בכלל.** חסימה היא של הטנק והלוחם. הקשת, הקוסמת והמתנקש יכולות רק להתחמק (מהלך הבריחה ב-Q). **כלומר כל הקרב הזה חייב להיות אפשרי בהתחמקות בלבד** — וזה עוד סיבה שהתוספות הן זינוק והסתערות, ששתיהן נענות בתזוזה. **אבל גם: מספר חיים שכוון על הלוחם או הטנק יהיה גבוה מדי לקשת (90), לקוסמת (80) ולמתנקש (70).** אף אחת מהשלוש לא שוחקה לבד אף פעם.
2. **הבוס לא ניתן לתפיסה, לא לעערור ולא להפלה.** כלומר **כל שרשרת המצבים השיתופית לא עובדת עליו**, גם לא הקיפאון של הקוסמת. בקבוצה, הכלים עליו הם חסימה ומכות טעונות בלבד. זה בסדר לגרסה ראשונה, אבל כדאי לדעת שזה המצב לפני שמתכננים את הקרב הקבוצתי.

---

## 10. בדיקה עצמית (DANA)

1. **זה עונה על מה שאורל ביקש?** אורל ביקש שלבים לבוס, ולא בוס קשה יותר. **הדבר שהייתי יכולה לעשות ולא עשיתי הוא להוסיף לבוס עוד נזק ועוד חיים ולקרוא לזה שלב** — זו הגרסה הקלה. השלבים כאן מוסיפים **החלטות**, ולא מספרים: בשלב א' השחקן חוסם, ומשלב ב' הוא צריך לבחור בין לחסום ולזוז.
2. **מה חסר?** (א) **עשר הפעמים הבאות:** שלבים הם טובים בפעם הראשונה; בפעם העשירית, השלב שאף פעם לא משתנה הוא השלב המשעמם. ברגע שהבוס ישוחק הרבה, שלב א' הוא שיימאס קודם, והתשובה תהיה לקצר אותו (למשל 75% במקום 66%) — **לא להוסיף שלב רביעי.** (ב) **דחיפה של חסימה מדויקת מול הסתערות:** החסימה דוחפת את הבוס 4 עד 6 צעדים. **ובקוד של ההסתערות אין בכלל טווח מינימלי** — יש רק מקסימום, כלומר יצור מסתער יכול להסתער גם מצמוד. **בלי מינימום, חסימה מוצלחת תיענה בהסתערות בלתי קריאה מאפס מטר** — בדיוק ההפוך ממה שחסימה צריכה להרוויח. זה כתוב ל-BOB כדרישה, ולא כהערה. (ג) שלוש הדמויות בלי חסימה (סעיף 9).
3. **האם זה כבר קיים, ומה הסיכון?** **חלק, ולא הכול — ובדקתי, ולא הנחתי.** הזינוק יעבוד על הבוס מהנתונים בלבד; **ההסתערות והשלבים עצמם דורשים קוד** (סעיף 7). הסימן הזוהר מוכר לשחקן משני חדרים. **הסיכונים:** (א) **הקרב יתארך** — שלבים מוסיפים זמן, ולכן ייתכן שאחרי הבדיקה כן נוריד חיים, ואז החלופה בסיבוב 3 חוזרת. (ב) **זינוק בחדר 4 הוא על במה** — הבוס כבר התקשה לעלות עליה (באג המדרגות), וזינוק שנוחת בשוליים יכול להפיל אותו למטה. צריך להימדד. (ג) **הסיכון היחיד שאני לא יכולה לכסות במסמך הוא שהבוט לא יוכל לשפוט את זה.** לכן סעיף 6 מבקש ריצה של אורל, ולא רק מספרים מהבוט.

---

## 11. כלל אחד שהבדיקה חשפה: אי אפשר "לנצח" בוס בהמתנה (21.11)

**מה QUINN מצאה:** למשחק יש רשת ביטחון — אם גל נמשך **חמש דקות**, המשחק מוריד את מה שנשאר ו**סופר את הגל כמנוצח**. זה נכתב בשביל גל שנתקע עם יצור אחד שאי אפשר להגיע אליו. **אבל בגל של הבוס, הבוס הוא כל הגל** — ולכן מי ששורד חמש דקות בלי להרוג כלום **מקבל ניצחון בחינם.**

**זה לא שאלה לאורל, זו תקלה.** אף אחד מעולם לא התכוון שאפשר לעבור את שלב 1 בלי להרוג את הבוס.

**הכלל:**

> **גל הבוס נגמר בניצחון רק כשהבוס מת.** אין דרך אחרת.

**ומה קורה בכל אחד משני המקרים שבהם הבוס נעלם בלי למות:**

| המקרה | מה צריך לקרות | למה |
|---|---|---|
| **עברו חמש דקות** | **הריצה מפסידה**, כמו כל הפסד אחר, והשחקן מנסה מחדש | חמש דקות מול בוס עם 600 חיים זה **2 נזק בשנייה.** מי שבאמת מנצח לא מגיע לשם, ולכן זו הכרעה נכונה כמעט תמיד |
| **הבוס נתקע ונעלם** (יש כבר חוק שמעלים יצור שלא מתקדם 15 שניות) | **מחזירים אותו לזירה עם החיים שיש לו**, ולא נוגעים בריצה | **זה באג שלנו, לא של השחקן.** להפיל אותו בגלל שהבוס לא מצא מדרגות זה להעניש אותו על הקוד שלנו |

**ההבדל בין שתי השורות הוא כל העניין:** **מי שלא הספיק — מפסיד. מי שנפל בגלל תקלה שלנו — ממשיך.** אותה בעיה בדיוק הייתה בחוק ההיתקעות, ולכן שתי הדרכים מכוסות כאן ולא אחת.

---

## For BOB (English) — after Orel's yes

**Scope: two phase changes on W10 only.** No new creature, no new kit behaviour. Read the cost honestly before quoting it: **the Leap is pure data** (the leap in `CreatureService` runs off `def.Leap`, before the role branch, so any type with a `Leap` table leaps), **the Charge is not** (it is gated on `Role == "Charger"`, and W10's role is `Boss`), and **phases themselves are new** — nothing in the game currently changes with a creature's remaining health.

**The rule above everything:** **`AttackWindup` stays 0.8 s in every phase.** Phases change what the boss does, never how visible it is. A shorter telegraph turns a parry into a guess.

### The phases

| Phase | Health | Behaviour |
|---|---|---|
| 1 | 100% → 66% | Exactly today: `Damage` 25, `AttackInterval` 2.5, `AttackWindup` 0.8 |
| 2 | 66% → 33% | Phase 1 **plus the Leap** |
| 3 | below 33% | Phase 2 **plus the Charge**, and `AttackInterval` 2.5 → **2.0** |

Suggested data shape (new, on the creature type — the numbers belong in data, the thresholds are fractions of the health that fight actually started with, so solo 600 means 396 and 198):

```
Phases = {
    { AtFraction = 0.66, PauseSeconds = 1.0, EnableLeap = true },
    { AtFraction = 0.33, PauseSeconds = 1.0, EnableCharge = true, AttackInterval = 2.0 },
}
```

**Give W10 its `Leap` table from the start** so `creature.leapId` still exists at spawn time (it is computed once, at `CreatureService.luau:221`); the phase flag only opens the gate on whether it may fire. That avoids reworking spawn-time setup.

**Phase 2 — Leap** (same shape as `W9.Leap`; W9's values in brackets for scale):
`MinRange` 10 [8], `MaxRange` 24 [18], `TellSeconds` **0.8** [0.8 — the shared tell, do not shorten], `MaxDistance` 24 [18], `Height` 7 [5], `FlightSeconds` 0.6 [0.5], `ImpactSize` `Vector3.new(12, 6, 12)` [7, 3, 7], `Damage` **25** [20] — the same as its swing, because the lesson is "move", not "take more", `KnockdownSeconds` 1, `Cooldown` 8, `WaitSeconds` **0**.

**`WaitSeconds` must be 0, and the phase gate is why** (BOB, 20.11): `waitUntil` is set to spawn time plus `WaitSeconds` and again after every leap, and while it has not expired the creature stands still out of attack range. **Any non-zero value would freeze the boss on the spot during phase 1, when it cannot leap at all** - a boss standing still for six seconds at the start of its own fight. 0 means it keeps walking when out of leap range, which is what a boss should do in every phase.

**Phase 3 — Charge.** W3's numbers do not transfer as data, because the charge is the Charger role's own attack and uses the attack cooldown. The boss needs its own action: `ChargeTelegraphSeconds` **0.9** (W3: 0.8 — slightly longer, it is much bigger), `ChargeSpeedScale` **2.2** on a `MoveSpeedScale` of 0.7, so about **1.54x player walk** (24.6 studs/s, crossing its 30 studs in about 1.2 s), `ChargeDistance` **30** (W3: 20), contact damage **25**, and its **own cooldown of 10 s**.

**Correction to this doc (21.11), my error:** it said W3 charges at 0.8 x 1.7 = 1.36x walk. In code W3's charge is `16 x ChargeSpeedScale` = **1.7x walk**; `MoveSpeedScale` is not applied to it (BOB, build 83f931d). **The boss's charge keeps the intent, not the formula:** it does apply `MoveSpeedScale`, so 16 x 0.7 x 2.2 = 1.54x walk, and the boss charges **slower than W3** while travelling further (30 studs against 20). **That is the version to keep,** and three reasons it is the right one rather than the one that happened to be built: a 1.2 s crossing reads as mass on the heaviest thing in the game; the longer commit is a longer stretch in which the boss is not swinging, which is exactly where a solo player is thin; and it keeps the hierarchy the player learned in room 1 intact - bigger means heavier and slower, not faster. **A charge at 2.2x walk would be faster than the small creature that teaches charging,** which inverts that lesson at the end of the stage.

**One trap this creates, worth a comment in the config:** because the boss's charge multiplies its own `MoveSpeedScale`, anyone who later changes how fast the boss walks silently changes how fast it charges. The line should carry its effective number ("= 1.54x walk, 30 studs in ~1.2 s") so the next person tuning it sees what they are moving.

**Two things the code does not give us today, and both would be bugs if skipped:**
1. **A minimum range.** The check is `distance <= (def.ChargeTriggerRange or def.AttackRange)` — a maximum only, no floor. A boss with a charge would charge from two studs away. **The boss's charge needs a band: fire only when the target is between 12 and 24 studs.** Note the warrior's parry pushes it 4 studs and the tank's 6, so without a floor a clean parry is answered by an unreadable point-blank charge — the opposite of what a parry should earn.
2. **Precedence in phase 3.** The leap is checked before the role branch, so with both off cooldown the leap wins. That is the behaviour we want: the charge covers the band while the leap cools down. Just make it deliberate rather than accidental.

### The transition window

- On crossing a threshold the boss **does nothing for 1.0 s** with the shared glowing tell lit, then the new phase starts.
- **It waits for the current attack to resolve first** — never cancel a leap in flight or a charge in progress; that reads as a bug.
- **If one hit crosses both thresholds**, apply only the lower phase and give **one** window, not two.

### Numbers

- **Change nothing on the first build.** Solo stays `MaxHealthByPlayers = { 600 }` with `Damage` 25; two players stay 2400. The parked round-3 pair (400 / 16) is the fallback, and **`DamageByPlayers` is no longer needed** — the phases make the damage dodgeable instead of smaller.
- **The stale comment on that line** ("Next step if short: 800") should go in the same commit: the fallback is 500, then 400, never 800.

### For QUINN

- **The bot will do worse with phases, not better** — it will not step out of a leap. **Do not read a bot loss as the phases failing.** Measure and report **percent of boss health left when the player dies** and **seconds spent in each phase**, separately.
- **Checks that matter more than the win:** does the leap ever drop the boss off the room-4 dais, or wedge it (it already had a stair-climb bug); does a charge ever fire point-blank after a parry push; is the transition window readable away from the braziers; and at the phase-3 interval of 2.0, is the swing still parryable with the warrior's 0.2 s window against the 0.8 s windup.
- **The parry facts this design leans on** (BOB, 20.11): a parry on W10 deals 0 damage, stuns it 1 s with the AI idle — a free-hit window — and pushes it back 4 studs (warrior) or 6 (tank); `CanBeStaggered = false` blocks only the `Staggered` status, not stuns. **Phases must not take this away.** If a later version ever wants a parry-resistant phase it needs new per-creature data (`ParryStunScale` or similar), which does not exist — and I am not asking for it: the parry is the fight's one real skill expression, and three of the five characters do not even have it.
- The verdict on the numbers is **one human run by Orel**, not the bot.

### The boss wave cannot be won by waiting (21.11, from QUINN's run)

**This is a bug fix, not a balance choice.** `Limits.WaveTimeoutSeconds = 300` currently calls `waveCleared()` after removing what is left (`WaveDirector.luau:548-552`), which on wave 10 hands a free clear to anyone who survives five minutes without killing the boss. The per-creature stuck rule (`StuckDespawnSeconds` 15 / `StuckMoveStuds` 2) has the same hole from the other side: despawn the boss and `aliveCount == 0` clears the wave.

**The rule: a boss wave clears only when the boss dies.** Build it as:
1. **On timeout on a boss wave** (`Role == "Boss"` alive in the wave, rather than hardcoding wave 10) take the same path as a normal loss, not `waveCleared()`. Five minutes against 600 HP is 2 damage per second - nobody who is actually winning is there.
2. **If the stuck rule removes the boss**, re-place it at its spawn point **with the health it had** and leave the run alone. That case is our pathfinding, not the player's play, and a loss would punish them for our bug. (Rarer once the dais reach fix lands.)
3. Leave every non-boss wave exactly as it is: there the timeout removes one unreachable leftover and continuing is the right call.

**Also, not a bug:** the thresholds firing one hit late (64-65% and 31-33%) is this doc's own rule - the phase waits for the current attack to resolve. **Do not "fix" it into an instant switch;** cancelling a swing mid-animation is what would read as broken.

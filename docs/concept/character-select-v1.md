# בחירת דמות והחלפה, גרסה 1 (הצעה)

**מה זה:** איך שחקן בוחר דמות, מתי הוא יכול להחליף, ומה המשחק זוכר. **הכול הצעה.**
**למי:** אורל וניר.
**למה עכשיו:** זו שאלה 4 ב-`first-playable-v2.md`, והיא עוצרת את BOB. חמש הערכות כבר כתובות, ולכן אפשר להחליט.

---

## 1. המסלול, מההתחברות ועד השלב

| שלב | מה קורה |
|---|---|
| 1. נכנסים למשחק | השחקן מופיע באזור ההתחלה |
| 2. **בוחרים דמות** | מסך בחירה עם חמש הדמויות |
| 3. עולים על המשטח | המשטח ליד השער (`gates-v1.md`): אדום לזירה, סגול לשלב |
| 4. כולם מוכנים | כשכל מי שעל המשטח מוכן, מתחילה ספירה לאחור ונכנסים יחד |
| 5. השלב | עשרת הגלים. **כאן כבר אי אפשר להחליף** |
| 6. סוף הריצה | ניצחון או הפסד, וחוזרים לאזור ההתחלה. שם אפשר להחליף שוב |

**הנקודה החשובה:** הבחירה קורית **לפני** המשטח, ולא עליו. מי שעומד על המשטח כבר הכריז שהוא מוכן, ואם אפשר להחליף שם, אפשר להחליף שנייה לפני הכניסה וזה מבלבל את כולם.

---

## 2. השאלה הגדולה: כל ריצה, או פעם אחת

| אפשרות | מה זה אומר | היתרון | החיסרון |
|---|---|---|---|
| **א. בוחרים לפני כל ריצה** | כל כניסה לשלב מתחילה בבחירה | גמיש. מצוין לבדיקות, ולשניים שרוצים להשלים זה את זה | לדמות אין "משמעות": היא תלבושת שמחליפים |
| **ב. בוחרים פעם אחת לשחקן** | הדמות היא שלך, ובשביל להחליף צריך דרך מיוחדת | לבחירה יש משקל, ויש סיבה להשתפר בדמות אחת | מעניש. מי שבחר לא נכון תקוע, וצריך לבנות מערכת החלפה מיד |
| **ג. בוחרים לפני כל ריצה, והמשחק זוכר את האחרונה** | כמו א', אבל הבחירה הקודמת כבר מסומנת, ואפשר פשוט לאשר | הנוחות של א', בלי לבחור מחדש בכל פעם | אין |

**ההמלצה שלנו: ג'.** בגרסה הראשונה אין עדיין ציוד ואין התקדמות לדמות, ולכן "פעם אחת" מעניש בלי לתת כלום בתמורה. אפשר תמיד להדק אחר כך, כשיהיה ציוד; הכיוון ההפוך קשה.

---

## 3. אותה דמות לשני שחקנים?

**ההצעה: כן, מותר.** שני טנקים, שני מתנקשים, הכול.

**למה זה בסדר דווקא אצלנו:** לפי הכלל ב-`party-coop-v1.md`, הקומבו השיתופי דורש **שני שחקנים שונים**, ולא שתי דמויות שונות. שני מתנקשים עדיין עובדים ביחד: אחד מניח נקודת תורפה, השני סוגר. אין שום דבר במערכת שנשבר.

**מה כן נשבר:** הכיסוי. שני לוחמי חרב לא יכולים לגעת במעופף (`party-coop-v1.md` סעיף 4.2), ושני קוסמים לא שוברים שריון. זה לא באג, זו תוצאה של בחירה. **ההצעה: להראות אזהרה רכה** במסך הבחירה ("בקבוצה הזו אין תשובה למעופף"), ולא לחסום.

**האלטרנטיבה,** אם אורל מעדיף: לאסור כפילות בקבוצה. זה מבטיח גיוון, אבל בשניים זה אומר שניר קובע לאורל במה לשחק אם הוא בחר ראשון.

---

## 4. איפה אפשר להחליף

| אפשרות | מתי |
|---|---|
| **א. רק באזור ההתחלה, לפני המשטח** | פשוט וברור. בתוך השלב הדמות נעולה |
| ב. גם בין חדרים | נוח, אבל שובר דברים: החיים, זמני ההמתנה והמצבים על האויבים שייכים לדמות |
| ג. בכל רגע שלא בקרב | בלתי אפשרי לאזן, ו"לא בקרב" קשה להגדיר באמצע גל |

**ההמלצה: א'.** בתוך הריצה הדמות נעולה. אם הקבוצה נתקעה בגל 4 בלי תשובה למעופף, **הם מפסידים, חוזרים לאזור ההתחלה ומחליפים.** ההפסד הוא המורה, ולכן גם נקודות הציון (`stage1-waves-v1.md` סעיף 4) חשובות.

---

## 5. מה המשחק זוכר

היום הקובץ `PlayerDataSchema` ריק בכוונה, ומחכה להחלטה הזו. **אלה יהיו השדות האמיתיים הראשונים שנשמרים.**

| שדה | מה יש בו | למה |
|---|---|---|
| `LastClass` | שם הדמות האחרונה, או ריק | בשביל אפשרות ג' בסעיף 2 |
| `UnlockedClasses` | רשימה. **בגרסה הראשונה כל החמש פתוחות לכולם** | מקום לעתיד, בלי לבנות כלום עכשיו |

זה הכול. שני שדות קטנים, ושום דבר שגדל עם הזמן. **אין סכנה למגבלת הגודל של השמירה.**

**שחקן שמתנתק וחוזר באמצע ריצה:** הוא חוזר לאזור ההתחלה עם הדמות האחרונה שלו. הוא לא חוזר לאמצע השלב (`stage1-waves-v1.md` שאלה 5 עדיין פתוחה לגבי הצטרפות באמצע).

---

## 6. מסך הבחירה

- חמש הדמויות זו לצד זו, שם, וכמה מילים: "סופג ותופס", "מרחוק ומדייק", "מהיר ושביר".
- **חייב לעבוד על טלפון:** כפתורים גדולים, ובלי לרחף עם העכבר כדי לראות מידע.
- הדמות שנבחרה בפעם הקודמת כבר מסומנת.
- אם מישהו בקבוצה בחר, רואים את זה, כדי שאפשר יהיה להשלים אותו.
- **בגרסה הראשונה אין צורך בתצוגה תלת-ממדית מסתובבת.** שם, צללית וכמה מילים מספיקים. זה חוסך עבודה ל-ARI ול-NOVA עכשיו, ואפשר להוסיף אחר כך.

---

## 7. For BOB (English)

- **The server owns the class.** The client sends a "choose class" intent through a validated remote with a `RateLimiter` entry; the server checks the name is one of the five and that the player is allowed to change right now, and only then applies it. A class is never read from the client at spawn or at damage time.
- **Changing class is refused whenever the player is inside a run** — in a stage instance, on the readiness pad, or Downed/Dead. The only legal moment is in the start area before stepping on the pad.
- **Applying a class is a full rebuild:** health, walk speed, the four moves and every cooldown come from that class's data. Clear any state the old class left (charging, guarding, grab) before swapping, so nobody keeps a tank's guard on an assassin's body.
- **Two new saved fields** in `PlayerDataSchema`, which is empty today: `LastClass` (string or nil) and `UnlockedClasses` (array, all five in v1). Adding them means bumping `VERSION` and adding the migration that fills them for existing saves, exactly as that file already describes. Both are tiny and neither grows over time.
- **Validate `LastClass` on load, never trust it.** A saved value can be an old class name, a renamed one, or corrupt. If it is not one of the five currently valid classes, fall back to the default and overwrite it on the next save. A bad save must never leave a player with no kit or a half-applied one.
- **Reuse what exists; do not build a parallel path.** Applying a class goes through the existing `KitService.setKit`, the default comes from `CombatConfig.DefaultKit`, and readiness uses the `StageStartPad` the wave director already owns. **There is no second pad and no second kit path** — the select screen only sends the intent, and every existing validation still runs.
- **A class must be set before a run can start.** If a player on the pad has no class, the server applies `LastClass` (validated as above), and if that is empty, `CombatConfig.DefaultKit`. The run never starts with an unassigned player.
- **The countdown re-checks readiness whenever the party changes.** If a player leaves or dies while the countdown is running, the server re-evaluates who is on the pad: if the remaining players are still all ready it continues, and if the pad is now empty it cancels. A countdown must never start a run for a party that no longer exists, and must never hang waiting for someone who has left.
- **Party composition is not validated** (duplicates are allowed, per §3). The warning in the select screen is client-side guidance only and must never block the server.
- Mid-run join is still an open question in `stage1-waves-v1.md`; nothing here depends on the answer.

---

## 8. שאלות לאורל (4)

1. **מתי בוחרים** (סעיף 2): א. לפני כל ריצה / ב. פעם אחת לשחקן / **ג. לפני כל ריצה, והמשחק זוכר את האחרונה (המלצה)**.
2. **אותה דמות לשניים** (סעיף 3): א. מותר, עם אזהרה רכה (המלצה) / ב. אסור, כל אחד דמות אחרת.
3. **איפה מחליפים** (סעיף 4): א. רק באזור ההתחלה (המלצה) / ב. גם בין חדרים.
4. **לזכור בין משחקים** (סעיף 5): א. כן, המשחק זוכר את הדמות האחרונה / ב. לא, מתחילים כל פעם בלי בחירה מסומנת.

---

## בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: המסלול מההתחברות ועד השלב, שאלה 4 של `first-playable-v2.md` עם שלוש אפשרויות, כפילות בקבוצה, איפה מחליפים, מה נשמר, ו-4 שאלות. יש המלצה לכל שאלה, אבל ההחלטה של אורל.
2. **מה חסר?** (א) שחקן שמתנתק בזמן הספירה לאחור: הספירה בודקת מחדש מי על המשטח, וממשיכה אם הנשארים מוכנים, או נעצרת אם המשטח התרוקן. זה כתוב בצד של BOB. (ב) אין כאן מסך תוצאות אחרי ריצה, וזה המקום הטבעי להציע החלפה. (ג) אם בעתיד תהיה התקדמות לדמות, אפשרות ג' תצטרך חשיבה מחדש.
3. **האם זה כבר קיים, ומה הסיכון?** `PlayerDataSchema` ריק ומחכה בדיוק לזה, והשמירה עצמה כבר נבדקה ועובדת. **סיכונים:** (א) **ההמלצות כאן נוחות, ולכן גם חלשות מבחינת משמעות:** אם אורל רוצה שלבחירת דמות תהיה משמעות אמיתית, התשובה היא ב' בשאלה 1, וצריך לומר לו את זה בפירוש ולא להחביא את זה מאחורי "מומלץ". (ב) החלפת דמות היא בנייה מחדש של הדמות, וזה בדיוק המקום שבו נשארים מצבים ישנים ונוצרים באגים. לכן זה כתוב מפורשות לצד של BOB.
